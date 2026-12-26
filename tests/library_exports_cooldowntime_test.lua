-- Schnittstellen der beiden Bibliotheken (LevelTimer_Core, CooldownTime_Core) gegen den festgehaltenen Stand in
-- tests/library_exports.lua. Addons und Bibliotheken werden einzeln aktualisiert: ändert sich, was eine Bibliothek
-- anbietet, muss ihre API-Nummer steigen, sonst hält ein neues Addon eine alte Bibliothek für passend und wirft Fehler.
-- Schlägt der Test fehl: API erhöhen, die Bootstraps darauf anheben (siehe *outdated_core*, *outdated_engine*) und die
-- gemeldeten Namen in tests/library_exports.lua nachtragen; entfernte Namen dürfen keine veröffentlichten Addons nutzen.
-- Auch von era_library_exports_cooldowntime_test.lua und forever_library_exports_cooldowntime_test.lua geladen.
local recorded = dofile(ADDON_DIR .. "/tests/library_exports.lua")

local function sorted(set)
  local names = {}
  for name in pairs(set) do names[#names + 1] = name end
  table.sort(names)
  return names
end

-- "Modul" bzw. "Modul.Name" für alles, was embed in einen leeren Namespace legt; before = was vorher schon da war
local function exportsOf(ns, before)
  local names = {}
  for module, value in pairs(ns) do
    if type(module) == "string" and not before[module] then
      names[module] = true
      if type(value) == "table" and module ~= "L" then
        for name in pairs(value) do
          if type(name) == "string" then names[module .. "." .. name] = true end
        end
      end
    end
  end
  return names
end

local function difference(left, right)
  local missing = {}
  for name in pairs(left) do
    if not right[name] then missing[name] = true end
  end
  return table.concat(sorted(missing), " ")
end

local function check(library, api, names)
  local expected = {}
  for name in recorded[library].names:gmatch("%S+") do expected[name] = true end
  local absent = recorded[library].absent or {}
  for name in (absent[addon.Client.Flavor()] or ""):gmatch("%S+") do expected[name] = nil end
  expect(library .. ": neue Namen", difference(names, expected), "")
  expect(library .. ": fehlende Namen", difference(expected, names), "")
  expect(library .. ": API-Nummer zum festgehaltenen Stand", api, recorded[library].api)
end

local probe = {}
LevelTimerCore.Embed("LibraryProbe", probe, { displayName = "Library Probe", addonId = "LibraryProbe" })
local coreNames = exportsOf(probe, {})
local beforeEngine = {}
for module in pairs(probe) do beforeEngine[module] = true end
CooldownTimeCore.Embed("LibraryProbe", probe, { savedVariables = "LibraryProbeDB", slash = { "/libraryprobe" },
  slashId = "LIBRARYPROBE", tab = "OPTIONS_TAB_COOLDOWNTIME" })
check("LevelTimer_Core", LevelTimerCore.API, coreNames)
check("CooldownTime_Core", CooldownTimeCore.API, exportsOf(probe, beforeEngine))
