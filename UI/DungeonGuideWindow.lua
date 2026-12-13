-- Fenster des Dungeon Guides (Inhalt aus Assist/DungeonGuide.lua): Kopf mit Instanzname (der Titel ist selbst die
-- Dungeon-Auswahl), Blätterzeile (zurück, "Seitentitel  2/6" = Klick öffnet die Seitenliste mit besiegten Bossen,
-- "Seite teilen", vor), darunter die Seite mit Bildlauf: je Gegner ein Block aus Porträt (Lib/CreatureModel.lua,
-- live gezeichnete Kreatur im Rahmen, ohne NPC-ID der Totenkopf), Name, Level/besiegt und den Mechanik-Zeilen mit Zaubersymbol
-- (MechanicTips.Lines, Zaubernamen als Links mit Tooltip). Boss-Seiten haben ein großes Porträt, die Trash-Seite ein
-- kleines je Gegner. Beim Überfahren eines Blocks erscheint rechts neben dem Namen der Knopf "Teilen"
-- (Assist/GuideShare.lua: Mechaniken in den Gruppenchat), "Seite teilen" in der Blätterzeile sendet alle Gegner der Seite.
-- Fuß: Haken "Nicht mehr automatisch anzeigen" (Einstellung dungeonGuideAuto).
-- Das Dungeonbild (Banner) steht nur auf der ersten Seite und nimmt Platz vom Bildlauf; die Fensterhöhe bleibt fest.
-- Im Kampf klappt das Fenster auf den Kopf zusammen und danach wieder auf (eigener Rahmen, kein geschützter).
-- Position über Lib/Frames.lua (Edit-Modus mit Beispielseite, ziehbar solange nicht gesperrt).
--   DungeonGuideWindow.Show(instanceName, pages, mapID), pages wie DungeonGuide.Pages; ein Klick auf den Titel wählt über
--   eine Auswahlliste (ns.Dropdown, mapID vorausgewählt) jeden Dungeon (DungeonGuide.Dungeons, nach Level sortiert)
local _, ns = ...
local L = ns.L
local Widgets = ns.Widgets
local Theme = ns.Theme
local CreatureModel = ns.CreatureModel

local DungeonGuideWindow = {}
ns.DungeonGuideWindow = DungeonGuideWindow

-- Rechts am Rand: links liegen die Gruppenrahmen, oben die Minimap
local DEFAULT_POSITION = { "RIGHT", "RIGHT", -40, -40 }
local WIDTH = 440
local HEIGHT = 520
local BANNER_HEIGHT = 48  -- Dungeonbild (Assist/DungeonArt.lua), nur auf der ersten Seite, ohne Bild 0
local PADDING = Widgets.CARD_PADDING
local TITLE_HEIGHT = Widgets.HEADER_HEIGHT
local NAV_HEIGHT = Widgets.ROW_COMPACT
local PICK_HEIGHT = 24  -- Höhe der Titel-Klickfläche
local NAV_BUTTON_WIDTH = 28
local FOOTER_HEIGHT = Widgets.ROW_COMPACT
local BOSS_PORTRAIT = 96
local TRASH_PORTRAIT = 48
local SHARE_HEIGHT = 24
local PAGE_SHARE_HEIGHT = 22
local SHARE_PADDING = Widgets.BUTTON_TEXT_PADDING  -- Breite des Teilen-Knopfs = Text + das
local PORTRAIT_GAP = Widgets.SECTION_GAP
local PORTRAIT_BORDER = 4  -- Rahmen ragt so weit über das Porträt hinaus
local BLOCK_GAP = Widgets.SECTION_GAP  -- zwischen Boss- und Trash-Blöcken
local LINE_GAP = Widgets.LINE_GAP
local SCROLL_STEP = 40
local BACKGROUND_ALPHA = 0.94
local ICON = "Interface\\Icons\\INV_Misc_ScrollUnrolled01"
local BODY_WIDTH = WIDTH - 2 * PADDING

