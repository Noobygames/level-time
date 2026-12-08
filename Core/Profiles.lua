-- Einstellungs-Profile von Level Time: benannte Sätze von Einstellungen, je Charakter eines gewählt
-- (Logik in Lib/ProfileStore.lua). ns.db (LevelTimerDB) bleibt der aktive Stand; Profile sind Kopien in
-- LevelTimerDB.profiles. Beim Wechsel und beim Logout wird der aktive Stand ins aktive Profil zurückgeschrieben,
-- beim Login lädt jeder Charakter sein Profil (LevelTimerDB.characterProfiles).
local _, ns = ...
local L = ns.L

local Profiles = ns.ProfileStore.New({
  db = function() return ns.db end,
  characterKey = function() return ns.characterKey end,
  -- alle Charaktere mit Statistiken (für "genutzt von N Charakteren" auf dem Reiter Profile)
  characterKeys = function()
    local keys = {}
    for key in pairs(ns.Database.GetCharacters()) do table.insert(keys, key) end
    return keys
  end,
  normalize = function(db)
    ns.Database.MoveLegacyKeys(db)  -- Profil aus einer älteren Version (Positionen je Anzeige, Anordnung)
    ns.Database.CheckSisterSettings(db)  -- ohne Battle Time importierte bg*-Werte
    ns.Database.ApplySettingDefaults(db)
  end,
  sanitize = function(settings) return ns.Database.SanitizeSettings(settings) end,
  apply = function() ns.ApplySettings() end,
  -- cvarOriginals: Werte des Spielers vor unseren CVar-Änderungen (CVars.lua), gehören zum Account, nicht zum Profil
  -- language: gehört zum Spieler, nicht zum Profil (ein geteiltes Profil soll die Sprache nicht umstellen)
  -- lfgPlayers: Mitspieler-Liste der Gruppensuche (Namen, Bewertungen) ist Daten des Accounts, keine Einstellung
  -- hiddenHints, changelogAutoShow: was der Spieler nicht mehr sehen will, gilt für den Account; ein anderes oder
  -- importiertes Profil soll ausgeblendete Hinweise und das Changelog-Fenster nicht zurückbringen
  -- lfgLanguageBackup: Blizzards Sprachfilter der Gruppensuche gilt accountweit, seine Sicherung also auch
  -- bgLearned, bgAssaultStarts: gelernte Eroberungszeiten und Punkte-Raten sowie gemerkte Angriffsanfänge von Battle Time
  -- sind Messwerte des Servers, keine Einstellung
  metaKeys = { "cvarOriginals", "language", "lfgPlayers", "hiddenHints", "changelogAutoShow", "lfgLanguageBackup",
    "optionsWindows", "bgLearned", "bgAssaultStarts" },
  defaultName = "Default",  -- angezeigt als L.PROFILE_DEFAULT
  defaultLabel = function() return L.PROFILE_DEFAULT end,
  debug = function(fmt, ...) ns.Debug("profiles", fmt, ...) end,
})
ns.Profiles = Profiles

-- Umbenannter Charakter behält sein gewähltes Profil (läuft beim Laden der Daten, vor LoadForCharacter)
ns.Database.OnCharacterRenamed(function(oldKey, newKey)
  local assignments = LevelTimerDB and LevelTimerDB.characterProfiles
  if type(assignments) ~= "table" or assignments[newKey] ~= nil then return end
  assignments[newKey], assignments[oldKey] = assignments[oldKey], nil
end)

-- Login: Profil des Charakters laden (vor dem ersten ApplySettings, also vor allen Fenstern)
ns.OnLogin(Profiles.LoadForCharacter)

ns.OnLogout(Profiles.StoreActive)
