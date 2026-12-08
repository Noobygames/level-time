-- Erste Datei von Level Time: baut die Basis-Module aus LevelTimer_Core für diesen Namespace (Texte, Events,
-- Standardwerte, Format, Fenster-Bausteine). Alles Weitere in der .toc setzt darauf auf.
local addonName, ns = ...

-- Der Namespace wird zum stillen Platzhalter: jeder Zugriff, Aufruf und jede Zuweisung der folgenden Dateien läuft ins
-- Leere, statt mit Lua-Fehlern abzubrechen (eine .toc lässt sich nicht vorzeitig beenden). Steht hier und in
-- BattleTime/Core/Bootstrap.lua, weil eine veraltete Basis diese Hilfe selbst nicht hat;
-- Meldung englisch, weil noch keine Texte geladen sind.
local function makeInert(namespace)
  local inert = {}
  local function swallow() return inert end
  setmetatable(inert, { __index = swallow, __newindex = function() end, __call = swallow, __concat = swallow,
    __add = swallow, __sub = swallow, __mul = swallow, __div = swallow, __unm = swallow })
  for key in pairs(namespace) do namespace[key] = nil end
  setmetatable(namespace, getmetatable(inert))
end

-- Ist die Basis veraltet (gleicher Ordner nicht mit aktualisiert), fehlen ihr Module: lesbare Meldung statt Lua-Fehlerflut
if not (LevelTimerCore and (LevelTimerCore.API or 0) >= 3) then
  print("|cffff5555Level Time:|r Level Time Core is outdated or missing, please update it.")
  makeInert(ns)
  return
end

LevelTimerCore.Embed(addonName, ns, { displayName = "Level Time", addonId = "LevelTimer" })
