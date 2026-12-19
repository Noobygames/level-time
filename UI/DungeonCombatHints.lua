-- Hinweisleiste im Kampf (LT-802, Klickdummy DungeonGuideV2): im Kampf in einem Dungeon klappt das Guide-Fenster zusammen
-- (UI/DungeonGuideWindow.lua), diese schmale Leiste (320 breit, dichtes Overlay: Padding 8, Gap 4) zeigt dazu die ersten
-- MAX_TIPS Mechaniken des Bosses: Symbol 20 und kurzer Tipp, gleiche Daten und Rollenfilter wie der Guide.
-- Boss = laufender Encounter (ENCOUNTER_START, Kampf mit Boss), sonst die gewählte Seite des Guides; Trash zeigt nichts.
-- Einstellung dungeonCombatHints (Reiter Dungeons, Standard an). Keine geheimen Werte nötig; eine geheime Encounter-ID
-- wird ignoriert.
local _, ns = ...
local L = ns.L
local Widgets, Theme = ns.Widgets, ns.Theme
if ns.CORE_MISSING then return end  -- veraltete Basis (Core/Bootstrap.lua)

ns.RegisterDefaults({ settings = { dungeonCombatHints = true } })

local DungeonCombatHints = {}
ns.DungeonCombatHints = DungeonCombatHints

local DEFAULT_POS = { "RIGHT", "RIGHT", -40, -40 }
local PAD, GAP = Widgets.GROUP_GAP, Widgets.LINE_GAP
local WIDTH = 320
local PANEL_ALPHA = 0.8
local ICON_SIZE = 20
local TITLE_HEIGHT = 16
local MAX_TIPS = 3
local TEXT_WIDTH = WIDTH - 2 * PAD - ICON_SIZE - GAP

local inCombat, encounterID, previewing = false, nil, false
local rows = {}

local frame = CreateFrame("Frame", ns.GlobalName("DungeonCombatHints"), UIParent, "BackdropTemplate")
frame:SetSize(WIDTH, 2 * PAD + TITLE_HEIGHT)
frame:Hide()
Theme.RegisterPanel(frame, PANEL_ALPHA)

local title = frame:CreateFontString(nil, "OVERLAY", Theme.Font("body"))
title:SetPoint("TOPLEFT", PAD, -PAD)
title:SetPoint("TOPRIGHT", -PAD, -PAD)
title:SetJustifyH("LEFT")
title:SetWordWrap(false)
title:SetTextColor(Theme.RGB("gold"))

local function getRow(index)
  if not rows[index] then
    local row = CreateFrame("Frame", nil, frame)
    row:SetSize(WIDTH - 2 * PAD, ICON_SIZE)
    row:SetPoint("TOPLEFT", PAD, -(PAD + TITLE_HEIGHT + GAP + (index - 1) * (ICON_SIZE + GAP)))
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ICON_SIZE, ICON_SIZE)
    row.icon:SetPoint("LEFT")
    row.text = row:CreateFontString(nil, "OVERLAY", Theme.Font("body"))
    row.text:SetPoint("LEFT", row.icon, "RIGHT", GAP, 0)
    row.text:SetWidth(TEXT_WIDTH)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)  -- eine Zeile, zu lang = Auslassung
    rows[index] = row
  end
  return rows[index]
end

-- Seite des Bosses: laufender Encounter vor der gewählten Guide-Seite; nil bei Trash oder ohne Daten
local function bossPage()
  local npcID = encounterID and ns.InstanceBosses.NpcID(encounterID)
  if npcID and ns.Mechanics and ns.Mechanics[npcID] then
    return { title = ns.InstanceBosses.Name(encounterID) or "", units = { { npcID = npcID, mechanics = ns.Mechanics[npcID] } } }
  end
  local index, pages = ns.DungeonGuideWindow.Current()
  local page = pages[index]
  if page and not page.trash and page.units[1] and page.units[1].mechanics then return page end
end

local function inDungeon()
  local inInstance, kind = IsInInstance()
  return inInstance and kind == "party"
end

function DungeonCombatHints.Refresh()
  if not ns.db or not ns.db.dungeonCombatHints then frame:Hide() return end
  local page = ns.DungeonGuide.IsAvailable() and not previewing and inCombat and inDungeon() and bossPage() or nil
  local entries = page and ns.DungeonGuideWindow.TopEntries(page, MAX_TIPS) or {}
  if previewing then title:SetText(L.EDIT_FRAME_DUNGEON_COMBAT_HINTS) end
  if #entries == 0 and not previewing then frame:Hide() return end
  if page then title:SetText(page.title ~= "" and page.title or page.units[1].name or "") end
  for index, entry in ipairs(entries) do
    local row = getRow(index)
    row.icon:SetTexture(entry.icon)
    local tip = ns.Format.Highlight(entry.text)
    if entry.unverified then tip = tip .. " " .. ns.UnverifiedHint.Mark() end
    row.text:SetText(tip)
    row:Show()
  end
  for index = #entries + 1, #rows do rows[index]:Hide() end
  frame:SetHeight(2 * PAD + TITLE_HEIGHT + #entries * (ICON_SIZE + GAP))
  frame:Show()
end

ns.RegisterEvent("PLAYER_REGEN_DISABLED", function()
  inCombat = true
  DungeonCombatHints.Refresh()
end)
ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
  inCombat, encounterID = false, nil
  DungeonCombatHints.Refresh()
end)
ns.RegisterEvent("ENCOUNTER_START", function(id)
  encounterID = not ns.IsSecret(id) and id or nil
  DungeonCombatHints.Refresh()
end)
ns.RegisterEvent("ENCOUNTER_END", function()
  encounterID = nil
  DungeonCombatHints.Refresh()
end)
ns.RegisterApply(DungeonCombatHints.Refresh)

-- Für Tests: gezeigte Zeilen (Tipps) in Reihenfolge und Titel
function DungeonCombatHints.Rows()
  local shown = {}
  for _, row in ipairs(rows) do
    if row:IsShown() then shown[#shown + 1] = row end
  end
  return shown, title:GetText()
end

function DungeonCombatHints.IsShown()
  return frame:IsShown()
end

ns.Frames.Register({
  id = "dungeonCombatHints", frame = frame, label = "EDIT_FRAME_DUNGEON_COMBAT_HINTS", default = DEFAULT_POS,
  settingsPage = "OPTIONS_PAGE_DUNGEON_GUIDE", dragWhenUnlocked = true,
  available = function() return ns.DungeonGuide.IsAvailable() end,
  preview = function(on)
    previewing = on and true or false
    DungeonCombatHints.Refresh()
  end,
})
