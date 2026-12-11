-- Hauptfenster im Schlachtfeld (LT-593, Classic Era): Werte aus GetBattlefieldScore sind normale Zahlen.
local L = addon.L
local Stats = addon.Stats
local Window = addon.TimerWindow
local state = wow.state

wow.login({ level = 20 })
state.faction = "Horde"
state.scores = { { name = state.name, faction = 0, classToken = state.class, killingBlows = 3, honorableKills = 9,
  deaths = 2, honorGained = 120, damageDone = 4500, healingDone = 800 } }
addon.Set("windowScope", Stats.LEVEL)
state.instance = { name = "Warsongschlucht", type = "pvp" }
wow.fire("PLAYER_ENTERING_WORLD")
expect("Era: Reiter Instanz", addon.db.windowScope, Stats.INSTANCE)
wow.update(1)
local model = Window.Model()
expect("Era: Reiter heißt Schlachtfeld", model.tabs[3].text, L.TAB_BATTLEGROUND)
expect("Era: zehn Zeilen", #model.rows, 10)
local rows = Window.Elements().rows
expect("Era: Schaden", rows[1].value:GetText(), "4500")
expect("Era: Heilung", rows[2].value:GetText(), "800")
expect("Era: Todesstöße", rows[5].value:GetText(), "3")
expect("Era: Tode", rows[6].value:GetText(), "2")
expect("Era: Ehrenhafte Siege", rows[7].value:GetText(), "9")
state.instance = nil
wow.fire("PLAYER_ENTERING_WORLD")
expect("Era: zurück auf Level", addon.db.windowScope, Stats.LEVEL)
expect("Era: keine Lua-Fehler", #wow.errors, 0)
