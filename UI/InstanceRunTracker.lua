-- Live-Tracker für Dungeon- und Raid-Runs (Roadmap 493, Einstellung showRunTracker, Standard an), nur solange die Uhr des
-- Instanz-Laufs läuft. Dichtes Overlay nach DESIGN.md (LT-797, DungeonRunV2): 280 breit, Padding 8, Gap 4, Deckkraft 0,8.
-- Von oben: Kopf (Instanz mit Auslassung, Bosse n/m, X = diesen Lauf ausblenden), eine Zeile Laufzeit und Abstand zur
-- Bestzeit beim letzten Boss (RunDelta: blau ▲ schneller, orange ▼ langsamer), Split-Balken (ein Segment je Pflichtboss, Breite
-- = Dauer im besten Lauf: grau besiegt, gold läuft und füllt sich bis zum Split der Bestzeit, orange darüber, Lücke =
-- übersprungen; Rare nie im Balken), Rend-Event (Assist/RendEvent.lua), letzter Kill mit Split und Abstand, besiegte Rare,
-- Block "nächster Boss" mit dem einen Porträt (Lib/CreatureModel.lua, nur mit NPC-ID), Ziel-Split und Restzeit, im Kampf
-- (ENCOUNTER_START/END, auch in Forever lesbar) "!" mit Versuchszeit und Wipes (je Lauf), nach dem Endboss "Abgeschlossen".
-- Fuß: Beute-Symbole des nächsten Bosses (Assist/BossLoot.lua, mit Item-Tooltip) und drei Symbolknöpfe (Guide, Lauf-Fenster,
-- Recap). Skip-Runs (LT-767): nächster Boss = erster lebender Boss nach dem zuletzt besiegten der Liste; Endboss tot =
-- Lauf abgeschlossen. Vergleich = schnellster abgeschlossener Lauf derselben Instanz und Route; Zeiten ab dem ersten Kampf
-- (InstanceRuns.lua). Klickbar: beim Überfahren goldener Rahmen, der Bedienhinweis erscheint im Kampf nicht.
-- Position und Größe über Lib/Frames.lua (Id "dungeonRun", im Edit-Modus mit Beispiel-Lauf). Aktualisiert einmal je
-- Sekunde, solange die Einstellung an ist. Linksklick (ohne Ziehen) öffnet den Dungeon-Recap mit dem Zwischenstand (LT-405).
local _, ns = ...
local L = ns.L
local Theme = ns.Theme
local Format = ns.Format
local Widgets = ns.Widgets
local InstanceBosses = ns.InstanceBosses
local InstanceRuns = ns.InstanceRuns
local CreatureModel = ns.CreatureModel
local RunDelta = ns.RunDelta

ns.RegisterDefaults({
  settings = {
    showRunTracker = true,
  },
})

local InstanceRunTracker = {}
ns.InstanceRunTracker = InstanceRunTracker

local DEFAULT_POS = { "TOPRIGHT", "TOPRIGHT", -220, -220 }
local CHECK_MARK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12|t"
local NEXT_MARK = "›"
local MARK_WIDTH = 16  -- eigene Spalte für Haken und nächsten Boss (unabhängig von der Schriftbreite)
local BORDER_SIZE = 1
local LOOT_ICON_SIZE = 16
local BUTTON_SIZE, BUTTON_GAP = 16, Widgets.LINE_GAP  -- Symbolknöpfe in Zeilengröße (DESIGN.md Icons 16)
-- Beispiel für den Edit-Modus: Todesminen (Classic-Bossliste; ohne Liste nur Zeit und Werte)
local SAMPLE_MAP, SAMPLE_DIFFICULTY = 36, 1
local SAMPLE_SECONDS = 1458

-- Dichtes Overlay (DESIGN.md): Padding 8, Gap 4, Deckkraft 0,8, Breite 280
local PAD, GAP = Widgets.GROUP_GAP, Widgets.LINE_GAP
local WIDTH = 280
local PANEL_ALPHA = 0.8
local ROW_HEIGHT = 16
local BAR_HEIGHT = 12
local SEGMENT_GAP, SEGMENT_MIN = 1, 4
local PORTRAIT_SIZE = 32
local CLOSE_SIZE = 16
local COLUMN_GAP = Widgets.GROUP_GAP
local ROW_SPACING = GAP

-- Zustand eines Balkensegments
local SEG_DONE, SEG_RUNNING, SEG_SKIPPED, SEG_OPEN = "done", "running", "skipped", "open"

