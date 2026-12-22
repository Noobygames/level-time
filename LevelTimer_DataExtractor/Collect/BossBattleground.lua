-- Bosskampf-Mitschnitt (LT-708), Schlachtfeld (nur im Rahmenversuch bg; Boss-Rufe und Emotes kommen aus BossChat.lua,
-- Zauber/Auren aus den Boss*-Sammlern): nur bei Änderung geschrieben, damit ein Schlachtfeld nicht in Zeilen versinkt.
--   - "bg_msg": Systemmeldungen CHAT_MSG_BG_SYSTEM_* im Wortlaut (Flaggen, Ziele, Eroberungen);
--   - "bg_widgets": Punkte-Widgets oben mittig (C_UIWidgetManager: id, Typ, Text bzw. Balkenwerte), höchstens alle 5 s und nur
--     geändert; ausgelöst von UPDATE_UI_WIDGET und UPDATE_BATTLEFIELD_SCORE;
--   - "bg_poi": Ziele der Karte (AREA_POIS_UPDATED: id, Name, textureIndex, Restzeit) je Ziel bei Änderung;
--   - "bg_vignette": Liste der Vignetten (VIGNETTES_UPDATED: id, Name) bei Änderung;
--   - "bg_state": PVP_MATCH_ACTIVE/PVP_MATCH_COMPLETE (Sieger, Dauer), Punktetafel-Zeilenzahl.
-- Geheimes zählt als secrets.bg.
local _, X = ...
local BossLog = X.BossLog
if not BossLog then return end

local WIDGET_SECONDS = 5
local lastWidgets, lastWidgetTime = nil, nil
local lastPoi, lastVignettes = {}, nil
local attempt

local function inBattleground()
  local ambient = BossLog.Ambient()
  if ambient ~= attempt then
    attempt = ambient
    lastWidgets, lastWidgetTime, lastPoi, lastVignettes = nil, nil, {}, nil
  end
  return ambient ~= nil and ambient.kind == "bg"
end

for _, event in ipairs({ "CHAT_MSG_BG_SYSTEM_ALLIANCE", "CHAT_MSG_BG_SYSTEM_HORDE", "CHAT_MSG_BG_SYSTEM_NEUTRAL" }) do
  X.On(event, function(text)
    if inBattleground() then BossLog.Add("bg_msg", { event = event, text = BossLog.Read("bg", text) }) end
  end)
end

local function widgetInfo(widget)
  local manager = C_UIWidgetManager
  local info
  if widget.widgetType == 3 and manager.GetDoubleStatusBarWidgetVisualizationInfo then
    info = manager.GetDoubleStatusBarWidgetVisualizationInfo(widget.widgetID)
    return info and { id = widget.widgetID, left = BossLog.Read("bg", info.leftBarValue),
      right = BossLog.Read("bg", info.rightBarValue) }
  end
  if manager.GetIconAndTextWidgetVisualizationInfo then
    info = manager.GetIconAndTextWidgetVisualizationInfo(widget.widgetID)
    return info and { id = widget.widgetID, text = BossLog.Read("bg", info.text) }
  end
end

local function snapshotWidgets()
  local manager = C_UIWidgetManager
  if not (manager and manager.GetTopCenterWidgetSetID and manager.GetAllWidgetsBySetID) then return end
  local now = GetTime()
  if lastWidgetTime and now - lastWidgetTime < WIDGET_SECONDS then return end
  lastWidgetTime = now
  local list = {}
  for _, widget in ipairs(manager.GetAllWidgetsBySetID(manager.GetTopCenterWidgetSetID()) or {}) do
    list[#list + 1] = widgetInfo(widget)
  end
  local encoded = X.DebugLog.Encode(list)
  if encoded == lastWidgets then return end
  lastWidgets = encoded
  BossLog.Add("bg_widgets", { widgets = list })
end

X.On("UPDATE_UI_WIDGET", function()
  if inBattleground() then snapshotWidgets() end
end)

X.On("UPDATE_BATTLEFIELD_SCORE", function()
  if not inBattleground() then return end
  snapshotWidgets()
end)

X.On("AREA_POIS_UPDATED", function()
  if not inBattleground() or not (C_AreaPoiInfo and C_AreaPoiInfo.GetAreaPOIForMap) then return end
  local map = X.Call("C_Map.GetBestMapForUnit", "player")
  if not map then return end
  local ok, ids = pcall(C_AreaPoiInfo.GetAreaPOIForMap, map)
  if not ok or type(ids) ~= "table" then return end
  for _, id in ipairs(ids) do
    local okInfo, info = pcall(C_AreaPoiInfo.GetAreaPOIInfo, map, id)
    if okInfo and type(info) == "table" then
      local seconds = C_AreaPoiInfo.GetAreaPOISecondsLeft and X.Call("C_AreaPoiInfo.GetAreaPOISecondsLeft", id) or nil
      local key = tostring(BossLog.Read("bg", info.textureIndex)) .. "/" .. tostring(seconds ~= nil)  -- nicht je Restsekunde
      if lastPoi[id] ~= key then
        lastPoi[id] = key
        BossLog.Add("bg_poi", { id = id, name = BossLog.Read("bg", info.name), textureIndex = X.Readable(info.textureIndex),
          seconds = seconds })
      end
    end
  end
end)

X.On("VIGNETTES_UPDATED", function()
  if not inBattleground() or not (C_VignetteInfo and C_VignetteInfo.GetVignettes) then return end
  local ok, guids = pcall(C_VignetteInfo.GetVignettes)
  if not ok or type(guids) ~= "table" then return end
  local list = {}
  for _, guid in ipairs(guids) do
    local okInfo, info = pcall(C_VignetteInfo.GetVignetteInfo, guid)
    if okInfo and type(info) == "table" then
      list[#list + 1] = { id = X.Readable(info.vignetteID), name = BossLog.Read("bg", info.name) }
    end
  end
  local encoded = X.DebugLog.Encode(list)
  if encoded == lastVignettes then return end
  lastVignettes = encoded
  BossLog.Add("bg_vignette", { vignettes = list })
end)

for _, event in ipairs({ "PVP_MATCH_ACTIVE", "PVP_MATCH_COMPLETE", "PVP_MATCH_INACTIVE" }) do
  X.On(event, function(winner, duration)
    if inBattleground() then
      BossLog.Add("bg_state", { event = event, winner = X.Readable(winner), duration = X.Readable(duration),
        scores = GetNumBattlefieldScores and GetNumBattlefieldScores() or nil })
    end
  end)
end
