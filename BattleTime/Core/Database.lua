-- Gespeicherte Daten ohne Level Time: BattleTimeDB = { settings = { ... }, characters = { ["Name-Realm"] = { guid, realm,
-- battlegrounds = { Partie, ... } } } }. Standardwerte melden die Module mit ns.RegisterDefaults an. Mit Level Time
-- (ns.HOSTED) liegen Einstellungen und Partien weiter in LevelTimerDB/LevelTimerStatsDB.
local _, ns = ...
if ns.HOSTED then return end

local Client = ns.Client

-- Allein ist die Schlachtfeld-Anzeige von Anfang an an: sie ist das Herzstück des Addons und lässt sich im eigenen
-- Einstellungsfenster abschalten (mit Level Time ist sie aus, bis der Spieler sie dort einschaltet, LT-613)
local STANDALONE_DEFAULTS = { bgDisplay = true }

-- Zurücksetzen (Seite und einzelne Einstellung) und die Markierung "geändert" lesen denselben Standard wie load()
local coreSettingDefault = ns.SettingDefault
function ns.SettingDefault(key)
  if STANDALONE_DEFAULTS[key] ~= nil then return ns.CopyValue(STANDALONE_DEFAULTS[key]) end
  return coreSettingDefault(key)
end

-- Einstellungen, die sonst Level Time anmeldet (Core/Database.lua dort): Sprache und Minimap-Knopf
ns.RegisterDefaults({
  settings = {
    language = ns.AUTO_LANGUAGE,  -- folgt dem Client, bis bewusst gewählt
    minimap = { hide = false, angle = 225 },
    optionsWindows = {},  -- Größe, Position und letzte Seite des Einstellungsfensters (OptionsBuilder)
  },
})

-- Daten des Charakters: zuerst über die GUID (Realm fehlt in WoW Forever früh beim Login evtl., dann wäre der
-- Schlüssel ein anderer), sonst über "Name-Realm"; ein früher ohne Realm angelegter Eintrag zieht auf den richtigen
-- Schlüssel um, sobald der Realm bekannt ist.
local function loadCharacter(characters)
  local guid, name, realm = UnitGUID("player"), UnitName("player"), Client.RealmName()
  local key = Client.CharacterKey(name, realm ~= "" and realm or (guid or "?"))
  for oldKey, data in pairs(characters) do
    if guid and data.guid == guid and oldKey ~= key then
      if realm == "" then return oldKey, data end
      if characters[key] == nil then characters[oldKey], characters[key] = nil, data end  -- nie Daten überschreiben
      break
    end
  end
  local character = characters[key] or { battlegrounds = {} }
  character.guid = guid or character.guid
  if realm ~= "" then character.realm = realm end
  characters[key] = character
  return key, character
end

local function load()
  BattleTimeDB = BattleTimeDB or {}
  BattleTimeDB.settings = BattleTimeDB.settings or {}
  BattleTimeDB.characters = BattleTimeDB.characters or {}
  local settings = BattleTimeDB.settings
  for key, value in pairs(ns.defaults.settings) do
    if settings[key] == nil then
      if STANDALONE_DEFAULTS[key] ~= nil then value = STANDALONE_DEFAULTS[key] end
      settings[key] = ns.CopyValue(value)  -- Tabellen (minimap) nicht mit den Standardwerten teilen
    end
  end
  ns.db = settings
  ns.characterKey, ns.character = loadCharacter(BattleTimeDB.characters)
end

-- Daten eines Charakters (nil, wenn keine gespeichert sind)
function ns.CharacterData(key)
  return BattleTimeDB and BattleTimeDB.characters[key]
end

ns.RegisterEvent("PLAYER_LOGIN", function() ns.RunLogin(load) end)