-- X: diesen Lauf nicht mehr zeigen (dismissedRun = Startzeit des Laufs); ganz abschalten: showRunTracker
local dismissedRun
local frame = CreateFrame("Frame", ns.GlobalName("DungeonRun"), UIParent, "BackdropTemplate")
frame:SetSize(WIDTH, 2 * PAD + ROW_HEIGHT)
frame:Hide()
Theme.RegisterPanel(frame, PANEL_ALPHA)
-- Test-Zugriff wie bei den übrigen Karten: card.frame, frame.title/.time/.note/.closeButton
local card = { frame = frame }

local function newText(fontRole, justify)
  local text = frame:CreateFontString(nil, "OVERLAY", Theme.Font(fontRole or "body"))
  text:SetJustifyH(justify or "LEFT")
  text:SetWordWrap(false)  -- eine Zeile, zu lang = Auslassung
  return text
end

local closeButton = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
closeButton:SetSize(CLOSE_SIZE, CLOSE_SIZE)
closeButton:SetScript("OnClick", function()
  local records = ns.History and ns.characterKey and ns.History.GetInstanceLog(ns.characterKey)
  dismissedRun = records and records[1] and records[1].time
  InstanceRunTracker.Refresh()
end)
Widgets.AttachTooltip(closeButton, function() return L.CARD_CLOSE end, function() return L.CARD_CLOSE_TIP end)
frame.closeButton = closeButton

local nameText, countText = newText("title"), newText("body", "RIGHT")
local timeText, deltaText = newText("huge"), newText("title", "RIGHT")
frame.title, frame.time, frame.note = nameText, timeText, deltaText

