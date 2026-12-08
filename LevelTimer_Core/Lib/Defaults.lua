-- Standardwerte, die Module beim Laden anmelden (vor dem Login). Core/Database.lua liest sie beim Laden der
-- gespeicherten Daten; hier steht nur die Sammlung, ohne Fachwissen.
LevelTimerCore.Define("Defaults", function(_, ns)
  ns.defaults = { settings = {}, ranges = {}, counters = {} }

  -- Module melden eigene Standardwerte beim Laden an (vor dem Login, also vor Database.Load):
  -- defaults = { settings = { Schlüssel = Standard }, ranges = { Schlüssel = { min, max } }, counters = { ... } }.
  -- Ein Schlüssel darf nur einmal vorkommen (hier oder in einem Modul); doppelt ist ein Fehler beim Laden.
  function ns.RegisterDefaults(defaults)
    for key, value in pairs(defaults.settings or {}) do
      assert(ns.defaults.settings[key] == nil, "setting default registered twice: " .. key)
      ns.defaults.settings[key] = value
    end
    for key, range in pairs(defaults.ranges or {}) do
      assert(ns.defaults.ranges[key] == nil, "setting range registered twice: " .. key)
      ns.defaults.ranges[key] = range
    end
    for key, value in pairs(defaults.counters or {}) do
      assert(ns.defaults.counters[key] == nil, "counter default registered twice: " .. key)
      ns.defaults.counters[key] = value
    end
  end

  -- Tiefe Kopie (Tabellen der Einstellungen), andere Werte unverändert
  function ns.CopyValue(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, inner in pairs(value) do copy[key] = ns.CopyValue(inner) end
    return copy
  end

  -- Standardwert einer Einstellung als eigene Kopie (Zurücksetzen je Unterseite der Einstellungen)
  function ns.SettingDefault(key)
    return ns.CopyValue(ns.defaults.settings[key])
  end
end)