local pages, pageIndex, instanceName, shownMapID = {}, 1, "", nil
local editing = false
local collapsed = false  -- im Kampf auf den Kopf zusammengeklappt

local panel = Widgets.CreatePanel(ns.GlobalName("DungeonGuide"), BACKGROUND_ALPHA)
panel:SetSize(WIDTH, HEIGHT)
panel:Hide()
table.insert(UISpecialFrames, ns.GlobalName("DungeonGuide"))  -- mit ESC schließen
local header = Widgets.CreateWindowHeader(panel, "", { onClose = function() DungeonGuideWindow.Hide() end })
header:SetIcon(ICON)
-- Feste Fensterbreite (Seiteninhalt): lange Instanznamen (fr/es) enden mit "..." vor dem Schließen-Knopf
header.title:SetPoint("RIGHT", header.actions, "LEFT", -PADDING, 0)
header.title:SetJustifyH("LEFT")
header.title:SetWordWrap(false)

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
    entries[#entries + 1] = { key = dungeon.mapID, text = text }
  end
  ns.Dropdown.Open(self, { entries = entries, current = shownMapID,
    onPick = function(mapID) ns.DungeonGuide.ShowMap(mapID) end })
end)
pick:HookScript("OnEnter", function() header.title:SetTextColor(Theme.RGB("gold")) end)
pick:HookScript("OnLeave", function() header.title:SetTextColor(Theme.RGB("text")) end)
Widgets.AttachTooltip(pick, function() return L.DUNGEON_GUIDE_PICK end, function() return L.DUNGEON_GUIDE_PICK_TIP end)

-- Dungeonbild unter der Blätterzeile; ohne Bild oder auf Folgeseiten flach (Höhe fast 0), die Seite rückt nach oben
local banner = CreateFrame("Frame", nil, body)
banner.image = banner:CreateTexture(nil, "ARTWORK")
banner.image:SetAllPoints()
local NO_BANNER = 0.001

local function showBanner(mapID, firstPage)
  local art = firstPage and ns.DungeonArt.ForMap(mapID, BODY_WIDTH, BANNER_HEIGHT)
  banner:SetHeight(art and BANNER_HEIGHT or NO_BANNER)
  banner.image:SetShown(art ~= nil)
  if art then
    banner.image:SetTexture(art.texture)
    banner.image:SetTexCoord(art.left, art.right, art.top, art.bottom)
  end
end

-- Blätterzeile
local nav = CreateFrame("Frame", nil, body)
nav:SetPoint("TOPLEFT", PADDING, -LINE_GAP)
nav:SetPoint("TOPRIGHT", -PADDING, -LINE_GAP)
nav:SetHeight(NAV_HEIGHT)
banner:SetPoint("TOPLEFT", nav, "BOTTOMLEFT", 0, -LINE_GAP)
banner:SetPoint("TOPRIGHT", nav, "BOTTOMRIGHT", 0, -LINE_GAP)
local function turn(delta)
  DungeonGuideWindow.ShowPage(pageIndex + delta)
