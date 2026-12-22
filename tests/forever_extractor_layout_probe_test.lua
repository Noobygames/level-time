-- Layout-Sonde: abgeschnittene Texte und Fragezeichen-Symbole in sichtbaren eigenen Fenstern landen einmal im Debug-Log;
-- im Kampf und in fremden Fenstern nichts; Speicher je Addon beim Login.
local extractor = wow.loadExtractor()
UpdateAddOnMemoryUsage = function() end
GetAddOnMemoryUsage = function(name) return name == "LevelTimer" and 2048.4 or 0 end
wow.login()
wow.runTimers()
local function lines(event)
  local found = {}
  for _, line in ipairs(addon.DebugLog.Lines()) do
    if line:find('"event":"' .. event .. '"', 1, true) then found[#found + 1] = line end
  end
  return found
end
expectTrue("Speicher beim Login", #lines("perf.memory") == 1 and lines("perf.memory")[1]:find('"LevelTimer":2048', 1, true))

local function window(name)
  local frame = CreateFrame("Frame", name, UIParent)
  local text = frame:CreateFontString()
  text._type = "FontString"
  text:SetText("Sehr langer Text, der nicht passt")
  text.IsTruncated = function() return true end
  local icon = frame:CreateTexture()
  icon._type = "Texture"
  icon:SetTexture(134400)
  frame.GetRegions = function() return text, icon end
  table.insert(UISpecialFrames, name)
  return frame
end
local own = window("LevelTimerProbeWindow")
window("OtherAddonWindow")

wow.state.combatLockdown = true
extractor.LayoutProbe.Scan()
expect("im Kampf nichts", #lines("layout.truncated"), 0)
wow.state.combatLockdown = false
extractor.LayoutProbe.Scan()
expect("ein abgeschnittener Text (nur eigenes Fenster)", #lines("layout.truncated"), 1)
expectTrue("Fenstername und Text", lines("layout.truncated")[1]:find("LevelTimerProbeWindow", 1, true)
  and lines("layout.truncated")[1]:find("Sehr langer Text", 1, true))
expect("Fragezeichen-Symbol", #lines("layout.questionMark"), 1)
extractor.LayoutProbe.Scan()
expect("nur einmal je Sitzung", #lines("layout.truncated"), 1)
-- laufende Uhr: nur die Ziffern ändern sich, das bleibt ein Befund
local clock = own.GetRegions()
for _, text in ipairs({ "Restzeit 1:05 passt nicht", "Restzeit 1:04 passt nicht" }) do
  clock:SetText(text)
  extractor.LayoutProbe.Scan()
end
expect("laufende Uhr zählt einmal", #lines("layout.truncated"), 2)
own:Hide()
expect("keine Lua-Fehler", #wow.errors, 0)
