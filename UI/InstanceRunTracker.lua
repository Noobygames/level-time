-- Live-Tracker für Dungeon- und Raid-Runs (Roadmap 493, Einstellung showRunTracker, Standard an): eine Karte
-- (Lib/Card.lua), nur solange die Uhr des Instanz-Laufs läuft. Titel = Instanz, große Zeile = Laufzeit und Abstand
-- zur Bestzeit beim letzten Boss (Format.SplitDelta: Theme good = schneller, bad = langsamer) als kleine Zeile darunter.
-- Die Karte hat feste Breite (CARD_WIDTH, kein Springen der Kante); darunter Tabellenzeilen über die ganze Breite: Name
-- links (Haken, ">" = nächster Boss, Rest gedämpft; Rar-Bosse und besiegte Rare mit "Rar", nie im Balken; echte Rare
-- mit Spawn-Chance (InstanceBosses.IsRareSpawn) erst nach dem Kill; eine Zeile mit
-- Auslassung), Split und Abstand zum Split der Bestzeit rechts in zwei Spalten, deren Breite der breiteste Text bestimmt.
-- Dann Beute-Symbole des nächsten Bosses (Assist/BossLoot.lua, mit Item-Tooltip); Kills, Tode und XP/h stehen im Recap.
-- Haken und "›" (nächster Boss) stehen in einer eigenen 16-px-Spalte. Ab COLLAPSE_ABOVE_BOSSES Bossen bleiben nur der
-- zuletzt besiegte Boss, der nächste und besiegte Rare, der Rest wird "+N weitere". Klickbar: beim Überfahren goldener
-- Rahmen, der Bedienhinweis erscheint im Kampf nicht. Balken = besiegte Bosse; im Symbolfeld das Porträt des nächsten Bosses
-- (Lib/CreatureModel.lua, nur mit NPC-ID). Vergleich = schnellster abgeschlossener Lauf derselben Instanz und Route;
-- Zeiten ab der ersten Bewegung (InstanceRuns.lua).
-- Position und Größe über Lib/Frames.lua (Id "dungeonRun", im Edit-Modus mit Beispiel-Lauf). Aktualisiert einmal je
-- Sekunde, solange die Einstellung an ist. Linksklick (ohne Ziehen) öffnet den Dungeon-Recap mit dem Zwischenstand
-- (LT-405), der Tooltip sagt das. Unten drei Symbolknöpfe: Guide der Instanz, Lauf-Fenster, Recap.
-- Kampf mit Boss (ENCOUNTER_START/END, auch in Forever lesbar, wo Kampflog, Ziel und Rufe geheim sind): die Zeile des
-- Bosses zeigt "!" und die Versuchszeit, nach einem Wipe "N Wipes"; Zähler gelten je Lauf.
local _, ns = ...
local L = ns.L
local Theme = ns.Theme
local Format = ns.Format
local Widgets = ns.Widgets
local InstanceBosses = ns.InstanceBosses
local InstanceRuns = ns.InstanceRuns
local CreatureModel = ns.CreatureModel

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

