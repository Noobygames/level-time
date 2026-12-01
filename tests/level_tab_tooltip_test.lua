-- Tooltip des Level-Reiters im Hauptfenster: Zeit und Gold der letzten Level, laufendes Level zuerst (CurseForge-Wunsch)
local L = addon.L
local Stats = addon.Stats
local Format = addon.Format

wow.login({ level = 10, xp = 0, xpMax = 1000 })
Stats.Increment(Stats.MONEY_EARNED, 35 * 10000)
wow.levelUp(11)
Stats.Increment(Stats.MONEY_EARNED, 2 * 10000)

local text = addon.TimerWindow.RecentLevelsText()
local function line(level, gold)
  local prefix = string.format(L.TAB_LEVEL_RECENT_LINE, level, "", ""):match("^(.-):")
  for row in text:gmatch("[^\n]+") do
    if row:find(prefix .. ":", 1, true) == 1 then return row:find(gold, 1, true) ~= nil end
  end
  return false
end
expectTrue("Erklärung bleibt", text:find(L.TAB_LEVEL_TIP, 1, true) ~= nil)
expectTrue("laufendes Level mit seinem Gold", line(11, Format.Gold(2 * 10000)))
expectTrue("abgeschlossenes Level mit seinem Gold", line(10, Format.Gold(35 * 10000)))
expectTrue("laufendes Level zuerst", text:find("11", 1, true) < text:find(" 10", 1, true))
expectTrue("Hinweis auf den Verlauf", text:find(L.TAB_LEVEL_RECENT_MORE, 1, true) ~= nil)
expect("keine Lua-Fehler", #wow.errors, 0)
