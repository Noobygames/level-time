-- LT-572: Ehre über die Währung (Retail/Forever)
local Stats = addon.Stats
wow.login()
expect("Pfad Währung", addon.HonorCounter.Source(), "currency")
wow.fire("CURRENCY_DISPLAY_UPDATE", 1792, 150, 50)
expect("Ehre gezählt", Stats.Get(Stats.SESSION, Stats.HONOR_GAINED), 50)
wow.fire("CURRENCY_DISPLAY_UPDATE", 1234, 150, 30)
expect("andere Währung ignoriert", Stats.Get(Stats.SESSION, Stats.HONOR_GAINED), 50)
wow.fire("CURRENCY_DISPLAY_UPDATE", 1792, 120, -30)
expect("Ausgabe ignoriert", Stats.Get(Stats.SESSION, Stats.HONOR_GAINED), 50)
wow.fire("CURRENCY_DISPLAY_UPDATE", 1901, 200, 80)
expect("Classic-Ehre-ID", Stats.Get(Stats.LEVEL, Stats.HONOR_GAINED), 130)

-- PvP-Werte (Ehre, PvP-Kills) fallen im Hauptfenster in PvE-Instanzen weg, im Schlachtfeld bleiben sie
local WindowModel = addon.WindowModel
addon.db.showHonor, addon.db.showPvpKills = true, true
local function hasRow(key)
  local model = WindowModel.New():Build(addon.db, WindowModel.VISIBLE)
  for _, row in ipairs(model.rows) do
    if row.key == key then return true end
  end
  return false
end
expectTrue("Ehre in der offenen Welt", hasRow("ROW_HONOR"))
wow.state.instance = { name = "Die Todesminen", type = "party", difficulty = 1, mapID = 36, maxPlayers = 5 }
expectTrue("keine Ehre im Dungeon", not hasRow("ROW_HONOR"))
expectTrue("keine PvP-Kills im Dungeon", not hasRow("ROW_PVP_KILLS"))
wow.state.instance = { name = "Warsongschlucht", type = "pvp", difficulty = 0, mapID = 489, maxPlayers = 10 }
expectTrue("Ehre im Schlachtfeld", hasRow("ROW_HONOR"))
wow.state.instance = nil
