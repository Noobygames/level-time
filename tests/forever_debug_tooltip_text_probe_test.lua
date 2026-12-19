-- LT-808: Probe "LT808.tooltip.text" schreibt bei Gegner-Tooltips in Instanzen, ob Name, GUID und Tooltip-Text lesbar
-- sind; je Kombination einmal, außerhalb von Instanzen nichts.
local function probeLines()
  local found = {}
  for _, line in ipairs(addon.DebugLog.Lines()) do
    if line:find("LT808.tooltip.text", 1, true) then found[#found + 1] = line end
  end
  return found
end
local function hover()
  wow.fire("UPDATE_MOUSEOVER_UNIT")
  wow.runTimers()
end

wow.login({ level = 60 })
GameTooltip:Show()
wow.state.units.mouseover = { name = "Wolf", level = 60, hostile = true }
hover()
expect("offene Welt: keine Zeile", #probeLines(), 0)

wow.state.instance = { name = "Schwarzfels", type = "party" }
wow.state.units.mouseover = { name = wow.SECRET, guid = wow.SECRET, level = 60, hostile = true }
hover()
expect("Instanz: eine Zeile", #probeLines(), 1)
expectTrue("Name geheim vermerkt", probeLines()[1]:find('"nameSecret":true', 1, true) ~= nil)
hover()
expect("gleiche Lage: keine zweite Zeile", #probeLines(), 1)