end
local prevButton = Widgets.CreateButton(nav, NAV_BUTTON_WIDTH, NAV_HEIGHT, function() turn(-1) end)
prevButton:SetPoint("LEFT")
prevButton:SetText("<")
local nextButton = Widgets.CreateButton(nav, NAV_BUTTON_WIDTH, NAV_HEIGHT, function() turn(1) end)
nextButton:SetPoint("RIGHT")
nextButton:SetText(">")
-- Seite teilen: alle Gegner der Seite mit Mechaniken (nicht in der Beispielseite des Edit-Modus)
local pageShare = Widgets.CreateButton(nav, 1, PAGE_SHARE_HEIGHT, function()
  ns.GuideShare.SharePage(pages[pageIndex].units)
end)
pageShare:SetPoint("RIGHT", nextButton, "LEFT", -PADDING / 2, 0)
Widgets.AttachTooltip(pageShare, function() return L.GUIDE_SHARE_PAGE end, function() return L.GUIDE_SHARE_PAGE_TIP end)
-- Seitentitel: Klick öffnet die Liste aller Seiten
local pageButton = CreateFrame("Button", nil, nav)
pageButton:SetPoint("LEFT", prevButton, "RIGHT", PADDING / 2, 0)
pageButton:SetPoint("RIGHT", pageShare, "LEFT", -PADDING / 2, 0)
pageButton:SetHeight(NAV_HEIGHT)
local pageTitle = pageButton:CreateFontString(nil, "OVERLAY", Theme.Font("title"))
pageTitle:SetPoint("LEFT")
pageTitle:SetPoint("RIGHT")
pageTitle:SetJustifyH("LEFT")
pageTitle:SetWordWrap(false)  -- lange Seitentitel enden mit "..." statt in die Seite umzubrechen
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
pageButton:HookScript("OnEnter", function() pageTitle:SetTextColor(Theme.RGB("gold")) end)
pageButton:HookScript("OnLeave", function() pageTitle:SetTextColor(Theme.RGB("text")) end)
Widgets.AttachTooltip(pageButton, function() return L.DUNGEON_GUIDE_PAGES end, function() return L.DUNGEON_GUIDE_PAGES_TIP end)
Widgets.AttachTooltip(prevButton, function() return L.DUNGEON_GUIDE_PREV end)
Widgets.AttachTooltip(nextButton, function() return L.DUNGEON_GUIDE_NEXT end)

-- Fuß: automatisch anzeigen aus/an (der Befehl /lt guide steht im Tooltip)
local hideCheck = Widgets.CreateCheckbox(body, function(checked) ns.Set("dungeonGuideAuto", not checked) end)
-- Die Checkbox-Vorlage hat einen durchsichtigen Rand: so weit nach außen, dass das Kästchen bündig steht
hideCheck:SetPoint("BOTTOMLEFT", PADDING - LINE_GAP, PADDING - Widgets.GROUP_GAP)
Widgets.AttachTooltip(hideCheck, function() return L.DUNGEON_GUIDE_DONT_SHOW end,
  function() return L.DUNGEON_GUIDE_DONT_SHOW_TIP end)

-- Seite mit Bildlauf
local area = Widgets.CreateScrollArea(body, { step = SCROLL_STEP, keepInRange = true })
area:SetPoint("TOPLEFT", banner, "BOTTOMLEFT", 0, -PADDING / 2)
area:SetPoint("BOTTOMRIGHT", -PADDING, FOOTER_HEIGHT + PADDING)
local content = CreateFrame("Frame", nil, area)
content:SetSize(BODY_WIDTH, 1)
area:SetScrollChild(content)