local ROW_SPACING = Widgets.LINE_GAP  -- Abstand zwischen den Bossreihen
local ROW_HEIGHT = 16
local LOOT_HEIGHT = LOOT_ICON_SIZE  -- Zeile mit den Beute-Symbolen (Luft kommt aus ROW_SPACING)
local COLUMN_GAP = Widgets.GROUP_GAP
local CARD_WIDTH = 340  -- kleines Fenster nach DESIGN.md
local COLLAPSE_ABOVE_BOSSES = 4  -- mehr Bosse: zuletzt besiegter, nächster und besiegte Rare, der Rest als "+N weitere"
local PORTRAIT_SIZE = 48  -- Porträt des nächsten Bosses größer als das Standard-Symbol einer Karte
-- X: diesen Lauf nicht mehr zeigen (dismissedRun = Startzeit des Laufs); ganz abschalten: showRunTracker
local dismissedRun
local card = ns.Card.Create(ns.GlobalName("DungeonRun"), { iconSize = PORTRAIT_SIZE, width = CARD_WIDTH, onClose = function()
  local records = ns.History and ns.characterKey and ns.History.GetInstanceLog(ns.characterKey)
  dismissedRun = records and records[1] and records[1].time
  ns.InstanceRunTracker.Refresh()
end })
-- Goldener Rahmen beim Überfahren: zeigt, dass die Karte klickbar ist (Theme goldHover, 1 px)
local hoverBorder = {}
for _, edge in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
  { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
  local line = card.frame:CreateTexture(nil, "OVERLAY")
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
card.frame:HookScript("OnEnter", function() setHoverBorder(true) end)
card.frame:HookScript("OnLeave", function() setHoverBorder(false) end)
ns.Widgets.EnableItemLinks(card.frame)  -- Beute-Symbole des nächsten Bosses mit Item-Tooltip
-- Stern an unbestätigter Beute: Erklärzeile im Item-Tooltip
card.frame:SetScript("OnHyperlinkEnter", function(self, link)
  GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
  GameTooltip:SetHyperlink(link)
  if ns.BossLoot.IsUnverifiedLink(link) then ns.UnverifiedHint.AddLine(GameTooltip) end
  GameTooltip:Show()
end)
local previewing = false
local encounter = { run = nil, active = nil, startedAt = 0, wipes = {} }  -- Boss im Kampf und Wipes des Laufs (run = Startzeit)
local cachedBest = {}  -- Bestzeit zum offenen Lauf: { key, record }
local portrait  -- Porträt des nächsten Bosses, beim ersten Bedarf angelegt
local bossCount, expanded = 0, true  -- zuletzt gezeigter Lauf (für Layout())
-- Fläche unter dem Kopf der Karte; die Textfelder hängen am Kartenrahmen (dort laufen die Item-Links)
local content = CreateFrame("Frame", nil, card.frame)
local rowPool, rowCount = {}, 0  -- Zeilen { mark, name, split, delta } als Textfelder
local lootLine  -- Beute-Symbole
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
  if previewing then return sampleRecord({ 192, 588, 860, 1197 }), sampleRecord({ 220, 631, 902, 1334 }) end
  if not ns.Instances.IsRunning() then return nil end
  local records = ns.History.GetInstanceLog(ns.characterKey)
  local record = records[1]
  if not (record and record.isCurrent) then return nil end
  -- Bosse im Schlüssel: der erste Kill legt den Flügel fest und damit den Vergleichslauf
  local key = record.time .. "#" .. (record.bosses or "") .. "#" .. ns.Journal.Revision("instanceLog")
  if cachedBest.key ~= key then
    cachedBest.key, cachedBest.record = key, InstanceRuns.Reference(records, 1, InstanceRuns.BEST)
  end
  return record, cachedBest.record
end

local function newText(justify)
  local text = card.frame:CreateFontString(nil, "OVERLAY", Theme.Font("body"))
  text:SetJustifyH(justify)
  text:SetWordWrap(false)  -- eine Zeile, zu lang = Auslassung
  return text
end

-- Name mit "Rar"-Markierung
local function rareName(name)
  return name .. " " .. Theme.Hex("accent") .. L.DUNGEON_RUNS_RARE_TAG .. "|r"
end

-- Kompakt: nächster Boss (keep), zuletzt besiegter Boss (lastKilled) und besiegte Rare bleiben, der Rest wird zu
-- "+N weitere"
local function compact(lines, lastKilled)
  local result, hidden = {}, 0
  for _, line in ipairs(lines) do
    if line.keep or line == lastKilled or (line.killed and line.rare) then
      result[#result + 1] = line
    else
      hidden = hidden + 1
    end
  end
  if hidden > 0 then
    result[#result + 1] = { name = Theme.Hex("muted") .. string.format(L.DUNGEON_RUN_MORE_BOSSES, hidden) .. "|r" }
  end
  return result
end

-- Boss im Kampf: "!" und Versuchszeit; Wipes dieses Laufs als gedämpfter Zusatz (nur für Bosse ohne Kill)
local function markEncounter(line, id, name, record)
  if encounter.run ~= record.time then return end
  local wipes = encounter.wipes[id]
  if wipes then line.delta = Theme.Hex("muted") .. string.format(L.DUNGEON_RUN_WIPES, wipes) .. "|r" end
  if encounter.active == id then
    line.mark, line.name, line.keep = Theme.Hex("bad") .. "!|r", name, true
    line.split = Format.Duration(math.max(0, GetTime() - encounter.startedAt))
  end
end

-- Zeilen { name, split, delta } der Bossliste, Abstand zur Bestzeit beim zuletzt besiegten Boss (nil ohne Vergleich) und nächster Boss
local function bossLines(record, best)
  local fullList = InstanceBosses.RunList(record)
  if not fullList then bossCount, expanded = 0, true return {}, nil, nil end
  local killed, splits = InstanceBosses.Killed(record), InstanceRuns.Splits(record)
  local list = {}
  for _, id in ipairs(fullList) do
    if killed[id] or not InstanceBosses.IsRareSpawn(id) then list[#list + 1] = id end
  end
  local bestSplits = best and InstanceRuns.Splits(best) or {}
  local lines, nextID, lastDelta, lastSplit = {}, nil, nil, -1
  local lastKilled, lastKilledSplit  -- zuletzt besiegter Boss (nicht Rare), nach Split, sonst Listenreihenfolge
  for _, id in ipairs(list) do
    local name = InstanceBosses.Name(id) or "?"
    if InstanceBosses.IsRare(id) then name = rareName(name) end
    if killed[id] then
      local split = splits[id]
      local line = { mark = CHECK_MARK, name = name, killed = true, rare = InstanceBosses.IsRare(id) }
      if not line.rare and (split or 0) >= (lastKilledSplit or 0) then lastKilled, lastKilledSplit = line, split end
      if split then
        line.split = Format.Duration(split)
        if bestSplits[id] then
          line.delta = Format.SplitDelta(split - bestSplits[id])
          if split > lastSplit then lastSplit, lastDelta = split, split - bestSplits[id] end
        end
      end
      lines[#lines + 1] = line
    elseif not nextID and not InstanceBosses.IsRare(id) then
      nextID = id
      lines[#lines + 1] = { mark = Theme.Hex("accent") .. NEXT_MARK .. "|r", name = name, keep = true }
      markEncounter(lines[#lines], id, name, record)
    else
      lines[#lines + 1] = { name = Theme.Hex("muted") .. name .. "|r" }
      markEncounter(lines[#lines], id, name, record)
    end
  end
  bossCount, expanded = #list, #list <= COLLAPSE_ABOVE_BOSSES
  if not expanded then lines = compact(lines, lastKilled) end
  -- Rare ohne Encounter: nur besiegte, unter der Bossliste
  for _, rare in ipairs(InstanceBosses.Rares(record)) do
    lines[#lines + 1] = { mark = CHECK_MARK, name = rareName(rare.name or tostring(rare.npcID)),
      split = Format.Duration(rare.seconds) }
  end
  return lines, lastDelta, nextID
end

-- Porträt des nächsten Bosses über dem Kartensymbol (nur mit NPC-ID)
local function showPortrait(npcID)
  if not npcID and not portrait then return end
  if not portrait then
    portrait = CreatureModel.Create(card.frame, 1)
    portrait:SetAllPoints(card.frame.icon)
    CreatureModel.AddBorder(portrait)
  end
  portrait:SetShown(npcID ~= nil)
  CreatureModel.Set(portrait, npcID)
end

-- Breite einer Spalte = breitester Text darin (0 = Spalte leer)
local function columnWidth(rows, key)
  local widest = 0
  for index, row in ipairs(rows) do
    if row[key] then
      local text = rowPool[index][key]
      Widgets.SetTextIfChanged(text, row[key])
      text:SetWidth(0)
      widest = math.max(widest, text:GetStringWidth() or 0)
    end
  end
  return widest
end

-- Tabellenzeilen untereinander in die Fläche legen; Rückgabe: Höhe, Zeilenzahl bleibt in rowCount
local function layoutRows(rows)
  while #rowPool < #rows do
    local fields = { mark = newText("LEFT"), name = newText("LEFT"), split = newText("RIGHT"), delta = newText("RIGHT") }
    fields.name:SetTextColor(unpack(Theme.COLORS.text))
    rowPool[#rowPool + 1] = fields
  end
  local splitWidth, deltaWidth = columnWidth(rows, "split"), columnWidth(rows, "delta")
  local splitRight = deltaWidth > 0 and deltaWidth + COLUMN_GAP or 0  -- Abstand der Splits vom rechten Rand
  local nameRight = splitRight + splitWidth + (splitWidth > 0 and COLUMN_GAP or 0)
  local y, texts = 0, {}
  for index, fields in ipairs(rowPool) do
    local row = rows[index]
    fields.mark:SetShown(row ~= nil)
    fields.name:SetShown(row ~= nil)
    fields.split:SetShown(row ~= nil and row.split ~= nil)
    fields.delta:SetShown(row ~= nil and row.delta ~= nil)
    if row then
      Widgets.SetTextIfChanged(fields.mark, row.mark or "")
      fields.mark:ClearAllPoints()
      fields.mark:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
      fields.mark:SetWidth(MARK_WIDTH)
      Widgets.SetTextIfChanged(fields.name, row.name)
      fields.name:ClearAllPoints()
      fields.name:SetPoint("TOPLEFT", content, "TOPLEFT", MARK_WIDTH, -y)
      fields.name:SetPoint("TOPRIGHT", content, "TOPRIGHT", row.split and -nameRight or 0, -y)
      if row.split then
        fields.split:ClearAllPoints()
        fields.split:SetPoint("TOPRIGHT", content, "TOPRIGHT", -splitRight, -y)
        fields.split:SetWidth(splitWidth)
      end
      if row.delta then
        fields.delta:ClearAllPoints()
        fields.delta:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -y)
        fields.delta:SetWidth(deltaWidth)
      end
      texts[#texts + 1] = table.concat({ row.mark or "", row.name, row.split or "", row.delta or "" }, "  ")
      y = y + ROW_HEIGHT + ROW_SPACING
    end
  end
  rowCount = #rows
  return y, texts
end

-- Einzeilige Textzeile unter y; text nil = ausgeblendet. Rückgabe: neues y
local function layoutLine(field, text, y, height)
  field:SetShown(text ~= nil)
  if not text then return y end
  field:ClearAllPoints()
  field:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
  field:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -y)
  Widgets.SetTextIfChanged(field, text)
  return y + height + ROW_SPACING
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
  local button = CreateFrame("Button", nil, content)
  button:SetSize(BUTTON_SIZE, BUTTON_SIZE)
  button:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", -(#BUTTONS - index) * (BUTTON_SIZE + BUTTON_GAP), 0)
  button:SetNormalTexture(def.icon)
  button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  button:SetScript("OnClick", function() if not previewing then def.click() end end)
  Widgets.AttachTooltip(button, function() return L[def.title] end, function() return L[def.tip] end)
  buttons[def.key] = button
end

-- Bossreihen, Beute-Symbole und Knopfzeile in der Fläche; Rückgabe: Höhe und die Texte (Zeilen, Beute)
local function layoutContent(rows, loot)
  lootLine = lootLine or newText("LEFT")
  local y, texts = layoutRows(rows)
  y = layoutLine(lootLine, loot, y, LOOT_HEIGHT)
  texts[#texts + 1] = loot
  return math.max(0, y - ROW_SPACING) + ROW_SPACING + BUTTON_SIZE, texts
end

function InstanceRunTracker.Refresh()
  if not ns.db then return end
  local record, best = currentAndBest()
  if not record or not (previewing or ns.db.showRunTracker) or (not previewing and record.time == dismissedRun) then
    card.frame:Hide()
    return
  end
  local rows, delta, nextID = bossLines(record, best)
  local npcID = nextID and InstanceBosses.NpcID(nextID)
  local loot = nextID and ns.BossLoot.IconLinks(ns.BossLoot.ForBoss(npcID, record.mapID, nextID), LOOT_ICON_SIZE)
  local note = delta and string.format(L.DUNGEON_RUN_VS_BEST, Format.SplitDelta(delta)) or nil
  -- Fläche zuerst, damit die Karte ihre Breite für die Spalten kennt; die Höhe geht dann in card.Set ein
  local height, texts = layoutContent(rows, loot)
  lastLines, lastNote = table.concat(texts, "\n"), note or ""
  -- icon = Platzhalter, das Porträt liegt deckend darüber
  card.Set({ color = { Theme.RGB("accent") }, title = record.name or "?", time = true,
    timeText = Format.Duration(InstanceRuns.Seconds(record)), timeNote = note, content = { frame = content, height = height },
    icon = npcID and CreatureModel.FALLBACK_ICON or nil })
  showPortrait(npcID)
  -- Balken = Fortschritt ohne Rar-Bosse ("3/7")
  local done, required = InstanceBosses.Progress(record)
  card.SetFraction(done and required > 0 and done / required or 0)
  card.frame:Show()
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

-- Aufbau des Trackers (Boss-Anzahl, ausgeklappt?, Reihenabstand, Porträtrahmen); für Tests und Checks
function InstanceRunTracker.Layout()
  return { bosses = bossCount, expanded = expanded, rowSpacing = ROW_SPACING, rows = rowCount,
    collapseAbove = COLLAPSE_ABOVE_BOSSES, portraitBorder = portrait and portrait.border and true or false }
end

-- Test-Zugriff: Texte der Zeilen und Beute mit "\n" verbunden, und die Zeile unter der Zeit
function InstanceRunTracker.Lines()
  return lastLines, lastNote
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
  id = "dungeonRun", frame = card.frame, label = "EDIT_FRAME_DUNGEON_RUN", default = DEFAULT_POS,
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
card.frame:HookScript("OnDragStart", function() dragged = true end)
card.frame:HookScript("OnMouseUp", function(_, mouseButton)
  local wasDragged = dragged
  dragged = false
  if mouseButton ~= "LeftButton" or wasDragged or previewing or (ns.EditMode and ns.EditMode.IsActive()) then return end
  ns.DungeonRecapWindow.Show()
end)

ns.Every(1, InstanceRunTracker.Refresh, function(db) return db.showRunTracker end)
ns.RegisterApply(InstanceRunTracker.Refresh)
