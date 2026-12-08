-- Battle Time läuft auf zwei Arten:
--   Alles-in-einem (Level Time geladen, lädt vorher per OptionalDeps): Battle Time hängt sich wie Level Time Goals in
--   Level Time ein. Lesen geht über den Namespace von Level Time (Einstellungen in LevelTimerDB, Texte, Events,
--   Fenster-Register und Edit-Modus, Charakter-Daten); eigene Module bleiben in diesem Namespace (BattleTimeAPI).
--   Allein: eigener Unterbau aus LevelTimer_Core, Einstellungen und Partien in BattleTimeDB (Core/Database.lua).
local addonName, ns = ...

BattleTimeAPI = ns

-- Der Namespace wird zum stillen Platzhalter: jeder Zugriff, Aufruf und jede Zuweisung der folgenden Dateien läuft ins
-- Leere, statt mit Lua-Fehlern abzubrechen (eine .toc lässt sich nicht vorzeitig beenden). Steht hier und in
-- Core/Bootstrap.lua (Level Time), weil eine veraltete Basis diese Hilfe selbst nicht hat;
-- Meldung englisch, weil noch keine Texte geladen sind.
local function makeInert(namespace)
  local inert = {}
  local function swallow() return inert end
  setmetatable(inert, { __index = swallow, __newindex = function() end, __call = swallow, __concat = swallow,
    __add = swallow, __sub = swallow, __mul = swallow, __div = swallow, __unm = swallow })
  for key in pairs(namespace) do namespace[key] = nil end
  setmetatable(namespace, getmetatable(inert))
end


-- Veraltete Basis (fehlende Module): lesbare Meldung statt Lua-Fehlerflut
if not (LevelTimerCore and (LevelTimerCore.API or 0) >= 3) then
  print("|cffff5555Battle Time:|r Level Time Core is outdated or missing, please update it.")
  makeInert(ns)
  return
end

if LevelTimerAPI then
  ns.HOSTED = true
  setmetatable(ns, { __index = LevelTimerAPI })
else
  LevelTimerCore.Embed(addonName, ns, { displayName = "Battle Time", addonId = "BattleTime" })
end
