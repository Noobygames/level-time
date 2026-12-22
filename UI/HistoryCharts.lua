-- Graphen der Historie: Reiter "Graphen" mit einer Ansicht je Diagramm; das Fenster wählt sie über ein Dropdown
-- "Diagramm" (HistoryWindow SELECTOR_GROUPS). Daten aus Analysis.lua, Darstellung aus Charts.lua. Was die Achsen zeigen und
-- was hervorgehoben ist (<Reiter-Key>_HINT), steht im "?" neben dem Dropdown, nicht dauerhaft unter dem Diagramm.
-- Kein Diagramm, das nur eine Tabelle doppelt (z.B. XP/h je Zone = Tabelle Zonen).
local _, ns = ...
local L = ns.L
local Format = ns.Format
local Analysis = ns.Analysis
local Charts = ns.Charts

local GROUP = "HISTORY_TAB_CHARTS"

-- Level mit einer Nachkommastelle ("23.4"), ganze Level ohne
local function formatLevel(level)
  if level == math.floor(level) then return tostring(level) end
  return string.format("%.1f", level)
end

-- Kennzahlen eines Diagramms aus den angezeigten Werten (keine eigene Auswertung): Säulen = hervorgehobener (sonst letzter)
-- Wert, Durchschnitt, Höchstwert, Anzahl; Rangliste = Spitzenreiter und Anzahl. Heatmap und Linie: keine.
local function chartKpis(kind, items, axis)
  if not items or #items == 0 then return {} end
  if kind == "rank" then
    return { { value = items[1].text, label = items[1].label }, { value = tostring(items.total), label = L.HISTORY_KPI_COUNT } }
  end
  if kind ~= "column" then return {} end
  local current, sum, known, max = items[#items], 0, 0, 0
  for _, item in ipairs(items) do
    if item.highlight then current = item end
    if not item.unknown then sum, known = sum + item.value, known + 1 end
    max = math.max(max, item.value)
  end
  return {
    { value = current.text, label = L.HISTORY_KPI_CURRENT },
    { value = known > 0 and axis(sum / known) or Format.NO_VALUE, label = L.HISTORY_KPI_AVERAGE },
    { value = known > 0 and axis(max) or Format.NO_VALUE, label = L.HISTORY_KPI_MAX },
    { value = tostring(#items), label = L.HISTORY_KPI_COUNT },
  }
end

-- kind: Säulen (Verlauf), Rangliste oder Heatmap (data liefert dann ein Raster mit total); axis beschriftet bei
-- Säulen den Maximalwert. revision (optional, z.B. Journal.RevisionOf(log)): die Daten hängen nur vom Journal ab; dann wird
-- nur bei geändertem Stand, Charakter oder Sprache neu ausgewertet statt jede Sekunde (Ranglisten über das ganze
-- Kill-Journal), Roadmap 213.
local function createChartView(tab, kind, data, axis, revision)
  local function create(parent, width, height)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints(parent)

    local chart
    if kind == "column" then
      chart = Charts.CreateColumnChart(frame, width, height)
    elseif kind == "heatmap" then
      chart = Charts.CreateHeatmap(frame, width, height)
    elseif kind == "line" then
      chart = Charts.CreateLineChart(frame, width, height)
    else
      chart = Charts.CreateRankChart(frame, width, height)
    end
    chart:SetPoint("TOPLEFT")

    local emptyText = frame:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    emptyText:SetPoint("CENTER")

    local lastKey, lastItems
    function frame:Kpis()
      return chartKpis(kind, lastItems, axis)
    end

    function frame:Render(characterKey)
      if chart.SetTitle then chart:SetTitle(L[tab]) end
      if revision then
        local key = table.concat({ characterKey or "", ns.db and ns.db.language or "", revision() }, ":")
        if key == lastKey then return end
        lastKey = key
      end
      local items = data(characterKey)
      lastItems = items
      local hasData
      if kind == "heatmap" then hasData = items.total > 0 else hasData = #items > 0 end  -- line: Liste der Reihen
      emptyText:SetText(L.CHART_EMPTY)
      emptyText:SetShown(not hasData)
      chart:SetShown(hasData)
      if hasData and kind == "line" then
        chart:SetSeries(items, axis, formatLevel)
      elseif hasData then
        chart:SetItems(items, axis)
      end
    end

    return frame
  end

  return { tab = tab, group = GROUP, Create = create }
end

local AddView = ns.HistoryWindow.AddView
AddView(createChartView("CHART_LEVEL_TIME", "column", Analysis.TimePerLevel, Format.Duration))
AddView(createChartView("CHART_LEVEL_XP_RATE", "column", Analysis.XpRatePerLevel, Format.Number))
AddView(createChartView("CHART_KILLS_PER_DAY", "column", Analysis.KillsPerDay, Format.Integer))
AddView(createChartView("CHART_TOP_KILLS", "rank", Analysis.TopKills, nil, ns.Journal.RevisionOf("killLog")))
AddView(createChartView("CHART_DEATH_CAUSES", "rank", Analysis.DeathCauses, nil, ns.Journal.RevisionOf("deathLog")))
AddView(createChartView("CHART_PLAYTIME_PER_DAY", "column", Analysis.PlayTimePerDay, Format.Duration))
AddView(createChartView("CHART_PLAYTIME_PER_WEEK", "column", Analysis.PlayTimePerWeek, Format.Duration))
AddView(createChartView("CHART_SESSION_XP", "column", Analysis.SessionXpTimeline, Format.Number))
AddView(createChartView("CHART_PLAY_HOURS", "heatmap", Analysis.PlayHours))
AddView(createChartView("CHART_PROGRESS", "line", ns.ProgressCurve.Series, Format.Duration))
