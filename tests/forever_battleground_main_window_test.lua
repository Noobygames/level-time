-- Hauptfenster im Schlachtfeld (LT-593, WoW Forever): der dritte Reiter heißt Schlachtfeld und zeigt Schaden, Heilung,
-- Ehre usw. der laufenden Partie. Die Werte der Rangliste sind geheim (wow.SECRET wirft bei jedem Vergleich, jeder
-- Rechnung, Verkettung und Formatierung): sie gehen nur durch AbbreviateNumbers in SetText.
local L = addon.L
local Stats = addon.Stats
local Layouts = addon.WindowLayouts
local Window = addon.TimerWindow
local state = wow.state

wow.login({ level = 20 })
state.faction = "Alliance"
local ALLIANCE = 1
local function ownScore(values)
  local info = { name = state.name, faction = ALLIANCE, classToken = state.class }
  for key, value in pairs(values) do info[key] = value end
  return info
end
local SECRET_SCORE = { killingBlows = wow.SECRET, deaths = wow.SECRET, honorableKills = wow.SECRET,
  honorGained = wow.SECRET, damageDone = wow.SECRET, healingDone = wow.SECRET }
local function enter(map)
  state.instance = map and { name = map, type = "pvp" } or nil
  wow.fire("PLAYER_ENTERING_WORLD")
end
local function dungeon(name)
  state.instance = name and { name = name, type = "party" } or nil
  wow.fire("PLAYER_ENTERING_WORLD")
end
local function scope() return addon.db.windowScope end
local function valueText(index) return Window.Elements().rows[index].value:GetText() end

expect("Standard: automatisch an", addon.db.autoBattlegroundTab, true)

-- Betreten: wechselt zum dritten Reiter; Ehre zählt ab dem Betreten
addon.Set("windowScope", Stats.SESSION)
Stats.Increment(Stats.HONOR_GAINED, 50)
state.scores = { ownScore(SECRET_SCORE) }
state.matchState, state.matchDuration = 3, 30
enter("Arathibecken")
expect("beim Betreten: Reiter Instanz (Schlachtfeld)", scope(), Stats.INSTANCE)
wow.update(1)
local model = Window.Model()
expect("Reiter heißt Schlachtfeld", model.tabs[3].text, L.TAB_BATTLEGROUND)
expect("zehn Zeilen", #model.rows, 10)
expect("erste Zeile Schaden", model.rows[1].label, L.BG_COL_DAMAGE)
expectTrue("Schaden geheim markiert", model.rows[1].secret)
expectTrue("Schaden unverändert durchgereicht", rawequal(valueText(1), wow.SECRET))
expectTrue("Ehre nicht geheim", not model.rows[3].secret)
expect("Ehre vor dem Zuwachs", valueText(3), "0")
expect("Ehre/h erst ab einer Minute", valueText(4), "-")
expect("Marken ohne Angabe", model.rows[8].label, L.HISTORY_BG_MARKS)
expect("Zeit der Partie", model.time.text, addon.Format.Clock(30))

Stats.Increment(Stats.HONOR_GAINED, 100)
state.matchDuration = 3600
wow.advance(1)
wow.update(1)
expect("Ehre seit Betreten", valueText(3), "100")
expect("Ehre/h", valueText(4), "100")
expect("keine Lua-Fehler", #wow.errors, 0)

-- Jedes Layout baut und zeichnet ohne Fehler; Leiste und XP-Balken lassen geheime Zeilen weg
for _, id in ipairs(Layouts.ORDER) do
  addon.Set("windowLayout", id)
  wow.advance(1)
  wow.update(1)
  wow.fire("UPDATE_BATTLEFIELD_SCORE")
  wow.update(1)
  local rows = Window.Model().rows
  local secret = 0
  for _, row in ipairs(rows) do if row.secret then secret = secret + 1 end end
  if id == "bar" or id == "xpbar" then
    expect(id .. ": keine geheimen Zeilen", secret, 0)
  elseif id == "compact" then
    expect("kompakt: erste drei Zeilen", #rows, 3)
  else
    expect(id .. ": alle zehn Zeilen", #rows, 10)
  end
  expect(id .. ": keine Lua-Fehler", #wow.errors, 0)
end
addon.Set("windowLayout", "table")
wow.update(1)

-- Tooltip einer geheimen Zeile vergleicht nichts
expect("Tooltip geheim ohne Fehler", addon.WindowElements.RowTip(Window.Model().rows[1]), nil)

-- Nach der Partie: Zahlen sind normal lesbar
state.scores = { ownScore({ killingBlows = 4, deaths = 2, honorableKills = 7, honorGained = 300, damageDone = 5000,
  healingDone = 1200 }) }
wow.advance(1)
wow.update(1)
expect("lesbarer Schaden", valueText(1), "5000")
expect("lesbare Tode", valueText(6), "2")
state.scores = { ownScore(SECRET_SCORE) }
wow.advance(1)
wow.update(1)
expectTrue("wieder geheim", rawequal(valueText(1), wow.SECRET))
expect("Fehler gesamt", #wow.errors, 0)

-- Verlassen: zurück zum vorigen Reiter, Reiter heißt wieder Instanz
enter(nil)
expect("beim Verlassen: zurück", scope(), Stats.SESSION)
wow.update(1)
expect("Reiter heißt wieder Instanz", Window.Model().tabs[3].text, L.TAB_INSTANCE)

-- Manueller Wechsel während der Partie bleibt
enter("Arathibecken")
addon.Set("windowScope", Stats.LEVEL)
enter(nil)
expect("manueller Wechsel bleibt", scope(), Stats.LEVEL)

-- Dungeon, Schlachtfeld, Dungeon: der Merker gehört immer zum laufenden Besuch
addon.Set("autoInstanceTab", true)
addon.Set("windowScope", Stats.SESSION)
dungeon("Burg Schattenfang")
expect("Dungeon: Instanz", scope(), Stats.INSTANCE)
dungeon(nil)
expect("Dungeon verlassen: Session", scope(), Stats.SESSION)
enter("Warsongschlucht")
expect("Schlachtfeld: Instanz", scope(), Stats.INSTANCE)
enter(nil)
expect("Schlachtfeld verlassen: Session", scope(), Stats.SESSION)
dungeon("Burg Schattenfang")
expect("wieder Dungeon: Instanz", scope(), Stats.INSTANCE)
dungeon(nil)
expect("wieder zurück", scope(), Stats.SESSION)
addon.Set("autoInstanceTab", false)

-- /reload mitten in der Partie: Merker weg, beim Verlassen auf Level
addon.Set("windowScope", Stats.INSTANCE)
state.instance = { name = "Arathibecken", type = "pvp" }
wow.fire("PLAYER_ENTERING_WORLD")
expect("Reload: bleibt auf Instanz", scope(), Stats.INSTANCE)
enter(nil)
expect("Reload: beim Verlassen auf Level", scope(), Stats.LEVEL)

-- Einstellung aus: kein Wechsel, aber der dritte Reiter heißt trotzdem Schlachtfeld
addon.Set("autoBattlegroundTab", false)
addon.Set("windowScope", Stats.SESSION)
enter("Arathibecken")
expect("aus: Reiter bleibt", scope(), Stats.SESSION)
wow.update(1)
expect("aus: Reiter heißt Schlachtfeld", Window.Model().tabs[3].text, L.TAB_BATTLEGROUND)
enter(nil)
expect("aus: nach dem Verlassen unverändert", scope(), Stats.SESSION)
expect("keine Lua-Fehler am Ende", #wow.errors, 0)
