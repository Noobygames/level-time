-- Kacheln als erstes Layout (LT-820): nur die Zeile "Level-Up in" entsteht; sie muss sich wieder ausblenden lassen,
-- und die Reiter stehen schon beim Aufbau nach ihren neuen Breiten.
LevelTimerDB = { windowLayout = "tiles" }
wow.state.xp, wow.state.xpMax = 250, 1000
wow.login({ level = 9, playedSeconds = 3600 })
wow.update(1)

local el = addon.TimerWindow.Elements()

local function expectTabsInRow(what)
  for index = 2, #el.tabs do
    local previous, tab = el.tabs[index - 1], el.tabs[index]
    expect(what .. ": Reiter " .. index, select(4, tab:GetPoint(1)),
      select(4, previous:GetPoint(1)) + previous:GetWidth())
  end
end

local function shownRows()
  local count = 0
  for _, row in pairs(el.rows) do
    if row.label:IsShown() or row.value:IsShown() or row.hover:IsShown() then count = count + 1 end
  end
  return count
end

expectTabsInRow("Login")
expect("nur Level-Up in als Zeile", shownRows(), 1)

addon.Set("showLevelEta", false)
wow.update(1)
expect("Stat aus: keine Zeile übrig", shownRows(), 0)
addon.Set("showLevelEta", true)

wow.levelUp(10)
wow.update(1)
expectTabsInRow("Level 10")
addon.Set("language", "frFR")
wow.update(1)
expectTabsInRow("Sprachwechsel")

addon.Set("windowLayout", "xpbar")
wow.update(1)
expect("Layout XP-Balken aktiv", addon.TimerWindow.ActiveLayout(), "xpbar")
expect("XP-Balken: keine Zeile übrig", shownRows(), 0)
expect("keine Lua-Fehler", #wow.errors, 0)
