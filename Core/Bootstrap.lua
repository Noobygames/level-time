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
  -- Marke für Dateien, die Fenster anlegen (UI/*Window.lua, RunLootList, RunTimeline): "if ns.CORE_MISSING then return end".
  -- Im normalen Namespace nie gesetzt (nil); im Platzhalter ist jeder Schlüssel wahr, rawset macht es ausdrücklich.
  -- Gilt gleich für ns.INERT in BattleTime/Core/Bootstrap.lua.
  rawset(namespace, "CORE_MISSING", true)
end

-- Einmalige Meldung nach dem Login (Chat steht dann; beim Laden ginge sie im Login-Rauschen unter). Wie makeInert
-- hier und in BattleTime/Core/Bootstrap.lua doppelt, weil die veraltete Basis keine gemeinsame
-- Hilfe hat; englisch, weil keine Texte geladen sind.
local WARNING_DELAY_SECONDS = 5
local function warnOutdatedCore(name)
  local frame = CreateFrame("Frame")
  frame:RegisterEvent("PLAYER_LOGIN")
  frame:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    C_Timer.After(WARNING_DELAY_SECONDS, function()
      print("|cffff5555" .. name .. ":|r " .. name .. " is disabled: Level Time Core is too old or missing. "
        .. "Update Level Time Core (CurseForge, Wago or your addon manager) and restart the game.")
    end)
  end)
end

-- Ist die Basis veraltet (gleicher Ordner nicht mit aktualisiert), fehlen ihr Module: lesbare Meldung statt Lua-Fehlerflut
if not (LevelTimerCore and (LevelTimerCore.API or 0) >= 10) then
  warnOutdatedCore("Level Time")
  makeInert(ns)
  return
end

LevelTimerCore.Embed(addonName, ns, { displayName = "Level Time", addonId = "LevelTimer" })