-- Goldener Rahmen beim Überfahren: zeigt, dass die Karte klickbar ist (Theme goldHover, 1 px)
local hoverBorder = {}
for _, edge in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
  { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
  local line = frame:CreateTexture(nil, "OVERLAY")
  line:SetColorTexture(unpack(Theme.COLORS.goldHover))
  line:SetPoint(edge[1])
  line:SetPoint(edge[2])
  if edge[3] then line:SetHeight(BORDER_SIZE) else line:SetWidth(BORDER_SIZE) end
  line:Hide()
  hoverBorder[#hoverBorder + 1] = line
end
local function setHoverBorder(shown)
  for _, line in ipairs(hoverBorder) do line:SetShown(shown) end
end
frame:HookScript("OnEnter", function() setHoverBorder(true) end)
frame:HookScript("OnLeave", function() setHoverBorder(false) end)
local previewing = false
local encounter = { run = nil, active = nil, startedAt = 0, wipes = {} }  -- Boss im Kampf und Wipes des Laufs (run = Startzeit)
local cachedBest = {}  -- Bestzeit zum offenen Lauf: { key, record }
local portrait  -- Porträt des nächsten Bosses, beim ersten Bedarf angelegt
local bossCount, rowCount, segmentCount = 0, 0, 0  -- zuletzt gezeigter Lauf (für Layout())
local lastLines, lastNote = "", ""  -- zuletzt gesetzte Texte (für Lines())

-- Erste n Bosse der Liste als bosses/splits-Text (Beispiel-Lauf)
local function sampleRecord(splits)
  local list = InstanceBosses.List(SAMPLE_MAP, SAMPLE_DIFFICULTY) or {}
  local ids = {}
  for index = 1, math.min(#splits, #list) do ids[index] = list[index] end
  return {
    name = L.DUNGEON_RUN_SAMPLE_NAME, mapID = SAMPLE_MAP, difficultyID = SAMPLE_DIFFICULTY, seconds = SAMPLE_SECONDS,
    bosses = #ids > 0 and table.concat(ids, ",") or nil,
    splits = #ids > 0 and table.concat(splits, ",", 1, #ids) or nil,
    xp = 9200, counters = { kills = 58, deaths = 1 },
  }
end

-- Offener Lauf (nur mit laufender Uhr) und seine Bestzeit; zwischengespeichert, bis sich das Instanz-Journal ändert
local function currentAndBest()
  if previewing then
    local best = sampleRecord({ 220, 631, 902, 1334, 1500, 1700 })
    return sampleRecord({ 192, 588, 860, 1197 }), best
  end
  if not ns.Instances.IsRunning() then return nil end
  local records = ns.History.GetInstanceLog(ns.characterKey)
  local record = records[1]
  if not (record and record.isCurrent) then return nil end
  -- Bosse, Flügel-Hinweis und Schwierigkeit im Schlüssel: sie legen den Vergleichslauf fest und stehen teils erst
  -- nach dem Betreten fest
  local key = record.time .. "#" .. (record.bosses or "") .. "#" .. tostring(record.difficultyID) .. "#"
    .. tostring(record.wing) .. "#" .. ns.Journal.Revision("instanceLog")
  if cachedBest.key ~= key then
    cachedBest.key, cachedBest.record = key, InstanceRuns.Reference(records, 1, InstanceRuns.BEST)
  end
  return record, cachedBest.record
end

-- Name mit "Rar"-Markierung
local function rareName(name)
  return name .. " " .. Theme.Hex("accent") .. L.DUNGEON_RUNS_RARE_TAG .. "|r"
end

---------------------------------------------------------------------------
-- Lauf auswerten
---------------------------------------------------------------------------
-- Pflichtbosse (ohne Rare, ungetötete echte Rare fehlen ganz) in Listenreihenfolge, besiegte Rare, letzter und nächster Boss
local function analyse(record, best)
  local fullList = InstanceBosses.RunList(record)
  local info = { required = {}, rares = {}, completed = InstanceRuns.IsCompleted(record) }
  if not fullList then return info end
  local killed, splits = InstanceBosses.Killed(record), InstanceRuns.Splits(record)
  local bestSplits = best and InstanceRuns.Splits(best) or {}
  info.splits, info.bestSplits = splits, bestSplits
  local lastIndex, lastSplit = 0, nil
  for _, id in ipairs(fullList) do
    if InstanceBosses.IsRare(id) then
      if killed[id] then info.rares[#info.rares + 1] = { name = rareName(InstanceBosses.Name(id) or "?"), seconds = splits[id] } end
    else
      info.required[#info.required + 1] = id
      if killed[id] then
        lastIndex = #info.required
        if (splits[id] or 0) >= (lastSplit or 0) then info.lastID, lastSplit = id, splits[id] end
      end
    end
  end
  for index, id in ipairs(info.required) do
    if killed[id] then
      info.required[index] = { id = id, state = SEG_DONE }
    elseif info.completed or index < lastIndex then
      info.required[index] = { id = id, state = SEG_SKIPPED }
    elseif not info.nextID then
      info.nextID = id
      info.required[index] = { id = id, state = SEG_RUNNING }
    else
      info.required[index] = { id = id, state = SEG_OPEN }
    end
  end
  -- Rare ohne Encounter: nur besiegte
  for _, rare in ipairs(InstanceBosses.Rares(record)) do
    info.rares[#info.rares + 1] = { name = rareName(rare.name or tostring(rare.npcID)), seconds = rare.seconds }
  end
  return info
end

-- Abstand zur Bestzeit beim zuletzt besiegten Boss (nil ohne Vergleich)
local function lastDelta(info)
  local id = info.lastID
  local split, bestSplit = id and info.splits[id], id and info.bestSplits[id]
  if split and bestSplit then return split - bestSplit end
end

-- Breiten der Segmente: Dauer des Abschnitts im besten Lauf, ohne vollständige Bestzeit alle gleich
local function segmentWeights(info)
  local weights, previous = {}, 0
  for index, segment in ipairs(info.required) do
    local split = info.bestSplits[segment.id]
    if not split or split <= previous then
      for fallback = 1, #info.required do weights[fallback] = 1 end
      return weights
    end
    weights[index], previous = split - previous, split
  end
  return weights
end

---------------------------------------------------------------------------
-- Split-Balken
---------------------------------------------------------------------------
local barBack = frame:CreateTexture(nil, "ARTWORK")
barBack:SetColorTexture(unpack(Theme.COLORS.surface))
local barFrame = CreateFrame("Frame", nil, frame)
barFrame:SetHeight(BAR_HEIGHT)
local SEGMENT_COLOR = { done = "note", over = "warning", running = "accent" }  -- Füllung: fertig, über Bestzeit, läuft
local segmentPool = {}  -- { back, fill }

local function paintSegment(segment, state, fraction, width)
  local fill = segment.fill
  local color = state == SEG_DONE and SEGMENT_COLOR.done or fraction > 1 and SEGMENT_COLOR.over or SEGMENT_COLOR.running
  fill:SetShown(state == SEG_DONE or (state == SEG_RUNNING and fraction > 0))
  fill:SetColorTexture(Theme.RGB(color))
  fill:SetWidth(math.max(1, width * (state == SEG_DONE and 1 or math.min(fraction, 1))))
  segment.back:SetShown(state ~= SEG_SKIPPED)  -- Lücke = übersprungen
end

local function layoutBar(info, elapsed)
  local count = #info.required
  segmentCount = count
  barFrame:SetShown(count > 0)
  if count == 0 then return end
  local weights = segmentWeights(info)
  local total = 0
  for _, weight in ipairs(weights) do total = total + weight end
  local inner = WIDTH - 2 * PAD - 2 * BORDER_SIZE - (count - 1) * SEGMENT_GAP
  local x = 0
  local from = 0
  for index, segment in ipairs(info.required) do
    local part = segmentPool[index]
    if not part then
      part = { back = barFrame:CreateTexture(nil, "ARTWORK"), fill = barFrame:CreateTexture(nil, "OVERLAY") }
      part.back:SetColorTexture(unpack(Theme.COLORS.divider))
      segmentPool[index] = part
    end
    local width = math.max(SEGMENT_MIN, math.floor(inner * weights[index] / total))
    part.back:ClearAllPoints()
    part.back:SetPoint("TOPLEFT", barFrame, "TOPLEFT", BORDER_SIZE + x, -BORDER_SIZE)
    part.back:SetSize(width, BAR_HEIGHT - 2 * BORDER_SIZE)
    part.fill:ClearAllPoints()
    part.fill:SetPoint("TOPLEFT", part.back, "TOPLEFT")
    part.fill:SetHeight(BAR_HEIGHT - 2 * BORDER_SIZE)
    local fraction = 0
    if segment.state == SEG_RUNNING then
      local target = info.bestSplits[segment.id]
      fraction = target and target > from and (elapsed - from) / (target - from) or 0
    end
    paintSegment(part, segment.state, fraction, width)
    x = x + width + SEGMENT_GAP
    from = info.splits[segment.id] or from
  end
  for index = count + 1, #segmentPool do
    segmentPool[index].back:Hide()
    segmentPool[index].fill:Hide()
  end
end

---------------------------------------------------------------------------
-- Zeilen: Rend-Event, letzter Kill, Rare, nächster Boss, Abschluss
---------------------------------------------------------------------------
local rendMain, rendNote = newText("body"), newText("body")
local rowPool = {}  -- { mark, name, split, delta } als Textfelder (letzter Kill, besiegte Rare)
local nextName, nextSub, doneText = newText("title"), newText("body"), newText("title")
local lootIcons = {}  -- Beute-Symbole im Qualitätsrahmen (Widgets.CreateItemIcon), mit Item-Tooltip

local function lootIcon(index)
  local icon = lootIcons[index]
  if icon then return icon end
  icon = Widgets.CreateItemIcon(frame, LOOT_ICON_SIZE)
  icon:EnableMouse(true)
  icon.mark = icon:CreateFontString(nil, "OVERLAY", Theme.Font("small"))  -- Stern an unbestätigter Beute
  icon.mark:SetPoint("LEFT", icon, "RIGHT", 0, 0)
  icon:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
    GameTooltip:SetHyperlink("item:" .. self.itemID)
    if self.unverified then ns.UnverifiedHint.AddLine(GameTooltip) end  -- Erklärzeile zum Stern
    GameTooltip:Show()
  end)
  icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
  lootIcons[index] = icon
  return icon
end

-- Beute des Bosses als Symbolreihe ab x; Rückgabe: Zahl gezeigter Symbole (für die Prüfzeile Lines())
local function layoutLoot(items, y)
  local x = PAD
  for index, item in ipairs(items) do
    local icon = lootIcon(index)
    icon.itemID, icon.unverified = item.itemID, item.unverified
    icon:SetItem(item.icon, ns.Items.QualityColor(item.quality))
    icon.mark:SetText(item.unverified and ns.UnverifiedHint.Mark() or "")
    icon:ClearAllPoints()
    icon:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y)
    icon:Show()
    x = x + LOOT_ICON_SIZE + GAP + (item.unverified and LOOT_ICON_SIZE / 2 or 0)
  end
  for index = #items + 1, #lootIcons do lootIcons[index]:Hide() end
end

local function rowFields(index)
  local fields = rowPool[index]
  if not fields then
    fields = { mark = newText("body"), name = newText("body"), split = newText("body", "RIGHT"), delta = newText("body", "RIGHT") }
    fields.name:SetTextColor(unpack(Theme.COLORS.textSecondary))
    fields.split:SetTextColor(unpack(Theme.COLORS.textSecondary))
    rowPool[index] = fields
  end
  return fields
end

-- Breite einer Spalte = breitester Text darin (0 = Spalte leer)
local function columnWidth(rows, key)
  local widest = 0
  for index, row in ipairs(rows) do
    if row[key] then
      local text = rowFields(index)[key]
      Widgets.SetTextIfChanged(text, row[key])
      text:SetWidth(0)
      widest = math.max(widest, text:GetStringWidth() or 0)
    end
  end
  return widest
end

-- Tabellenzeilen ab y: Haken, Name (Auslassung), Split und Abstand rechts; Rückgabe: neues y
local function layoutRows(rows, y)
  local splitWidth, deltaWidth = columnWidth(rows, "split"), columnWidth(rows, "delta")
  local splitRight = deltaWidth > 0 and deltaWidth + COLUMN_GAP or 0
  local nameRight = splitRight + splitWidth + (splitWidth > 0 and COLUMN_GAP or 0)
  for index, fields in ipairs(rowPool) do
    local row = rows[index]
    for _, key in ipairs({ "mark", "name", "split", "delta" }) do
      fields[key]:SetShown(row ~= nil and (row[key] ~= nil or key == "mark" or key == "name"))
    end
    if row then
      Widgets.SetTextIfChanged(fields.mark, row.mark or "")
      fields.mark:ClearAllPoints()
      fields.mark:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -y)
      fields.mark:SetWidth(MARK_WIDTH)
      Widgets.SetTextIfChanged(fields.name, row.name)
      fields.name:ClearAllPoints()
      fields.name:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD + MARK_WIDTH, -y)
      fields.name:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD - (row.split and nameRight or 0), -y)
      if row.split then
        fields.split:ClearAllPoints()
        fields.split:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD - splitRight, -y)
        fields.split:SetWidth(splitWidth)
      end
      if row.delta then
        fields.delta:ClearAllPoints()
        fields.delta:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD, -y)
        fields.delta:SetWidth(deltaWidth)
      end
      y = y + ROW_HEIGHT + ROW_SPACING
    end
  end
  return y