local blocks = {}
local function getBlock(index)
  if blocks[index] then return blocks[index] end
  local block = CreateFrame("Frame", nil, content)
  block:SetWidth(BODY_WIDTH)
  block.portrait = CreatureModel.Create(block, TRASH_PORTRAIT)
  block.portrait:SetPoint("TOPLEFT", PORTRAIT_BORDER, -PORTRAIT_BORDER)
  block.frame = CreateFrame("Frame", nil, block, "BackdropTemplate")
  block.frame:SetPoint("TOPLEFT", block.portrait, -PORTRAIT_BORDER, PORTRAIT_BORDER)
  block.frame:SetPoint("BOTTOMRIGHT", block.portrait, PORTRAIT_BORDER, -PORTRAIT_BORDER)
  block.frame:SetBackdrop({ edgeFile = Theme.TOOLTIP_BACKDROP.edgeFile, edgeSize = Theme.TOOLTIP_BACKDROP.edgeSize })
  block.name = block:CreateFontString(nil, "OVERLAY", Theme.Font("heading"))
  block.name:SetJustifyH("LEFT")
  block.detail = block:CreateFontString(nil, "OVERLAY", Theme.Font("bodyLarge"))
  block.detail:SetJustifyH("LEFT")
  block.detail:SetTextColor(Theme.RGB("note"))
  block.text = block:CreateFontString(nil, "OVERLAY", Theme.Font("bodyLarge"))
  block.text:SetJustifyH("LEFT")
  block.text:SetJustifyV("TOP")
  block.text:SetSpacing(LINE_GAP)
  block:EnableMouse(true)  -- OnEnter/OnLeave für den Teilen-Knopf
  Widgets.EnableItemLinks(block)  -- Zaubernamen in den Mechanik-Zeilen: Tooltip beim Überfahren, Shift-Klick
  -- Teilen: Mechaniken dieses Gegners in den Gruppenchat (Assist/GuideShare.lua)
  block.share = Widgets.CreateButton(block, 1, SHARE_HEIGHT, function() ns.GuideShare.Share(block.unit) end)
  block.share:SetPoint("TOPRIGHT")
  block.share:Hide()  -- erst beim Überfahren des Blocks
  local function hideShare() if not block:IsMouseOver() then block.share:Hide() end end
  block:HookScript("OnEnter", function() if block.canShare then block.share:Show() end end)
  block:HookScript("OnLeave", hideShare)
  block.share:HookScript("OnLeave", hideShare)
  Widgets.AttachTooltip(block.share, function() return L.GUIDE_SHARE end, function() return L.GUIDE_SHARE_TIP end)
  blocks[index] = block
  return block
end

-- Text eines Gegners: Mechanik-Zeilen (alle), ohne Mechaniken "keine Infos"; dazu ob eine Zeile unbestätigt ist
local function unitText(unit)
  if not unit.mechanics then return Theme.Hex("muted") .. L.DUNGEON_GUIDE_NO_INFO .. "|r", false end
  local lines, unverified = ns.MechanicTips.Lines(unit.mechanics, nil, true)
  return table.concat(lines, "\n"), unverified
end

