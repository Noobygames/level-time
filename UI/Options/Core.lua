-- Einstellungsfenster mit Navigation links: Hauptfenster, Dungeons, Quests, Hinweise & Warnungen, Zeit-Anzeigen, Komfort,
-- Oberfläche, Stream & Speedrun, Allgemein; alle mit Unterseiten (Kategorien). Unten auf allen Seiten: Layout bearbeiten,
-- Zusammenfassung. Oben in der Navigation die Suche über alle Einstellungen (OptionsBuilder).
-- Nur der Inhalt; Aufbau, Tooltips, Breite und Aktualisierung übernimmt LevelTimer_Core/Lib/OptionsBuilder.lua.
-- Dies ist der gemeinsame Teil (Builder, Hilfsbausteine); jeder Reiter steht in einer eigenen Datei in UI/Options/.
local _, ns = ...
local L = ns.L
local Builder = ns.OptionsBuilder

local builder = Builder.New({
  name = ns.GlobalName("Options"),
  alpha = 1,  -- Einstellungsfenster deckend (DESIGN.md)
  title = function() return ns.DISPLAY_NAME .. " - " .. L.SETTINGS end,
  -- Navigation links in Gruppen (Einstellungen V2); Seiten eingebetteter Addons (Battle Time, Cooldown Time, ...) landen in
  -- "Eigene Addons", Allgemein steht unten
  groups = {
    { label = "OPTIONS_GROUP_LEVELING", pages = { "OPTIONS_TAB_MAIN", "OPTIONS_TAB_DUNGEONS", "OPTIONS_TAB_QUESTS",
      "OPTIONS_TAB_HINTS", "OPTIONS_TAB_TIME_DISPLAYS" } },
    { label = "OPTIONS_GROUP_COMFORT", pages = { "OPTIONS_TAB_COMFORT", "OPTIONS_TAB_INTERFACE", "OPTIONS_TAB_STREAM_SPEEDRUN" } },
    { label = "OPTIONS_GROUP_ADDONS", rest = true },
  },
  pinned = { "SECTION_GENERAL" },
  -- Schalter "Erweitert" unten in der Navigation: aus = selten genutzte Bausteine verborgen
  advanced = {
    label = "OPTIONS_ADVANCED",
    get = function(db) return db.optionsAdvanced end,
    set = function(on) ns.Set("optionsAdvanced", on) end,
  },
})
local addPage, finishPage, addSection, addSlider = builder.AddPage, builder.FinishPage, builder.AddSection, builder.AddSlider
local addToggles, addButton, addFooterButton = builder.AddToggles, builder.AddButton, builder.AddFooterButton
local addChooser, addHint = builder.AddChooser, builder.AddHint
local toggle, localized = Builder.Toggle, Builder.Localized
local addSubPage, finishSubPages = builder.AddSubPage, builder.FinishSubPages

-- Baustein nur im Modus "Erweitert" (Roadmap 402): selten gebraucht, für Feineinstellungen
local function advanced(definition)
  definition.advanced = true
  return definition
end

-- Baustein, der nur wirkt, wenn eine der Einstellungen an ist: sonst ausgegraut (enabled), damit kein Haken gesetzt
-- und doch wirkungslos aussieht (z.B. Flugzeit-Tooltip ohne Flugzeiten); der Tooltip nennt den nötigen Schalter
local function requires(definition, ...)
  return Builder.Requires(definition, "any", { ... })
end

-- Wie requires, aber alle Einstellungen müssen an sein (Kette: die Unteroption einer Unteroption)
local function requiresAll(definition, ...)
  return Builder.Requires(definition, "all", { ... })
end

-- Unteroption: requires + nur im Modus "Erweitert" ("Einfach" zeigt nur die Hauptschalter einer Seite)
local function dependent(definition, ...)
  return advanced(requires(definition, ...))
end

local function dependentAll(definition, ...)
  return advanced(requiresAll(definition, ...))
end

local function percent(value)
  return value .. "%"
end

local function toPercent(fraction)
  return math.floor(fraction * 100 + 0.5)
end

-- Sichtbarkeitsregel einer Anzeige (DisplayVisibility.lua) als Auswahlliste; modes optional (Standard: alle Regeln)
local function addVisibilityDropdown(label, setting, modes)
  builder.AddDropdown({
    label = label,
    setting = setting,
    choices = function()
      local choices = {}
      for i, mode in ipairs(modes or ns.DisplayVisibility.MODES) do choices[i] = { key = mode } end
      return choices
    end,
    get = function(db) return db[setting] end,
    set = function(key) ns.Set(setting, key) end,
    nameOf = function(key) return L["VISIBILITY_" .. key:upper()] end,
  })