end

-- Einzeilige Textzeile unter y über die ganze Breite; text nil = ausgeblendet. Rückgabe: neues y
local function layoutLine(field, text, y, height, inset)
  field:SetShown(text ~= nil)
  if not text then return y end
  field:ClearAllPoints()
  field:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD + (inset or 0), -y)
  field:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD, -y)
  Widgets.SetTextIfChanged(field, text)
  return y + height + ROW_SPACING
end

-- Boss im Kampf: Versuchszeit und Wipes dieses Laufs (Wipes nur für Bosse ohne Kill)
local function encounterState(id, record)
  if encounter.run ~= record.time then return nil, nil end
  local wipes = encounter.wipes[id]
  local fight = encounter.active == id and Format.Duration(math.max(0, GetTime() - encounter.startedAt)) or nil
  return fight, wipes and string.format(L.DUNGEON_RUN_WIPES, wipes) or nil
end

-- Porträt des nächsten Bosses (nur mit NPC-ID), Rahmen goldgelb im Kampf nicht nötig: ein Rahmen genügt
local function showPortrait(npcID, y)
  if not npcID and not portrait then return end
  if not portrait then
    portrait = CreatureModel.Create(frame, PORTRAIT_SIZE)
    CreatureModel.AddBorder(portrait)
  end
  portrait:SetShown(npcID ~= nil)
  if npcID then
    portrait:ClearAllPoints()
    portrait:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -y)
  end
  CreatureModel.Set(portrait, npcID)
