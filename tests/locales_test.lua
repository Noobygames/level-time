-- Sprachen aller Addons: jede Sprachdatei hat jeden Text mit denselben Platzhaltern wie Englisch.
local locales = addon.locales
local english = locales.enUS

-- Addon-Ordner mit Locales/<Sprache>.lua. Die Dateien werden einzeln geladen: im Spiel füllen Rückfalltexte die Lücken.
local LOCALE_FOLDERS = { "Locales", "StreamGoal/Locales", "BattleTime/Locales", "CooldownTime_Core/Locales",
  "CooldownTime/Locales", "ShamanTimeForever/Locales", "PaladinTimeForever/Locales" }

local function loadTexts(folder, language)
  local texts = {}
  local ns = { locales = texts, AddLocale = function(code, strings) texts[code] = strings end }
  local engine = CooldownTimeCore
  CooldownTimeCore = ns  -- CooldownTime_Core/Locales weisen direkt CooldownTimeCore.locales zu
  assert(loadfile(ADDON_DIR .. "/" .. folder .. "/" .. language .. ".lua"))("Test", ns)
  CooldownTimeCore = engine
  return texts[language]
end

-- Platzhalter in Reihenfolge samt Genauigkeit, z.B. "%s %.1f"; Datumsformate (%d.%m.) dürfen anders ordnen
local function placeholders(text)
  local result = {}
  for spec in text:gsub("%%%%", ""):gmatch("%%[%-+#0]*%d*%.?%d*%a") do table.insert(result, spec) end
  if text:find("%%m") then table.sort(result) end
  return table.concat(result, " ")
end

local function checkFolder(folder)
  local source = loadTexts(folder, "enUS")
  expectTrue(folder .. ": englische Texte", source ~= nil and next(source) ~= nil)
  for _, language in ipairs(addon.languages) do
    local strings, prefix = loadTexts(folder, language.code) or {}, folder .. " " .. language.code
    for key, text in pairs(source) do
      if strings[key] == nil then
        expectTrue(prefix .. " fehlt " .. key, false)
      else
        expect(prefix .. " Platzhalter " .. key, placeholders(strings[key]), placeholders(text))
      end
    end
    for key, text in pairs(strings) do
      expectTrue(prefix .. " hat überzähligen Text " .. key, source[key] ~= nil)
      -- Schutz vor Werkzeug-Fehlern: Git Bash macht aus "/played" sonst "C:/Program Files/Git/played"
      expect(prefix .. " Dateipfad in " .. key, text:find("^%a:/"), nil)
    end
  end
end
for _, folder in ipairs(LOCALE_FOLDERS) do checkFolder(folder) end

-- Standardsprache folgt dem Client
local originalGetLocale = GetLocale
for clientLocale, expected in pairs({ deDE = "deDE", frFR = "frFR", esES = "esES", esMX = "esES", ruRU = "enUS" }) do
  GetLocale = function() return clientLocale end
  expect("Standardsprache für " .. clientLocale, addon.DefaultLanguage(), expected)
end
GetLocale = originalGetLocale

-- Umschalten in den Einstellungen
wow.login()
SlashCmdList.LEVELTIMER("config")
-- Mit "Automatisch" sind es fünf Einträge: Auswahlliste öffnen, dann die Sprache wählen (LT-308)
wow.click(addon.L.LANGUAGE_AUTO)
expectTrue("Reiter Français", wow.click("Français"))
expect("französische Texte", addon.L.ROW_DEATHS, "Morts")
wow.click("Français")
expectTrue("Reiter Español", wow.click("Español"))
expect("spanische Texte", addon.L.ROW_DEATHS, "Muertes")
SlashCmdList.LEVELTIMER("history")
expectTrue("Historie auf Spanisch", wow.click("Gráficos"))

-- Gruppensuche-Fenster (LT-305): deutsche Texte dürfen nicht dem Englischen gleichen (außer gleichen Wörtern)
local SAME_IN_GERMAN = { LFG_COL_LEVEL = true, LFG_LEVELS = true, LFG_ROLE_TANK = true,
  LFG_SIDE_TAB_LFGF = true, LFG_FILTER_LEVEL = true }  -- Addonname bzw. gleiches Wort
for key, text in pairs(english) do
  -- Sprachnamen stehen in jeder Sprache in der Eigenbezeichnung (LT-312)
  if key:find("^LFG_") and not key:find("^LFG_LANGUAGE_") and not SAME_IN_GERMAN[key] then
    expectTrue("deDE übersetzt " .. key, locales.deDE[key] ~= text)
  end
end
