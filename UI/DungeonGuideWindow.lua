-- Fenster des Dungeon Guides v2 (Klickdummy DungeonGuideV2), von oben nach unten:
--   Kopf 40: Instanzname (der Titel ist selbst die Dungeon-Auswahl, ns.Dropdown), Menü ⋯ ("Nicht mehr automatisch
--     anzeigen", Einstellung dungeonGuideAuto) und Schließen.
--   Seitenkopf 80: Pfeil zurück, Dungeonbild abgedunkelt als Grund, Porträt (Lib/CreatureModel.lua) im Goldrahmen, Name
--     (Klick = Seitenliste mit besiegten Bossen), "Boss n/m · Stufe X · Nx besiegt" und direkt darunter die Bossleiste
--     (ein 20er Knopf je Seite: Trash zuerst, dann die Bosse als Nummer; aktuelle Seite mit Goldrand, besiegte gedimmt
--     mit grünem Haken, Tooltip = Seitentitel), Pfeil vor. Passen nicht alle Knöpfe, wandert der Ausschnitt mit der Seite.
--   Filterzeile 44: Rollenfilter als eine Segmentleiste Alle / Tank / Heiler / Schaden mit Anzahl (Typ -> Rolle:
--     MechanicTips.ROLE; Ausweichen und Position gelten für alle; Standard "auto" = eigene Gruppenrolle, Wahl in
--     dungeonGuideRole) und "Teilen" (Assist/GuideShare.lua: Mechaniken der Seite in den Gruppenchat).
--   Mechanikliste (Bildlauf): nach Typ gruppiert, Gruppenkopf mit Farbleiste, Typname und Anzahl; je Mechanik Symbol,
--     Zaubername als Link (Tooltip beim Überfahren, Shift-Klick) und der Tipp darunter; Trash nennt den Gegner dazu.
-- Im Kampf klappt das Fenster auf den Kopf zusammen und danach wieder auf (eigener Rahmen, kein geschützter).
-- Position über Lib/Frames.lua (Edit-Modus mit Beispielseite, ziehbar solange nicht gesperrt).
--   DungeonGuideWindow.Show(instanceName, pages, mapID, key), pages wie DungeonGuide.Pages, key wie DungeonGuide.Dungeons
local _, ns = ...
local L = ns.L
local Widgets = ns.Widgets
local Theme = ns.Theme
if ns.CORE_MISSING then return end  -- veraltete Basis (Core/Bootstrap.lua)
local CreatureModel = ns.CreatureModel
local MechanicTips = ns.MechanicTips

local DungeonGuideWindow = {}
ns.DungeonGuideWindow = DungeonGuideWindow

-- Rechts am Rand: links liegen die Gruppenrahmen, oben die Minimap
local DEFAULT_POSITION = { "RIGHT", "RIGHT", -40, -40 }
local WIDTH = 440
local HEIGHT = 520
local PADDING = Widgets.CARD_PADDING
local TITLE_HEIGHT = Widgets.HEADER_HEIGHT
local PICK_HEIGHT = 24  -- Höhe der Titel-Klickfläche
local FILTER_HEIGHT = 44
local STRIP_BUTTON = 20
local ARROW_WIDTH = 24
local STRIP_GAP = Widgets.LINE_GAP
local MENU_SIZE = 24
local HEAD_HEIGHT = 80
local HEAD_PORTRAIT = 56
local PORTRAIT_BORDER = 3  -- Goldrahmen ragt so weit über das Porträt hinaus
local CHIP_HEIGHT = Widgets.ROW_COMPACT
local CHIP_PADDING = Widgets.BUTTON_TEXT_PADDING
local ROW_ICON = 20
local ROW_GAP = Widgets.GROUP_GAP
local GROUP_HEIGHT = 16
local GROUP_BAR = 2  -- Farbleiste links am Gruppenkopf
local LINE_GAP = Widgets.LINE_GAP
local GAP = Widgets.GROUP_GAP
local SCROLL_STEP = 40
local BACKGROUND_ALPHA = 0.94
local ART_DIM = 0.45  -- Dungeonbild im Seitenkopf: so viel von der Helligkeit bleibt
local ICON = "Interface\\Icons\\INV_Misc_ScrollUnrolled01"
local CHECK_TEXTURE = "Interface\\Buttons\\UI-CheckBox-Check"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local BODY_WIDTH = WIDTH - 2 * PADDING
-- Breite der Bossleiste: zwischen Porträt und rechtem Pfeil
local STRIP_WIDTH = WIDTH - 2 * (GAP + ARROW_WIDTH + GAP) - 2 * PORTRAIT_BORDER - HEAD_PORTRAIT - GAP
local LIST_WIDTH = BODY_WIDTH - 20  -- Platz für die Bildlaufleiste
local TIP_X = ROW_ICON + ROW_GAP
local MENU_KEY_HIDE, MENU_KEY_SETTINGS = "hide", "settings"
local SETTINGS_PAGE = "OPTIONS_PAGE_DUNGEON_GUIDE"  -- wie settingsPage der Fensteranmeldung unten
local ROLES = { "all", "tank", "healer", "damage" }

local pages, pageIndex, instanceName, shownMapID, shownKey = {}, 1, "", nil, nil
local editing = false
local collapsed = false  -- im Kampf auf den Kopf zusammengeklappt
local stripFirst = 1     -- erste Seite im Ausschnitt der Bossleiste
local stripButtons, rows, groupHeads = {}, {}, {}
local roleCounts = {}

local panel = Widgets.CreatePanel(ns.GlobalName("DungeonGuide"), BACKGROUND_ALPHA)
panel:SetSize(WIDTH, HEIGHT)
panel:Hide()
table.insert(UISpecialFrames, ns.GlobalName("DungeonGuide"))  -- mit ESC schließen
local header = Widgets.CreateWindowHeader(panel, "", { onClose = function() DungeonGuideWindow.Hide() end })
header:SetIcon(ICON)
-- Feste Fensterbreite (Seiteninhalt): lange Instanznamen (fr/es) enden mit "..." vor dem Schließen-Knopf
header.title:SetJustifyH("LEFT")
header.title:SetWordWrap(false)

-- Menü ⋯: Einmal-Einstellungen statt eines dauerhaften Fußes
local menuButton = Widgets.CreateButton(header, MENU_SIZE, MENU_SIZE, function(self)
  ns.Dropdown.Open(self, { entries = { { key = MENU_KEY_HIDE, text = L.DUNGEON_GUIDE_DONT_SHOW },
      { key = MENU_KEY_SETTINGS, text = L.DUNGEON_GUIDE_OPEN_SETTINGS } },
    current = not ns.db.dungeonGuideAuto and MENU_KEY_HIDE or nil,
    onPick = function(key)
      if key == MENU_KEY_SETTINGS then ns.ShowOptionsPage(SETTINGS_PAGE)
      else ns.Set("dungeonGuideAuto", not ns.db.dungeonGuideAuto) end
    end })
end)
menuButton:SetPoint("RIGHT", header.actions, "RIGHT")
menuButton:SetText("…")
Widgets.AttachTooltip(menuButton, function() return L.DUNGEON_GUIDE_MENU end,
  function() return L.DUNGEON_GUIDE_MENU_TIP end)
header.actions:SetWidth(MENU_SIZE)
header.title:SetPoint("RIGHT", menuButton, "LEFT", -PADDING, 0)

-- Rumpf unter dem Kopf: im Kampf ausgeblendet, das Fenster schrumpft auf den Kopf
local body = CreateFrame("Frame", nil, panel)
body:SetPoint("TOPLEFT", 0, -TITLE_HEIGHT)
body:SetPoint("BOTTOMRIGHT")

-- Dungeonwahl: der Titel selbst; Klick öffnet die Auswahlliste
local pick = CreateFrame("Button", nil, header)
pick:SetPoint("LEFT", header.title, "LEFT", 0, 0)
pick:SetPoint("RIGHT", header.title, "RIGHT", 0, 0)
pick:SetHeight(PICK_HEIGHT)
pick:SetScript("OnClick", function(self)
  local entries = {}
  for _, dungeon in ipairs(ns.DungeonGuide.Dungeons()) do
    local text = dungeon.maxLevel == math.huge and dungeon.name
      or string.format("%s  %s%s|r", dungeon.name, Theme.Hex("note"),
        string.format(L.INSTANCE_LEVELS, dungeon.minLevel, dungeon.maxLevel))
    entries[#entries + 1] = { key = dungeon.key, text = text }
  end
  ns.Dropdown.Open(self, { entries = entries, current = shownKey,
    onPick = function(key) ns.DungeonGuide.ShowKey(key) end })
end)
pick:HookScript("OnEnter", function() header.title:SetTextColor(Theme.RGB("gold")) end)
pick:HookScript("OnLeave", function() header.title:SetTextColor(Theme.RGB("text")) end)
Widgets.AttachTooltip(pick, function() return L.DUNGEON_GUIDE_PICK end, function() return L.DUNGEON_GUIDE_PICK_TIP end)

---------------------------------------------------------------------------
-- Seitenkopf
---------------------------------------------------------------------------
local head = CreateFrame("Frame", nil, body)
head:SetPoint("TOPLEFT")
head:SetPoint("TOPRIGHT")
head:SetHeight(HEAD_HEIGHT)
head.art = head:CreateTexture(nil, "BACKGROUND")
head.art:SetAllPoints()
head.art:SetVertexColor(ART_DIM, ART_DIM, ART_DIM)

head.portrait = CreatureModel.Create(head, HEAD_PORTRAIT)
head.portrait:SetPoint("LEFT", ARROW_WIDTH + 2 * GAP + PORTRAIT_BORDER, 0)
head.frame = CreateFrame("Frame", nil, head, "BackdropTemplate")
head.frame:SetPoint("TOPLEFT", head.portrait, -PORTRAIT_BORDER, PORTRAIT_BORDER)
head.frame:SetPoint("BOTTOMRIGHT", head.portrait, PORTRAIT_BORDER, -PORTRAIT_BORDER)
head.frame:SetBackdrop({ edgeFile = Theme.TOOLTIP_BACKDROP.edgeFile, edgeSize = Theme.TOOLTIP_BACKDROP.edgeSize })

local function turn(delta)
  DungeonGuideWindow.ShowPage(pageIndex + delta)
end
local prevButton = Widgets.CreateButton(head, ARROW_WIDTH, HEAD_PORTRAIT, function() turn(-1) end)
prevButton:SetPoint("LEFT", GAP, 0)
prevButton:SetText("<")
local nextButton = Widgets.CreateButton(head, ARROW_WIDTH, HEAD_PORTRAIT, function() turn(1) end)
nextButton:SetPoint("RIGHT", -GAP, 0)
nextButton:SetText(">")
Widgets.AttachTooltip(prevButton, function() return L.DUNGEON_GUIDE_PREV end)
Widgets.AttachTooltip(nextButton, function() return L.DUNGEON_GUIDE_NEXT end)

-- Bossleiste direkt unter der Zeile mit "Boss n/m": ein kleiner Knopf je Seite (kein Modell je Knopf, bis zu 15 Seiten)
local strip = CreateFrame("Frame", nil, head)
strip:SetHeight(STRIP_BUTTON)

local function getStripButton(index)
  if stripButtons[index] then return stripButtons[index] end
  local button = Widgets.CreateButton(strip, STRIP_BUTTON, STRIP_BUTTON, function() DungeonGuideWindow.ShowPage(index) end)
  button.icon = button:CreateTexture(nil, "ARTWORK")
  button.icon:SetPoint("CENTER")
  button.icon:SetSize(STRIP_BUTTON - 6, STRIP_BUTTON - 6)
  button.icon:SetTexture(CreatureModel.FALLBACK_ICON)
  button.check = button:CreateTexture(nil, "OVERLAY")
  button.check:SetSize(10, 10)
  button.check:SetPoint("BOTTOMRIGHT", 2, -2)
  button.check:SetTexture(CHECK_TEXTURE)
  button.check:SetVertexColor(Theme.RGB("good"))
  Widgets.AttachTooltip(button, function()
    local page = pages[index]
    local killed = page and page.units[1] and page.units[1].killed
    return killed and string.format("%s  %s", page.title, L.DUNGEON_GUIDE_KILLED) or (page and page.title or "")
  end)
  stripButtons[index] = button
  return button
end

-- Knöpfe der Seiten im Ausschnitt setzen; der Ausschnitt wandert so, dass die aktuelle Seite sichtbar bleibt
local function layoutStrip()
  local capacity = math.max(1, math.floor((STRIP_WIDTH + STRIP_GAP) / (STRIP_BUTTON + STRIP_GAP)))
  if pageIndex < stripFirst then stripFirst = pageIndex end
  if pageIndex > stripFirst + capacity - 1 then stripFirst = pageIndex - capacity + 1 end
  stripFirst = math.max(1, math.min(stripFirst, math.max(1, #pages - capacity + 1)))
  local last = math.min(#pages, stripFirst + capacity - 1)
  local bossNo = 0
  for index, page in ipairs(pages) do
    local button = getStripButton(index)
    if not page.trash then bossNo = bossNo + 1 end
    local visible = index >= stripFirst and index <= last
    button:SetShown(visible)
    if visible then
      local killed = page.units[1] and page.units[1].killed == true
      button:ClearAllPoints()
      button:SetPoint("LEFT", (index - stripFirst) * (STRIP_BUTTON + STRIP_GAP), 0)
      button.icon:SetShown(page.trash == true)
      button:SetText(page.trash and "" or tostring(bossNo))
      button.check:SetShown(killed)
      button:SetAlpha(killed and 0.55 or 1)
      button:SetPrimary(index == pageIndex)
    end
  end
  for index = #pages + 1, #stripButtons do stripButtons[index]:Hide() end
  prevButton:SetEnabled(pageIndex > 1)
  nextButton:SetEnabled(pageIndex < #pages)
end

-- Seitenname: Klick öffnet die Liste aller Seiten
local pageButton = CreateFrame("Button", nil, head)
pageButton:SetPoint("TOPLEFT", head.frame, "TOPRIGHT", GAP, 0)
pageButton:SetPoint("RIGHT", nextButton, "LEFT", -GAP, 0)
pageButton:SetHeight(HEAD_PORTRAIT / 3)
local pageTitle = pageButton:CreateFontString(nil, "OVERLAY", Theme.Font("heading"))
pageTitle:SetPoint("LEFT")
pageTitle:SetPoint("RIGHT")
pageTitle:SetJustifyH("LEFT")
pageTitle:SetWordWrap(false)  -- lange Seitentitel enden mit "..."
pageTitle:SetTextColor(Theme.RGB("gold"))
pageButton:SetScript("OnClick", function(self)
  local entries = {}
  for index, page in ipairs(pages) do
    local unit = page.units[1]
    local text = page.title
    if unit and unit.killed then text = text .. "  " .. Theme.Hex("note") .. L.DUNGEON_GUIDE_KILLED .. "|r" end
    entries[index] = { key = index, text = text }
  end
  ns.Dropdown.Open(self, { entries = entries, current = pageIndex,
    onPick = function(index) DungeonGuideWindow.ShowPage(index) end })
end)
pageButton:HookScript("OnEnter", function() pageTitle:SetTextColor(Theme.RGB("goldHover")) end)
pageButton:HookScript("OnLeave", function() pageTitle:SetTextColor(Theme.RGB("gold")) end)
Widgets.AttachTooltip(pageButton, function() return L.DUNGEON_GUIDE_PAGES end, function() return L.DUNGEON_GUIDE_PAGES_TIP end)

local subline = head:CreateFontString(nil, "OVERLAY", Theme.Font("small"))
subline:SetPoint("TOPLEFT", pageButton, "BOTTOMLEFT", 0, -LINE_GAP)
strip:SetPoint("TOPLEFT", subline, "BOTTOMLEFT", 0, -LINE_GAP)
strip:SetPoint("RIGHT", nextButton, "LEFT", -GAP, 0)
subline:SetJustifyH("LEFT")
subline:SetTextColor(Theme.RGB("textSecondary"))
local killedBadge = head:CreateFontString(nil, "OVERLAY", Theme.Font("small"))
killedBadge:SetPoint("LEFT", subline, "RIGHT", GAP, 0)
killedBadge:SetTextColor(Theme.RGB("good"))

-- Levelbereich der Gegner einer Seite (nil ohne bekannte Level)
local function levelRange(units)
  local low, high
  for _, unit in ipairs(units) do
    if unit.level then
      low = math.min(low or unit.level, unit.level)
      high = math.max(high or unit.level, unit.level)
    end
  end
  if not low then return nil end
  return low == high and string.format(L.DUNGEON_GUIDE_LEVEL, low) or string.format(L.INSTANCE_LEVELS, low, high)
end

local function fillHead(page)
  local unit = page.units[1]
  head.frame:SetBackdropBorderColor(Theme.RGB("gold"))  -- hier statt beim Anlegen: folgt dem Theme
  CreatureModel.Set(head.portrait, not page.trash and unit and unit.npcID or nil)
  Widgets.SetTextIfChanged(pageTitle, page.title)
  local bossNo, bossCount = 0, 0
  for index, other in ipairs(pages) do
    if not other.trash then
      bossCount = bossCount + 1
      if index <= pageIndex then bossNo = bossCount end
    end
  end
  local parts = {}
  if page.trash then
    parts[1] = L.DUNGEON_GUIDE_TRASH_SUB
  else
    parts[1] = string.format(L.DUNGEON_GUIDE_BOSS_OF, bossNo, bossCount)
  end
  parts[#parts + 1] = levelRange(page.units)
  local boss = not page.trash and unit and unit.npcID and ns.BossKills.EncounterOfNpc(unit.npcID)
  local defeated = boss and ns.BossKills.Count(boss) or 0
  if defeated > 0 then parts[#parts + 1] = string.format(L.DUNGEON_GUIDE_BOSS_KILLS, ns.Format.Number(defeated)) end
  Widgets.SetTextIfChanged(subline, table.concat(parts, "  ·  "))
  local killed = not page.trash and unit and unit.killed
  killedBadge:SetShown(killed == true)
  Widgets.SetTextIfChanged(killedBadge, L.DUNGEON_GUIDE_KILLED)
  -- Dungeonbild als abgedunkelter Grund, falls es eins gibt
  local art = ns.DungeonArt.ForMap(shownMapID, WIDTH, HEAD_HEIGHT)
  head.art:SetShown(art ~= nil)
  if art then
    head.art:SetTexture(art.texture)
    head.art:SetTexCoord(art.left, art.right, art.top, art.bottom)
  end
end

---------------------------------------------------------------------------
-- Rollenfilter
---------------------------------------------------------------------------
local chips = CreateFrame("Frame", nil, body)
chips:SetPoint("TOPLEFT", head, "BOTTOMLEFT", PADDING, 0)
chips:SetPoint("TOPRIGHT", head, "BOTTOMRIGHT", -PADDING, 0)
chips:SetHeight(FILTER_HEIGHT)

-- Teilen: Mechaniken der Seite in den Gruppenchat (nicht in der Beispielseite des Edit-Modus)
local share = Widgets.CreateButton(chips, 1, CHIP_HEIGHT, function()
  ns.GuideShare.SharePage(pages[pageIndex].units)
end)
share:SetPoint("RIGHT")
share:Hide()  -- erst mit einer Seite, die Mechaniken zum Teilen hat
Widgets.AttachTooltip(share, function() return L.GUIDE_SHARE end, function() return L.DUNGEON_GUIDE_SHARE_TIP end)

local function layoutShare(page)
  local canShare = not editing and ns.GuideShare.PageMessages(page.units) ~= nil
  if canShare then  -- Text erst jetzt: der Knopf bleibt vor der ersten Seite namenlos
    share:SetText(L.GUIDE_SHARE)
    share:SetWidth(share:GetTextWidth() + CHIP_PADDING)
  end
  share:SetShown(canShare)
end

-- Gewählter Filter: Einstellung, bei "auto" die eigene Gruppenrolle (ohne Rolle: alle)
local function activeRole()
  local choice = ns.db.dungeonGuideRole
  if choice == "auto" or not choice then
    local own = ns.GroupRole.Role()
    return own == "TANK" and "tank" or own == "HEALER" and "healer" or own == "DAMAGER" and "damage" or "all"
  end
  return choice
end

local function passesRole(kind, role)
  local needed = MechanicTips.ROLE[kind]
  return role == "all" or needed == nil or needed == role
end

local chipButtons = {}
for index, role in ipairs(ROLES) do
  local chip = Widgets.CreateButton(chips, 1, CHIP_HEIGHT, function()
    ns.Set("dungeonGuideRole", role)
    DungeonGuideWindow.ShowPage(pageIndex)
  end)
  chip.role = role
  Widgets.AttachTooltip(chip, function() return L["DUNGEON_GUIDE_ROLE_" .. role:upper()] end,
    function() return L.DUNGEON_GUIDE_ROLE_TIP end)
  chipButtons[index] = chip
end

local function layoutChips()
  local role, x = activeRole(), 0
  for _, chip in ipairs(chipButtons) do
    chip:SetText(string.format("%s %d", L["DUNGEON_GUIDE_ROLE_" .. chip.role:upper()], roleCounts[chip.role] or 0))
    chip:SetWidth(chip:GetTextWidth() + CHIP_PADDING)
    chip:ClearAllPoints()
    chip:SetPoint("LEFT", x, 0)
    chip:SetPrimary(chip.role == role)
    x = x + chip:GetWidth() - 1  -- Segmente teilen sich den Rand
  end
end

---------------------------------------------------------------------------
-- Mechanikliste
---------------------------------------------------------------------------
local area = Widgets.CreateScrollArea(body, { step = SCROLL_STEP, keepInRange = true })
area:SetPoint("TOPLEFT", chips, "BOTTOMLEFT", 0, 0)
area:SetPoint("BOTTOMRIGHT", -PADDING, PADDING)
local content = CreateFrame("Frame", nil, area)
content:SetSize(BODY_WIDTH, 1)
area:SetScrollChild(content)

-- Gruppenkopf: Farbleiste, Typname und Anzahl (die Farbe trägt nie allein: der Typname steht als Text)
local function getGroupHead(index)
  if groupHeads[index] then return groupHeads[index] end
  local group = CreateFrame("Frame", nil, content)
  group:SetSize(LIST_WIDTH, GROUP_HEIGHT)
  group.bar = group:CreateTexture(nil, "ARTWORK")
  group.bar:SetTexture(WHITE)
  group.bar:SetPoint("TOPLEFT")
  group.bar:SetPoint("BOTTOMLEFT")
  group.bar:SetWidth(GROUP_BAR)
  group.name = group:CreateFontString(nil, "OVERLAY", Theme.Font("label"))
  group.name:SetPoint("LEFT", GAP, 0)
  group.count = group:CreateFontString(nil, "OVERLAY", Theme.Font("small"))
  group.count:SetPoint("LEFT", group.name, "RIGHT", GAP, 0)
  group.count:SetTextColor(Theme.RGB("muted"))
  groupHeads[index] = group
  return group
end

local function getRow(index)
  if rows[index] then return rows[index] end
  local row = CreateFrame("Frame", nil, content)
  row:SetWidth(LIST_WIDTH)
  row:EnableMouse(true)
  Widgets.EnableItemLinks(row)  -- Zaubernamen: Tooltip beim Überfahren, Shift-Klick
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(ROW_ICON, ROW_ICON)
  row.icon:SetPoint("TOPLEFT", GAP, -LINE_GAP)
  row.name = row:CreateFontString(nil, "OVERLAY", Theme.Font("bodyLarge"))
  row.name:SetPoint("TOPLEFT", TIP_X + GAP, -LINE_GAP)
  row.name:SetPoint("RIGHT", 0, 0)
  row.name:SetJustifyH("LEFT")
  row.name:SetWordWrap(false)
  row.tip = row:CreateFontString(nil, "OVERLAY", Theme.Font("bodyLarge"))
  row.tip:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -LINE_GAP)
  row.tip:SetWidth(LIST_WIDTH - TIP_X - GAP)
  row.tip:SetJustifyH("LEFT")
  row.tip:SetJustifyV("TOP")
  row.tip:SetTextColor(Theme.RGB("textSecondary"))
  rows[index] = row
  return row
end

local emptyNote = content:CreateFontString(nil, "OVERLAY", Theme.Font("bodyLarge"))
emptyNote:SetPoint("TOPLEFT", 0, -GAP)
emptyNote:SetWidth(LIST_WIDTH)
emptyNote:SetJustifyH("LEFT")
emptyNote:SetTextColor(Theme.RGB("muted"))
local unverifiedNote = content:CreateFontString(nil, "OVERLAY", Theme.Font("note"))
unverifiedNote:SetJustifyH("LEFT")
unverifiedNote:SetWidth(LIST_WIDTH)
unverifiedNote:SetTextColor(Theme.RGB("muted"))

-- Feste Texte nach dem Login und bei jedem Sprachwechsel (beim Laden gilt noch die Client-Sprache)
ns.RegisterApply(function()
  unverifiedNote:SetText(L.FOREVER_UNVERIFIED)
end)

-- Alle Mechaniken der Seite (bei Trash mit Gegnername), stabil nach Typreihenfolge sortiert
local function collectEntries(page)
  local order = {}
  for position, kind in ipairs(MechanicTips.ORDER) do order[kind] = position end
  local entries = {}
  for _, unit in ipairs(page.units) do
    for _, mechanic in ipairs(unit.mechanics or {}) do
      local kind, spellID, icon, text, unverified = MechanicTips.Parts(mechanic)
      entries[#entries + 1] = { kind = kind, spellID = spellID, icon = icon, text = text, unverified = unverified,
        enemy = page.trash and unit.name or nil, order = order[kind] or #MechanicTips.ORDER + 1, index = #entries }
    end
  end
  table.sort(entries, function(a, b)
    if a.order ~= b.order then return a.order < b.order end
    return a.index < b.index
  end)
  return entries
end

-- Die ersten count Mechaniken einer Seite für die Rolle des Filters (Hinweisleiste im Kampf, UI/DungeonCombatHints.lua)
function DungeonGuideWindow.TopEntries(page, count)
  local role, top = activeRole(), {}
  for _, entry in ipairs(collectEntries(page)) do
    if passesRole(entry.kind, role) then top[#top + 1] = entry end
    if #top == count then break end
  end
  return top
end

local function spellName(entry)
  if entry.spellID > 0 then
    local name = C_Spell.GetSpellName(entry.spellID)
    if type(name) == "string" and not ns.IsSecret(name) and name ~= "" then
      return string.format("%s|Hspell:%d|h%s|h|r", Theme.Hex("gold"), entry.spellID, name)
    end
  end
  local marked = entry.text:match("%*%*(.-)%*%*")
  return marked and Theme.Hex("gold") .. marked .. "|r" or Theme.Hex("gold") .. L["MECHANIC_" .. entry.kind:upper()] .. "|r"
end

-- Zeile füllen und ihre Höhe zurückgeben; der Typ steht im Gruppenkopf (row.kindName für Tests)
local function fillRow(row, entry)
  row.icon:SetTexture(entry.icon)
  row.kindName = L["MECHANIC_" .. entry.kind:upper()]
  local name = spellName(entry)
  if entry.enemy then name = name .. "  " .. Theme.Hex("note") .. entry.enemy .. "|r" end
  row.name:SetText(name)
  local tip = ns.Format.Highlight(entry.text)
  if entry.unverified then tip = tip .. " " .. ns.UnverifiedHint.Mark() end
  row.tip:SetText(tip)
  local height = math.max(ROW_ICON + LINE_GAP, LINE_GAP + row.name:GetStringHeight() + LINE_GAP + row.tip:GetStringHeight()) + LINE_GAP
  row:SetHeight(height)
  return height
end

local function layoutList(page)
  local entries = collectEntries(page)
  local role = activeRole()
  roleCounts = { all = #entries, tank = 0, healer = 0, damage = 0 }
  for _, entry in ipairs(entries) do
    for _, other in ipairs(ROLES) do
      if other ~= "all" and passesRole(entry.kind, other) then roleCounts[other] = roleCounts[other] + 1 end
    end
  end
  layoutChips()
  local y, shown, groups, anyUnverified, lastKind = 0, 0, 0, false, nil
  local current
  for _, entry in ipairs(entries) do
    if passesRole(entry.kind, role) then
      if entry.kind ~= lastKind then  -- neue Gruppe: Kopf mit Typfarbe, Name und Anzahl
        lastKind = entry.kind
        groups = groups + 1
        if groups > 1 then y = y + GAP end
        current = getGroupHead(groups)
        local color = MechanicTips.COLORS[entry.kind] or Theme.COLORS.textSecondary
        current.bar:SetVertexColor(color[1], color[2], color[3])
        current.name:SetText(L["MECHANIC_" .. entry.kind:upper()])
        current.name:SetTextColor(color[1], color[2], color[3])
        current.total = 0
        current:ClearAllPoints()
        current:SetPoint("TOPLEFT", 0, -y)
        current:Show()
        y = y + GROUP_HEIGHT + LINE_GAP
      end
      current.total = current.total + 1
      current.count:SetText(tostring(current.total))
      shown = shown + 1
      local row = getRow(shown)
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", 0, -y)
      y = y + fillRow(row, entry)
      row:Show()
      anyUnverified = anyUnverified or entry.unverified
    end
  end
  for index = shown + 1, #rows do rows[index]:Hide() end
  for index = groups + 1, #groupHeads do groupHeads[index]:Hide() end
  emptyNote:SetShown(shown == 0)
  if shown == 0 then emptyNote:SetText(#entries == 0 and L.DUNGEON_GUIDE_EMPTY or L.DUNGEON_GUIDE_ROLE_EMPTY) end
  if shown == 0 then y = emptyNote:GetStringHeight() end
  unverifiedNote:ClearAllPoints()
  unverifiedNote:SetPoint("TOPLEFT", 0, -y - GAP)
  unverifiedNote:SetShown(anyUnverified)
  if anyUnverified then y = y + GAP + unverifiedNote:GetStringHeight() end
  content:SetHeight(math.max(1, y))
  area:SetVerticalScroll(0)
end

function DungeonGuideWindow.ShowPage(index)
  if #pages == 0 then return end
  pageIndex = math.max(1, math.min(#pages, index))
  local page = pages[pageIndex]
  layoutStrip()
  fillHead(page)
  layoutShare(page)
  layoutList(page)
end

-- Erste Seite mit Infos: Trash, wenn es dazu Daten gibt, sonst der erste noch lebende Boss mit Mechaniken
local function startPage()
  for index, page in ipairs(pages) do
    local unit = page.units[1]
    if unit and unit.mechanics and not unit.killed then return index end
  end
  return 1
end

-- Kampf: Fenster auf den Kopf zusammenklappen und danach wieder aufklappen (nur, was offen war)
local function setCollapsed(on)
  if collapsed == on then return end
  collapsed = on
  body:SetShown(not on)
  panel:SetHeight(on and TITLE_HEIGHT or HEIGHT)
end

local function hide()
  editing = false
  setCollapsed(false)
  panel:Hide()
end
DungeonGuideWindow.Hide = hide

-- key = Eintrag der Auswahlliste (DungeonGuide.Dungeons; Flügel "Karte:Flügel"), sonst die Karten-ID
function DungeonGuideWindow.Show(name, newPages, mapID, key)
  pages, instanceName, shownMapID, shownKey = newPages, name, mapID, key or mapID
  stripFirst = 1
  header:SetTitle(name ~= "" and string.format(L.DUNGEON_GUIDE_TITLE_FOR, name) or L.DUNGEON_GUIDE_TITLE)
  DungeonGuideWindow.ShowPage(startPage())
  panel:Show()
end

ns.RegisterEvent("PLAYER_REGEN_DISABLED", function()
  if panel:IsShown() and not editing then setCollapsed(true) end
end)
ns.RegisterEvent("PLAYER_REGEN_ENABLED", function() setCollapsed(false) end)

-- Knopf des Seitennamens, öffnet die Seitenliste (für Tests)
function DungeonGuideWindow.PageButton()
  return pageButton
end

-- Menüknopf "…" im Fensterkopf (für Tests)
function DungeonGuideWindow.MenuButton()
  return menuButton
end

-- Seitenknöpfe der Bossleiste, ein Knopf je Seite; nur die im Fenster sichtbaren sind gezeigt (für Tests)
function DungeonGuideWindow.StripButtons()
  return stripButtons
end

-- Gezeigte Zeilen der Mechanikliste in Reihenfolge (für Tests)
function DungeonGuideWindow.Rows()
  local shown = {}
  for _, row in ipairs(rows) do
    if row:IsShown() then shown[#shown + 1] = row end
  end
  return shown
end

-- Eingeklappt im Kampf (für Tests)
function DungeonGuideWindow.IsCollapsed()
  return collapsed
end

function DungeonGuideWindow.IsShown()
  return panel:IsShown()
end

-- Gezeigte Seite und alle Seiten (für Tests)
function DungeonGuideWindow.Current()
  return pageIndex, pages, instanceName, shownMapID
end

-- Edit-Modus: Beispielseite bleibt stehen, bis der Modus endet
local function setEditing(enabled)
  if enabled then
    DungeonGuideWindow.Show(L.EDIT_FRAME_DUNGEON_GUIDE, {
      { title = L.DUNGEON_GUIDE_TRASH, trash = true, units = { { name = L.DUNGEON_GUIDE_SAMPLE_NPC } } },
    })
    editing = true
  elseif editing then
    hide()
  end
end

ns.Frames.Register({
  id = "dungeonGuide", frame = panel, label = "EDIT_FRAME_DUNGEON_GUIDE", default = DEFAULT_POSITION,
  settingsPage = SETTINGS_PAGE, preview = setEditing, dragWhenUnlocked = true,
  available = function() return ns.DungeonGuide.IsAvailable() end,
})