end

-- Symbolknöpfe unten rechts (keine geschützten Aktionen, auch im Kampf bedienbar); Klicks erreichen die Karte nicht
local BUTTONS = {
  { key = "guide", icon = "Interface\\Icons\\INV_Misc_ScrollUnrolled01", title = "DUNGEON_RUN_BTN_GUIDE",
    tip = "DUNGEON_RUN_BTN_GUIDE_TIP", click = function() ns.DungeonGuide.Show(true) end },
  { key = "runs", icon = "Interface\\Icons\\INV_Misc_Book_09", title = "DUNGEON_RUN_BTN_RUNS",
    tip = "DUNGEON_RUN_BTN_RUNS_TIP", click = function()
      local records = ns.History.GetInstanceLog(ns.characterKey)
      ns.InstanceRunWindow.Show(ns.characterKey, records[1] and records[1].time)
    end },
  { key = "recap", icon = "Interface\\Icons\\INV_Misc_Note_01", title = "DUNGEON_RUN_BTN_RECAP",
    tip = "DUNGEON_RUN_BTN_RECAP_TIP", click = function() ns.DungeonRecapWindow.Show() end },
}
local buttons = {}
for index, def in ipairs(BUTTONS) do
  local button = CreateFrame("Button", nil, frame)
  button:SetSize(BUTTON_SIZE, BUTTON_SIZE)
  button:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -PAD - (#BUTTONS - index) * (BUTTON_SIZE + BUTTON_GAP), PAD)
  button:SetNormalTexture(def.icon)
  button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  button:SetScript("OnClick", function() if not previewing then def.click() end end)
  Widgets.AttachTooltip(button, function() return L[def.title] end, function() return L[def.tip] end)
  buttons[def.key] = button
end

-- Rend-Event (Assist/RendEvent.lua): "Rend-Event 3:12 · Welle 3/7" und darunter "Ø 7:41 · Best 7:13", nur mit laufendem
-- oder gerade beendetem Event
local function rendEventLines()
  local state = not previewing and ns.RendEvent and ns.RendEvent.State()
  if not state then return nil end
  local main = state.running and string.format(L.REND_EVENT_RUNNING, Format.Duration(state.elapsed), state.wave,
    ns.RendEvent.WAVES) or string.format(L.REND_EVENT_DONE, Format.Duration(state.elapsed))
  local parts = {}
  local average, best = ns.RendEvent.Average(), ns.RendEvent.Best()
  if average then parts[#parts + 1] = string.format(L.REND_EVENT_AVG, Format.Duration(average)) end
  if best then parts[#parts + 1] = string.format(L.REND_EVENT_BEST, Format.Duration(best)) end
  return main, #parts > 0 and table.concat(parts, " · ") or nil
end

local function setFrameHeight(y)
  frame:SetHeight(y + PAD)
end

---------------------------------------------------------------------------
-- Aufbau
---------------------------------------------------------------------------
-- Farben beim Anwenden der Einstellungen setzen (nicht beim Laden: mit veralteter Basis gibt es noch keine Theme-Farben)
local function applyColors()
  timeText:SetTextColor(unpack(Theme.COLORS.text))
  countText:SetTextColor(unpack(Theme.COLORS.textSecondary))
  rendMain:SetTextColor(unpack(Theme.COLORS.accent))
  rendNote:SetTextColor(unpack(Theme.COLORS.textSecondary))
  doneText:SetTextColor(unpack(Theme.COLORS.text))
  nextSub:SetTextColor(unpack(Theme.COLORS.textSecondary))
end

function InstanceRunTracker.Refresh()
  if not ns.db then return end
  local record, best = currentAndBest()
  if not record or not (previewing or ns.db.showRunTracker) or (not previewing and record.time == dismissedRun) then
    frame:Hide()
    return
  end
  local info = analyse(record, best)
  -- Kampf gegen einen noch lebenden Pflichtboss (auch außer der Reihe): der Block gilt diesem Boss
  if encounter.run == record.time and encounter.active then
    for _, segment in ipairs(info.required) do
      if segment.id == encounter.active and segment.state ~= SEG_DONE then info.nextID = segment.id end
    end
  end
  local elapsed = InstanceRuns.Seconds(record)
  local texts = {}
  local y = PAD

  -- Kopf: Instanz, Bosse n/m, X
  closeButton:ClearAllPoints()
  closeButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD + 2, -PAD + 2)
  countText:ClearAllPoints()
  countText:SetPoint("TOPRIGHT", closeButton, "TOPLEFT", -GAP, -2)
  local count = InstanceBosses.ProgressText(record)
  Widgets.SetTextIfChanged(countText, count or "")
  nameText:ClearAllPoints()
  nameText:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -y)
  nameText:SetPoint("TOPRIGHT", countText, "TOPLEFT", -GAP, 0)
  Widgets.SetTextIfChanged(nameText, record.name or "?")
  y = y + ROW_HEIGHT + GAP

  -- Zeit und Abstand auf einer Zeile
  local delta = lastDelta(info)
  timeText:ClearAllPoints()
  timeText:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -y)
  Widgets.SetTextIfChanged(timeText, Format.Duration(elapsed))
  deltaText:ClearAllPoints()
  deltaText:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", -PAD, -y - timeText:GetStringHeight())
  local note = delta and RunDelta.Text(delta) or nil
  Widgets.SetTextIfChanged(deltaText, note or "")
  deltaText:SetShown(note ~= nil)
  y = y + math.max(ROW_HEIGHT, timeText:GetStringHeight() or 0) + GAP

  -- Split-Balken
  bossCount = #info.required
  barFrame:ClearAllPoints()
  barFrame:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -y)
  barFrame:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD, -y)
  barBack:ClearAllPoints()
  barBack:SetAllPoints(barFrame)
  layoutBar(info, elapsed)
  barBack:SetShown(bossCount > 0)
  if bossCount > 0 then y = y + BAR_HEIGHT + GAP end

  -- Rend-Event
  local rendMainText, rendNoteText = rendEventLines()
  y = layoutLine(rendMain, rendMainText, y, ROW_HEIGHT)
  y = layoutLine(rendNote, rendNoteText, y, ROW_HEIGHT)
  texts[#texts + 1] = rendMainText
  texts[#texts + 1] = rendNoteText

  -- Letzter Kill, besiegte Rare
  local rows = {}
  if info.lastID then
    local split = info.splits[info.lastID]
    rows[#rows + 1] = { mark = CHECK_MARK, name = InstanceBosses.Name(info.lastID) or "?",
      split = split and Format.Duration(split) or nil, delta = delta and RunDelta.Text(delta) or nil }
  end
  for _, rare in ipairs(info.rares) do
    rows[#rows + 1] = { mark = CHECK_MARK, name = rare.name, split = rare.seconds and Format.Duration(rare.seconds) or nil }
  end
  while #rowPool < #rows do rowFields(#rowPool + 1) end
  y = layoutRows(rows, y)
  for _, row in ipairs(rows) do
    texts[#texts + 1] = table.concat({ row.mark or "", row.name, row.split or "", row.delta or "" }, "  ")
  end

  -- Nächster Boss: Porträt, Name, Ziel-Split und Restzeit; im Kampf "!" mit Versuchszeit und Wipes
  local npcID = info.nextID and InstanceBosses.NpcID(info.nextID)
  local block = info.nextID ~= nil
  nextName:SetShown(block)
  nextSub:SetShown(block)
  showPortrait(npcID, y)
  if block then
    local fight, wipes = encounterState(info.nextID, record)
    local textX = PAD + (npcID and PORTRAIT_SIZE + GAP * 2 or 0)
    local mark = fight and (Theme.Hex("bad") .. "!|r") or (Theme.Hex("accent") .. NEXT_MARK .. "|r")
    local name = InstanceBosses.Name(info.nextID) or "?"
    local left, rest
    if fight then
      left = string.format(L.DUNGEON_RUN_FIGHT, fight) .. (wipes and (" · " .. wipes) or "")
    else
      local target = info.bestSplits[info.nextID]
      if target then
        left = string.format(L.DUNGEON_RUN_TARGET, Format.Duration(target))
        local remaining = target - elapsed
        rest = remaining >= 0 and (Theme.Hex("info") .. string.format(L.DUNGEON_RUN_REMAINING, Format.Duration(remaining)) .. "|r")
          or RunDelta.Decorate(1, string.format(L.DUNGEON_RUN_OVER, Format.Duration(-remaining)))
      end
      if wipes then left = (left and (left .. " · ") or "") .. wipes end
    end
    local sub = (left or "") .. (rest and ((left and " " or "") .. rest) or "")
    nextName:ClearAllPoints()
    nextName:SetPoint("TOPLEFT", frame, "TOPLEFT", textX, -y)
    nextName:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD, -y)
    Widgets.SetTextIfChanged(nextName, mark .. " " .. name)
    nextName:SetTextColor(unpack(Theme.COLORS.text))
    nextSub:ClearAllPoints()
    nextSub:SetPoint("TOPLEFT", frame, "TOPLEFT", textX, -y - ROW_HEIGHT - GAP / 2)
    nextSub:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD, -y - ROW_HEIGHT - GAP / 2)
    Widgets.SetTextIfChanged(nextSub, sub)
    texts[#texts + 1] = mark .. "  " .. name .. "  " .. sub
    y = y + (npcID and PORTRAIT_SIZE or 2 * ROW_HEIGHT) + GAP
  end

  -- Abschluss
  y = layoutLine(doneText, info.completed and (CHECK_MARK .. " " .. L.DUNGEON_RUNS_STATUS_DONE) or nil, y, ROW_HEIGHT)

  -- Fuß: Beute des nächsten Bosses links, Symbolknöpfe rechts (feste Zeile unten)
  local loot = info.nextID and ns.BossLoot.IconItems(ns.BossLoot.ForBoss(npcID, record.mapID, info.nextID)) or {}
  layoutLoot(loot, y)
  for _, item in ipairs(loot) do texts[#texts + 1] = tostring(item.itemID) end
  y = y + BUTTON_SIZE
  setFrameHeight(y)

  rowCount = #rows + (block and 1 or 0)
  lastLines, lastNote = table.concat(texts, "\n"), note or ""
  frame:Show()
end

-- Boss im Kampf und Wipes: ENCOUNTER_START/END (geheime Werte werden ignoriert)
local function onEncounter(encounterID, success, started)
  local run = ns.Instances.IsRunning() and ns.Instances.GetCurrentRun()
  if not run or ns.IsSecret(encounterID) or type(encounterID) ~= "number" then return end
  if encounter.run ~= run.startedAt then encounter = { run = run.startedAt, wipes = {} } end
  local id = InstanceBosses.Normalize(InstanceBosses.List(run.mapID, run.difficultyID), encounterID)
  if started then
    encounter.active, encounter.startedAt = id, GetTime()
  else
    encounter.active = nil
    if not ns.IsSecret(success) and success ~= 1 then encounter.wipes[id] = (encounter.wipes[id] or 0) + 1 end
  end
  ns.Debug("tracker", "encounter %s %s, wipes %s", id, started and "start" or "end", encounter.wipes[id] or 0)
  InstanceRunTracker.Refresh()
end
ns.RegisterEvent("ENCOUNTER_START", function(encounterID) onEncounter(encounterID, nil, true) end)
ns.RegisterEvent("ENCOUNTER_END", function(encounterID, _, _, _, success) onEncounter(encounterID, success, false) end)

-- Aufbau des Trackers (Pflichtbosse, Textzeilen, Segmente, Reihenabstand, Porträtrahmen); für Tests und Checks
function InstanceRunTracker.Layout()
  return { bosses = bossCount, rowSpacing = ROW_SPACING, rows = rowCount, segments = segmentCount, width = WIDTH,
    portraitBorder = portrait and portrait.border and true or false }
end

-- Test-Zugriff: Texte der Zeilen und Beute mit "\n" verbunden, und die Zeile unter der Zeit
function InstanceRunTracker.Lines()
  return lastLines, lastNote
end

-- Test-Zugriff: die Beute-Symbole (Rahmen mit itemID, unverified)
function InstanceRunTracker.LootIcons()
  return lootIcons
end

-- Test-Zugriff: die Symbolknöpfe (guide, runs, recap)
function InstanceRunTracker.Buttons()
  return buttons
end

-- Test-Zugriff: die Karte (frame.title/.note/.time) und das Porträt des nächsten Bosses (nil = nie gebraucht)
function InstanceRunTracker.Card()
  return card, portrait
end

ns.Frames.Register({
  id = "dungeonRun", frame = frame, label = "EDIT_FRAME_DUNGEON_RUN", default = DEFAULT_POS,
  settingsPage = "OPTIONS_PAGE_DUNGEON_RUNS", clickable = true, noTipInCombat = true, dragWhenUnlocked = true,
  actionsTip = function() return L.DUNGEON_RUN_TRACKER_CLICK_TIP end,
  preview = function(on)
    previewing = on and true or false
    InstanceRunTracker.Refresh()
  end,
  hide = function()
    ns.Set("showRunTracker", false)
  end,
})

-- Linksklick: Recap des offenen Laufs; nach Frames.Register, weil das OnDragStart setzt (ein Ziehen ist kein Klick)
local dragged = false
frame:HookScript("OnDragStart", function() dragged = true end)
frame:HookScript("OnMouseUp", function(_, mouseButton)
  local wasDragged = dragged
  dragged = false
  if mouseButton ~= "LeftButton" or wasDragged or previewing or (ns.EditMode and ns.EditMode.IsActive()) then return end
  ns.DungeonRecapWindow.Show()
end)

ns.Every(1, InstanceRunTracker.Refresh, function(db) return db.showRunTracker end)
ns.RegisterApply(applyColors)
ns.RegisterApply(InstanceRunTracker.Refresh)
