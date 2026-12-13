-- Schlachtfeld-Karte als eigenes Fenster (LT-630, Einstellung bgDisplayMap je Schlachtfeld, Standard aus; Frame
-- LevelTimerBattlegroundMap, Edit-Modus-ID "battlegroundmap"): oben die Karte mit Basen, Türmen, Friedhöfen und
-- Flaggenträgern (UI/BattlegroundMap.lua), darunter im Alteractal die Stände von Türmen und Friedhöfen
-- (BattlegroundDisplay.StandingLines) und die Gesundheitsbalken der Generäle (Assist/BattlegroundBosses.lua, UI/BossBar.lua;
-- Einstellung bgDisplayBosses) bzw. der Flaggenträger (Assist/BattlegroundFlags.lua, bgDisplayCarriers). Unabhängig vom
-- Schlachtfeld-Fenster (bgDisplay). Zeichnet im Sekundentakt (ns.Every),
-- solange das Fenster gewünscht ist; Texte nur bei Änderung gesetzt.
local _, ns = ...
if ns.INERT then return end
local Status = ns.BattlegroundStatus
local Settings = ns.BattlegroundSettings

ns.RegisterDefaults({ settings = { bgDisplayMap = false } })

local BattlegroundMapHud = {}
ns.BattlegroundMapHud = BattlegroundMapHud

local FRAME_ID = "battlegroundmap"
local UPDATE_SECONDS = 1
local MAP_WIDTH = 240
local PADDING = ns.Widgets.GROUP_GAP
local GROUP_GAP = 4
local BAR_HEIGHT = 16
local BAR_GAP = ns.Widgets.LINE_GAP
local PANEL_ALPHA = 0.8

local frame = CreateFrame("Frame", ns.GlobalName("BattlegroundMap"), UIParent, "BackdropTemplate")
frame:Hide()
ns.Theme.RegisterPanel(frame, PANEL_ALPHA)
local map = ns.BattlegroundMap.Create(frame, MAP_WIDTH)
map:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, -PADDING)
local standing = frame:CreateFontString(nil, "OVERLAY", ns.Theme.Font("body"))
standing:SetJustifyH("LEFT")
standing:SetWidth(MAP_WIDTH)
local bossBars = {}
local previewing = false  -- Edit-Modus zeigt das Fenster auch außerhalb des Schlachtfelds

local function isWanted()
  return ns.db ~= nil and Settings.Get("bgDisplayMap") == true and (previewing or Status.ShowsBattleground())
end

local function refresh()
  if not isWanted() then
    frame:Hide()
    return
  end
  map:Refresh()
  local top = PADDING + map.height + GROUP_GAP
  local text = table.concat(ns.BattlegroundDisplay.StandingLines(), "\n")
  ns.Widgets.SetTextIfChanged(standing, text)
  standing:ClearAllPoints()
  standing:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, -top)
  standing:SetShown(text ~= "")
  if text ~= "" then top = top + (standing:GetStringHeight() or 0) + GROUP_GAP end
  local seen = {}
  for _, entry in ipairs(Settings.Get("bgDisplayBosses") and ns.BattlegroundBosses.Seen() or {}) do table.insert(seen, entry) end
  for _, entry in ipairs(Settings.Get("bgDisplayCarriers") and ns.BattlegroundFlags.Carriers() or {}) do
    table.insert(seen, entry)
  end
  for index, entry in ipairs(seen) do
    local bar = bossBars[index] or ns.BossBar.Create(frame, BAR_HEIGHT)
    bossBars[index] = bar
    bar:SetEntry(entry, MAP_WIDTH)
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, -top)
    bar:Show()
    top = top + BAR_HEIGHT + BAR_GAP
  end
  for index = #seen + 1, #bossBars do bossBars[index]:Hide() end
  frame:SetSize(MAP_WIDTH + 2 * PADDING, top + PADDING)
  frame:Show()
end

-- Rahmen der Karte (Prüfung LT599.bg.flag)
function BattlegroundMapHud.Map() return map end

-- Gezeichnete Karte und Zeilen (Tests): { map = BattlegroundMap.Shown, standing = Text, bosses = Anzahl Balken, shown }
function BattlegroundMapHud.State()
  local bosses = 0
  for _, bar in ipairs(bossBars) do
    if bar:IsShown() then bosses = bosses + 1 end
  end
  return { map = ns.BattlegroundMap.Shown(map), standing = standing:GetText() or "", bosses = bosses, shown = frame:IsShown() }
end

ns.Frames.Register({
  id = FRAME_ID, frame = frame, owner = ns.EDIT_OWNER, label = "EDIT_FRAME_BATTLEGROUND_MAP",
  default = { "TOPRIGHT", "TOPRIGHT", -20, -600 },
  settingsPage = ns.HOSTED and "OPTIONS_TAB_BATTLETIME" or "BT_SECTION_WINDOW",
  clickable = true, dragWhenUnlocked = true,
  preview = function(on)
    previewing = on and true or false
    refresh()
  end,
  -- Wert des aktuellen Schlachtfelds, sonst bliebe ein eigener Wert an (ältere Basis ohne SetEffective: global)
  hide = function()
    if Settings.SetEffective then Settings.SetEffective("bgDisplayMap", false) else ns.Set("bgDisplayMap", false) end
  end,
})

ns.Every(UPDATE_SECONDS, refresh, function() return isWanted() or frame:IsShown() end)
ns.RegisterApply(refresh)