end

-- Größe einer Anzeige (Lib/Frames.lua, db.frames[id].scale); der Edit-Modus kann sie auch per Mausrad ändern;
-- enabled(db) optional (ausgegraut, solange die Anzeige aus ist), isAdvanced optional (nur mit allen Optionen)
-- Knopf "Vorschau" für eine verschiebbare Anzeige (Beispielinhalt wie im Edit-Modus): an bis "Vorschau beenden",
-- Seitenwechsel oder Schließen
local function addFramePreview(label, id)
  builder.AddPreviewButton(label, {
    start = function() ns.Frames.SetPreview(id, true) end,
    stop = function() ns.Frames.SetPreview(id, false) end,
    active = function() return ns.Frames.IsPreviewing(id) end,
  })
end

-- Knopf "Vorschau: <Was>" mit mehreren Beispielen: jeder Klick löst den nächsten Schritt aus (Funktion aus steps(), z.B. ein
-- Hinweis wie echt); die Einblendungen warten höchstens zu viert, daher nicht alle auf einmal
local function addPreviewCycle(label, steps)
  local index = 0
  addButton(label, function()
    local list = steps()
    if #list == 0 then return end
    index = index % #list + 1
    list[index]()
  end)
end

local function addFrameScaleSlider(label, id, enabled, isAdvanced)
  local Frames = ns.Frames
  addSlider({
    label = label,
    advanced = isAdvanced,
    enabled = enabled,
    min = toPercent(Frames.MIN_SCALE),
    max = toPercent(Frames.MAX_SCALE),
    step = 5,
    get = function() return toPercent(Frames.GetScale(id)) end,
    set = function(value) Frames.SetScale(id, value / 100) end,
    format = percent,
    reset = { get = function() return Frames.GetStoredScale(id) end, set = function(scale) Frames.SetStoredScale(id, scale) end,
      default = function() return nil end },
  })
end

-- Kontur der Schrift (Hauptfenster > Aussehen; auf der Stream-Seite als Abkürzung, weil OBS-Szenen sie brauchen)
local function addOutlineChooser(isAdvanced)
  local outlines = {}
  for i, key in ipairs(ns.Theme.OUTLINE_ORDER) do
    outlines[i] = { value = key, name = localized("OUTLINE_" .. key:upper()) }
  end
  addChooser({ label = "THEME_OUTLINE", setting = "themeOutline", choices = outlines, advanced = isAdvanced })
end

-- Minimap-Button an/aus (Zurücksetzen je Unterseite): nur hide, nicht die Position am Rand
local minimapReset = {
  get = function() return ns.db.minimap.hide end,
  set = function(hidden) ns.db.minimap.hide = hidden end,
  default = function() return ns.Database.SettingDefault("minimap").hide end,
}

-- Weitere Module hängen Abschnitte an eine Seite an: ExtendPage(Seite, fn) vor dem Aufbau der Seite (Datei früher in
-- der .toc), die Seitendatei ruft vor FinishPage RunExtensions(Seite) auf; fn baut mit den Bausteinen unten.
local pageExtensions = {}
local function extendPage(pageKey, fn)
  pageExtensions[pageKey] = pageExtensions[pageKey] or {}
  table.insert(pageExtensions[pageKey], fn)
end
local function runExtensions(pageKey)
  for _, fn in ipairs(pageExtensions[pageKey] or {}) do fn() end
end

-- Gemeinsame Bausteine für die Reiter-Dateien (UI/Options/*.lua)
ns.OptionsCore = {
  extendPage = extendPage, runExtensions = runExtensions,
  builder = builder,
  tabEditModes = {},  -- Reiter-Key -> Edit-Modus des eingebetteten Addons (Fußknopf "Layout bearbeiten", Window.lua)
  addPage = addPage, finishPage = finishPage, addSection = addSection, addSlider = addSlider,
  addToggles = addToggles, addButton = addButton, addFooterButton = addFooterButton,
  addChooser = addChooser, addDropdown = builder.AddDropdown, addFramePreview = addFramePreview, addPreviewCycle = addPreviewCycle,
  addHint = addHint, addSubPage = addSubPage, finishSubPages = finishSubPages,
  toggle = toggle, localized = localized, advanced = advanced, requires = requires, requiresAll = requiresAll,
  dependent = dependent, dependentAll = dependentAll,
  percent = percent, toPercent = toPercent, addOutlineChooser = addOutlineChooser, minimapReset = minimapReset,
  addVisibilityDropdown = addVisibilityDropdown, addFrameScaleSlider = addFrameScaleSlider,
}
