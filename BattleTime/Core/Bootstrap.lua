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
  -- (wie CORE_MISSING in Core/Bootstrap.lua)
  rawset(namespace, "INERT", true)  -- Dateien, die Fenster anlegen, brechen damit früh ab (Platzhalter-Werte sind keine Namen)
end

-- Einmalige Meldung nach dem Login (Chat steht dann; beim Laden ginge sie im Login-Rauschen unter). Wie makeInert
-- hier und in Core/Bootstrap.lua (Level Time) doppelt, weil die veraltete Basis keine gemeinsame
-- Hilfe hat; englisch, weil keine Texte geladen sind.
local WARNING_DELAY_SECONDS = 5
local function warnOutdated(name, target, reason)
  local frame = CreateFrame("Frame")
  frame:RegisterEvent("PLAYER_LOGIN")
  frame:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    C_Timer.After(WARNING_DELAY_SECONDS, function()
      print("|cffff5555" .. name .. ":|r " .. name .. " is disabled: " .. target .. " " .. reason .. " "
        .. "Update " .. target .. " (CurseForge, Wago or your addon manager) and restart the game.")
    end)
  end)
end

-- Veraltete Basis (fehlende Module): lesbare Meldung statt Lua-Fehlerflut
if not (LevelTimerCore and (LevelTimerCore.API or 0) >= 10) then
  warnOutdated("Battle Time", "Level Time Core", "is too old or missing.")
  makeInert(ns)
  return
end

-- Level Time vor 4.x hat LevelTimerAPI, aber nicht die Einhängepunkte (und meldet die Battleground-Einstellungen selbst an).
-- Erkennung: Marke BATTLETIME_HOST (ab 4.2) oder die Einhängefunktion SetExternalView (seit 4.0, ohne Marke)
local function canHost(api)
  if api.BATTLETIME_HOST then return true end
  local model = rawget(api, "WindowModel")
  return type(model) == "table" and model.SetExternalView ~= nil
end
if LevelTimerAPI and not canHost(LevelTimerAPI) then
  warnOutdated("Battle Time", "Level Time", "is too old for it.")
  makeInert(ns)
  return
end

if LevelTimerAPI then
  ns.HOSTED = true
  -- Eigener Besitzer im Edit-Modus und eigene Sperre von Level Time (Lib/Frames.lua: owner); allein gilt der Standard
  ns.LOCK_SETTING = "battleTimeLocked"
  ns.EDIT_OWNER = { id = "BattleTime", name = "Battle Time", lockKey = ns.LOCK_SETTING }
  setmetatable(ns, { __index = LevelTimerAPI })
  -- Texte von Level Time zuerst; Schlüssel, die eine ältere Version nicht kennt, kommen aus Battle Times eigenen Tabellen
  -- (Locales/*.lua füllen ns.ownLocales)
  local ownLocales = { enUS = {} }
  ns.ownLocales = ownLocales
  local hostL = LevelTimerAPI.L
  ns.L = setmetatable({}, {
    __index = function(_, key)
      local text = hostL[key]
      if text ~= key then return text end
      local strings = ownLocales[ns.Language()] or ownLocales.enUS
      return strings[key] or ownLocales.enUS[key] or key
    end,
  })
else
  LevelTimerCore.Embed(addonName, ns, { displayName = "Battle Time", addonId = "BattleTime" })
  ns.LOCK_SETTING = "locked"
end
