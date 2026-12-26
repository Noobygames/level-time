-- Weltkarte, Tooltip eines Anlegers: der Countdown zählt mit, solange der Tooltip offen ist, und die Aufgabe ruht danach
-- auch dann ohne Fehler, wenn bei offenem Tooltip eine Einstellung gewechselt wurde.
local DOCK = "302:2"
C_Map = { GetBestMapForUnit = function() return 1420 end, GetMapInfo = function() return { name = "Tirisfal Glades" } end,
  GetPlayerMapPosition = function() end }
WorldMapFrame = CreateFrame("Frame", "WorldMapFrame")
local canvas = CreateFrame("Frame", nil, WorldMapFrame)
canvas:SetSize(1000, 600)
WorldMapFrame.GetCanvas = function() return canvas end
WorldMapFrame.GetMapID = function() return 1420 end
WorldMapFrame.OnMapChanged = function() end

wow.login({ level = 20 })
addon.Transports.Data().docks[DOCK] = { mapID = 1420, x = 0.6, y = 0.58, name = "Tirisfal Glades" }
addon.Set("transportTimers", true)
addon.Set("transportWorldMap", true)
WorldMapFrame:OnMapChanged()

local function dockPin()
  return wow.findFrame(function(frame)
    local point = rawget(frame, "point")
    return point and point.dockKeys and point.dockKeys[1] == DOCK
  end)
end
local pin = dockPin()
expectTrue("Symbol auf der Karte", pin ~= nil)

local drawn = 0
local showTooltip = addon.TransportDisplay.ShowTooltip
addon.TransportDisplay.ShowTooltip = function(...)
  drawn = drawn + 1
  return showTooltip(...)
end
local function seconds(count)
  for _ = 1, count do wow.advance(1) wow.update(1) end
end
local function closeTooltip() GameTooltip:SetOwner(UIParent) end

pin:GetScript("OnEnter")(pin)
expect("Tooltip offen", drawn, 1)
seconds(3)
expect("Countdown zählt jede Sekunde mit", drawn, 4)
closeTooltip()
seconds(3)
expect("geschlossen: nichts mehr gezeichnet", drawn, 4)

-- Einstellung bei offenem Tooltip gewechselt, danach geschlossen: früher ein Lua-Fehler je Sekunde
pin:GetScript("OnEnter")(pin)
addon.ApplySettings()
seconds(1)
closeTooltip()
seconds(3)
expect("keine Lua-Fehler", #wow.errors, 0)
