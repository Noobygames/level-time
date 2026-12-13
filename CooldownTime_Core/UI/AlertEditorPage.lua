-- Seite "Alarm-Editor" der Einstellungen (Aufbau ruft UI/OptionsPages.lua): oben wird ein Alarm der Klasse gewählt, darunter
-- stehen seine Einstellungen (Assist/RuleConfig.lua): Aktiv und Ton (einzige Stelle für den Ton je Alarm), Auslöser
-- (Stapel, Restzeit; bei Gegenstands-Alarmen die Höchstzahl), Bedingung, im eingeklappten Abschnitt "Aussehen"
-- Leuchtart, Farbe, Text im Symbol und der Zauber, der auf der Aktionsleiste leuchtet (Assist/ActionGlow.lua), dazu
-- Zurücksetzen auf die Klassen-Voreinstellung (einzeln und alle). Stapel und Restzeit sind gesperrt, wo sie nicht greifen
-- (der Baukasten kann Zeilen nicht je Auswahl ausblenden).
-- Im Kampf kann Forever Werte nicht lesen: Stapel-Schwelle und Bedingungen wirken über Blizzards Knöpfe, Restzeit und Text
-- nur außerhalb des Kampfs (steht in den Tooltips).
CooldownTimeCore.Define("UI/AlertEditorPage", function(_, ns)
local L = ns.L
local Rules, Config, Effects = ns.AuraRules, ns.RuleConfig, ns.AlertEffects

local Editor = {}
ns.AlertEditor = Editor

local PREFIX = { cond = "CT_COND_", glow = "CT_GLOWTYPE_", text = "CT_TEXTCHOICE_", color = "CT_COLOR_" }
local SOUND_OFF, SOUND_GLOBAL = "off", "global"  -- Schlüssel der Tonwahl neben den Datei-IDs
local TEXTS_WITHOUT_STACKS = { "none", "time" }  -- Text im Symbol für Alarme ohne Stapel
local selectedId  -- Regel-Id des gewählten Alarms (nil = erster der Klasse)

-- Gewählter Alarm (erster der Klasse, solange nichts gewählt ist)
function Editor.Selected()
  local first
  for _, rule in ipairs(Rules.ForPlayer()) do
    if Rules.Available(rule) then
      first = first or rule
      if rule.id == selectedId then return rule end
    end
  end
  return first
end

function Editor.Select(id) selectedId = id end

local function soundName(key)
  if key == SOUND_GLOBAL then return L.CT_SOUND_GLOBAL end
  for _, sound in ipairs(Effects.SOUNDS) do
    if sound.file == key then return L[sound.nameKey] end
  end
  return L.CT_SOUND_OFF
end

-- Ton des Alarms: aus, der globale Alarmton oder eine Datei aus der Liste (UI/AlertEffects.lua, SOUNDS)
local function soundChoice(rule)
  if ns.db.noSound[rule.id] then return SOUND_OFF end
  return Config.Get(rule, "sound") or SOUND_GLOBAL
end

local function setSound(rule, key)
  ns.SetBatch(function(db)
    db.noSound[rule.id] = key == SOUND_OFF or nil
    local file = type(key) == "number" and key or nil
    local cfg = db.ruleCfg[rule.id] or {}
    cfg.sound = file
    db.ruleCfg[rule.id] = next(cfg) and cfg or nil
  end)
  if type(key) == "number" and not ns.db.asMute then Effects.PlayFile(key) end  -- Probe
end

-- Vorschau des gewählten Alarms im Editor (UI/AlertPreview.lua) als festes Feld rechts neben den Einstellungen
-- (builder.SetSidePanel); jede Änderung im Editor zeichnet sie sofort über refreshPreview neu (kein Polling).
local preview

-- Bausatz der Vorschau des gewählten Alarms (Tests)
function Editor.PreviewKit()
  local rule = Editor.Selected()
  return rule and preview.Kit(rule)
end

local function refreshPreview()
  if preview then preview.Draw(Editor.Selected()) end
end

local function buildPreview(builder)
  builder.SetSidePanel({
    width = ns.AlertPreview.WIDTH,
    build = function(frame)
      preview = ns.AlertPreview.New(frame)
      Editor.previewTitle = preview.title
    end,
    refresh = function()
      Editor.previewTitle:SetText(L.CT_SECTION_EDITOR_PREVIEW)
      refreshPreview()
    end,
  })
end

-- builder = Baustein von OptionsPages (bindet die Datenbank von Cooldown Time), refresh = Seite neu lesen
function Editor.Build(builder, refresh)
  buildPreview(builder)
  local function active() return Editor.Selected() ~= nil end
  -- Einstellung des gewählten Alarms ändern und die Vorschau sofort nachziehen (auch beim Ziehen eines Reglers)
  local function change(key, value, deferred)
    Config.Set(Editor.Selected(), key, value, deferred)
    refreshPreview()
  end
  local function isStacks() return active() and Editor.Selected().condition == "stacks" end
  local function isItem() return active() and Editor.Selected().condition == "item" end
  local function isBuff() return active() and not Rules.Warns(Editor.Selected()) end
  local function dropdown(label, key, values, enabled)
    builder.AddDropdown({
      label = label, enabled = enabled or active,
      choices = function()
        local choices = {}
        for _, value in ipairs(type(values) == "function" and values() or values) do choices[#choices + 1] = { key = value } end
        return choices
      end,
      get = function() return active() and Config.Get(Editor.Selected(), key) or "default" end,
      nameOf = function(value) return L[PREFIX[key] .. value:upper()] end,
      set = function(value) change(key, value ~= "default" and value or nil) end,
    })
  end

  builder.AddSection("CT_SECTION_EDITOR")
  builder.AddDropdown({
    label = "CT_EDITOR_ALERT", enabled = active,
    choices = function()
      local choices = {}
      for _, rule in ipairs(Rules.ForPlayer()) do
        if Rules.Available(rule) then choices[#choices + 1] = { key = rule.id } end
      end
      return choices
    end,
    get = function() return Editor.Selected() and Editor.Selected().id end,
    nameOf = function(id)
      for _, rule in ipairs(Rules.ForPlayer()) do
        if rule.id == id then return Rules.DisplayName(rule) end
      end
      return L.CT_SOUNDS_AURA_NONE
    end,
    set = function(id)
      selectedId = id
      refreshPreview()
      refresh()
    end,
  })
  builder.AddToggles({
    { label = "CT_OPT_ENABLE", enabled = active,
      get = function(db) return Editor.Selected() ~= nil and not db.disabled[Editor.Selected().id] end,
      set = function(checked)
        local id = Editor.Selected().id
        ns.SetBatch(function(db) db.disabled[id] = (not checked) or nil end)
        refreshPreview()
      end },
  })
  builder.AddDropdown({
    label = "CT_EDITOR_SOUND", enabled = function() return active() and Editor.Selected().effects.sound end,
    choices = function()
      local choices = { { key = SOUND_OFF }, { key = SOUND_GLOBAL } }
      for _, sound in ipairs(Effects.SOUNDS) do choices[#choices + 1] = { key = sound.file, group = L[sound.groupKey] } end
      return choices
    end,
    get = function() return active() and soundChoice(Editor.Selected()) or SOUND_OFF end,
    nameOf = soundName,
    set = function(key)
      setSound(Editor.Selected(), key)
      refreshPreview()
    end,
  })
  -- Probehören des gewählten Tons: Kanal wie beim echten Alarm (Effects.PlayFile nimmt den eingestellten)
  builder.AddButton("CT_SOUND_PLAY", function()
    Effects.PlayFile(Config.SoundFile(Editor.Selected()))
  end, { enabled = function()
    return active() and Editor.Selected().effects.sound and soundChoice(Editor.Selected()) ~= SOUND_OFF
  end })
  -- Standardton aller Alarme mit Ton "Standard"; die Wahl spielt ihn zur Probe (AuraAlerts.Refresh)
  local sounds = {}
  for _, sound in ipairs(Effects.SOUNDS) do
    sounds[#sounds + 1] = { value = sound.file, name = ns.OptionsBuilder.Localized(sound.nameKey),
      group = ns.OptionsBuilder.Localized(sound.groupKey) }
  end
  builder.AddChooser({ label = "CT_SOUND_CHOICE", setting = "soundFile", choices = sounds,
    enabled = function() return active() and Editor.Selected().effects.sound end })

  builder.AddSection("CT_SECTION_EDITOR_WHEN")
  builder.AddSlider({
    label = "CT_EDITOR_STACKS", visible = isStacks, enabled = isStacks,  -- enabled: Rückfall bei älterem Level Time Core
    min = Config.STACKS_MIN, max = Config.STACKS_MAX, step = 1,
    get = function() return active() and Config.Get(Editor.Selected(), "stacks") or Config.STACKS_MIN end,
    set = function(value) change("stacks", value, true) end,
    format = function(value) return tostring(value) end,
  })
  builder.AddSlider({
    label = "CT_EDITOR_REMAINING", visible = isBuff, enabled = isBuff,
    min = 0, max = Config.REMAINING_MAX, step = Config.REMAINING_STEP,
    get = function() return active() and Config.Get(Editor.Selected(), "remaining") or 0 end,
    set = function(value) change("remaining", value, true) end,
    format = function(value) return value == 0 and L.CT_SOUND_OFF or (value .. " s") end,
  })
  builder.AddSlider({
    label = "CT_EDITOR_ITEM_COUNT", visible = isItem, enabled = isItem,
    min = 0, max = Config.COUNT_MAX, step = 1,
    get = function() return active() and Config.Get(Editor.Selected(), "count") or 0 end,
    set = function(value) change("count", value, true) end,
    format = function(value) return tostring(value) end,
  })
  dropdown("CT_EDITOR_CONDITION", "cond", Config.CONDITIONS)
  builder.AddCollapsedSection("CT_SECTION_WHEN_SHOWN")
  ns.ConditionOptions.Add(builder, function() return active() and "alert:" .. Editor.Selected().id or nil end)

  -- Aussehen: selten gebraucht, daher eingeklappt
  builder.AddCollapsedSection("CT_SECTION_EDITOR_LOOK")
  dropdown("CT_EDITOR_GLOW", "glow", Config.GLOW_TYPES)
  dropdown("CT_EDITOR_COLOR", "color", { "default", unpack(Config.COLOR_ORDER) })
  -- Stapel-Texte nur bei Stapel-Alarmen
  dropdown("CT_EDITOR_TEXT", "text", function() return isStacks() and Config.TEXTS or TEXTS_WITHOUT_STACKS end, isBuff)
  -- Leuchten auf der Aktionsleiste: "keiner" oder ein aktiver Zauber des Zauberbuchs (gleichnamige Ränge als ein Eintrag)
  builder.AddDropdown({
    label = "CT_EDITOR_ACTIONGLOW", enabled = isBuff,
    choices = function()
      local choices = { { key = Config.GLOW_SPELL_NONE } }
      for _, spell in ipairs(ns.CooldownSpells.SpellBook(true)) do choices[#choices + 1] = { key = spell.spellId } end
      return choices
    end,
    -- gespeicherter Rang (z.B. Voreinstellung Rang 1) zeigt auf die Zeile gleichen Namens (höchster Rang)
    get = function()
      local key = active() and Config.Get(Editor.Selected(), "glowSpell") or Config.GLOW_SPELL_NONE
      local name = type(key) == "number" and C_Spell.GetSpellName(key)
      for _, spell in ipairs(name and ns.CooldownSpells.SpellBook(true) or {}) do
        if spell.name == name then return spell.spellId end
      end
      return key
    end,
    nameOf = function(key)
      if key == Config.GLOW_SPELL_NONE then return L.CT_ACTIONGLOW_NONE end
      return C_Spell.GetSpellName(key) or tostring(key)
    end,
    set = function(key) change("glowSpell", key) end,
  })
  builder.AddSection("CT_SECTION_EDITOR_RESET")
  local confirmAll = ns.Widgets.ConfirmPopup(ns.PopupKey("RESET_ALERTS"), "CT_EDITOR_RESET_ALL_ASK", function()
    Config.ResetAll()
    refresh()
  end)
  builder.AddButton("CT_EDITOR_RESET", function()
    Config.Reset(Editor.Selected())
    refresh()
  end, { enabled = active })
  builder.AddButton("CT_EDITOR_RESET_ALL", function() confirmAll() end)
end
end)