local function unitDetail(unit)
  local parts = {}
  if unit.level then parts[#parts + 1] = string.format(L.DUNGEON_GUIDE_LEVEL, unit.level) end
  if unit.killed then parts[#parts + 1] = L.DUNGEON_GUIDE_KILLED end
  return table.concat(parts, "  ·  ")
end

-- Block füllen und seine Höhe zurückgeben
local function fillBlock(block, unit, portraitSize)
  block.portrait:SetSize(portraitSize, portraitSize)
  block.frame:SetBackdropBorderColor(Theme.RGB("border"))  -- hier statt beim Anlegen: folgt dem Theme
  CreatureModel.Set(block.portrait, unit.npcID)
  local framedSize = portraitSize + 2 * PORTRAIT_BORDER
  local textX = framedSize + PORTRAIT_GAP
  local textWidth = BODY_WIDTH - textX
  -- Teilen nur mit Mechaniken und nicht in der Beispielseite des Edit-Modus; der Name endet vor dem Knopf
  block.unit = unit
  local canShare = not editing and ns.GuideShare.Messages(unit) ~= nil
  block.canShare = canShare
  block.share:SetText(L.GUIDE_SHARE)
  block.share:SetWidth(block.share:GetTextWidth() + SHARE_PADDING)
  if not canShare then block.share:Hide() end
  block.name:ClearAllPoints()
  block.name:SetPoint("TOPLEFT", textX, 0)
  block.name:SetWidth(canShare and textWidth - block.share:GetWidth() - LINE_GAP or textWidth)
  block.name:SetText(unit.name or "")
  local detail = unitDetail(unit)
  block.detail:ClearAllPoints()
  block.detail:SetPoint("TOPLEFT", block.name, "BOTTOMLEFT", 0, -LINE_GAP)
  block.detail:SetText(detail)
  block.detail:SetShown(detail ~= "")
  local text, unverified = unitText(unit)
  block.text:ClearAllPoints()
  block.text:SetPoint("TOPLEFT", detail ~= "" and block.detail or block.name, "BOTTOMLEFT", 0, -LINE_GAP)
  block.text:SetWidth(textWidth)
  block.text:SetText(text)
  local textHeight = block.name:GetStringHeight() + LINE_GAP + block.text:GetStringHeight()
  if detail ~= "" then textHeight = textHeight + block.detail:GetStringHeight() + LINE_GAP end
  local height = math.max(framedSize, textHeight)
  block:SetHeight(height)
  block:Show()
  return height, unverified
end

local unverifiedNote = content:CreateFontString(nil, "OVERLAY", Theme.Font("note"))
unverifiedNote:SetJustifyH("LEFT")
unverifiedNote:SetWidth(BODY_WIDTH)
unverifiedNote:SetTextColor(Theme.RGB("muted"))
-- Feste Texte nach dem Login und bei jedem Sprachwechsel (beim Laden gilt noch die Client-Sprache)
ns.RegisterApply(function()
  hideCheck.label:SetText(L.DUNGEON_GUIDE_DONT_SHOW)
  pageShare:SetText(L.GUIDE_SHARE_PAGE)
  pageShare:SetWidth(pageShare:GetTextWidth() + SHARE_PADDING)
  unverifiedNote:SetText(L.FOREVER_UNVERIFIED)
end)

local function layoutPage(page)
  local units = page.units
  local portraitSize = page.trash and TRASH_PORTRAIT or BOSS_PORTRAIT
  local y, anyUnverified = 0, false
  if #units == 0 then units = { { name = page.title } } end  -- Trash ohne Daten: Hinweis "keine Infos"
  for index, unit in ipairs(units) do
    local block = getBlock(index)
    block:ClearAllPoints()
    block:SetPoint("TOPLEFT", 0, -y)
    local height, unverified = fillBlock(block, unit, portraitSize)
    anyUnverified = anyUnverified or unverified
    y = y + height + BLOCK_GAP
  end
  for index = #units + 1, #blocks do blocks[index]:Hide() end
  unverifiedNote:ClearAllPoints()
  unverifiedNote:SetPoint("TOPLEFT", 0, -y)
  unverifiedNote:SetShown(anyUnverified)
  if anyUnverified then y = y + unverifiedNote:GetStringHeight() end
  content:SetHeight(math.max(1, y))
  area:SetVerticalScroll(0)
end

function DungeonGuideWindow.ShowPage(index)
  if #pages == 0 then return end
  pageIndex = math.max(1, math.min(#pages, index))
  local page = pages[pageIndex]
  pageTitle:SetText(string.format("%s  %s", page.title, Theme.Hex("note") .. pageIndex .. "/" .. #pages .. "|r"))
  showBanner(shownMapID, pageIndex == 1)
  pageShare:SetShown(not editing and ns.GuideShare.PageMessages(page.units) ~= nil)
  prevButton:SetEnabled(pageIndex > 1)
  nextButton:SetEnabled(pageIndex < #pages)
  layoutPage(page)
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

function DungeonGuideWindow.Show(name, newPages, mapID)
  pages, instanceName, shownMapID = newPages, name, mapID
  header:SetTitle(name ~= "" and string.format(L.DUNGEON_GUIDE_TITLE_FOR, name) or L.DUNGEON_GUIDE_TITLE)
  hideCheck:SetChecked(not ns.db.dungeonGuideAuto)
  DungeonGuideWindow.ShowPage(startPage())
  panel:Show()
end

ns.RegisterEvent("PLAYER_REGEN_DISABLED", function()
  if panel:IsShown() and not editing then setCollapsed(true) end
end)
ns.RegisterEvent("PLAYER_REGEN_ENABLED", function() setCollapsed(false) end)

-- Seitentitel-Knopf (für Tests)
function DungeonGuideWindow.PageButton()
  return pageButton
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
  settingsPage = "OPTIONS_PAGE_DUNGEON_GUIDE", preview = setEditing, dragWhenUnlocked = true,
  available = function() return ns.DungeonGuide.IsAvailable() end,
})
