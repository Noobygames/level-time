-- Eigenes kleines Fenster für die Warteschlangen von Gilde und Freunden (LT-644, Einstellung bgGroupQueueWindow, aus):
-- zeigt dieselben Zeilen wie sonst die Schlachtfeld-Anzeige darunter (UI/BattlegroundGroupQueueLines.lua; mit dem
-- Fenster fehlen sie dort, UI/BattlegroundDisplay.lua). Frame LevelTimerBattlegroundGroupQueue, Edit-Modus-ID
-- "battlegroundGroupQueue", skalierbar; direkt mit der linken Maustaste verschiebbar (auch ohne Edit-Modus, außer
-- "Fenster fixieren"), Rechtsklick öffnet die Einstellungen. Ohne Zeilen bleibt es verborgen; Aktualisierung im Ein-Sekunden-Takt
-- (ns.Every, nur solange die Option und die Anzeige an sind).
local _, ns = ...
if ns.INERT then return end
local L = ns.L

local Window = {}
ns.BattlegroundGroupQueueWindow = Window

local UPDATE_SECONDS = 1
local PADDING = 8
local PANEL_ALPHA = 0.8
local MIN_WIDTH = 140

local frame = CreateFrame("Frame", ns.GlobalName("BattlegroundGroupQueue"), UIParent, "BackdropTemplate")
frame:SetSize(MIN_WIDTH + 2 * PADDING, 40)
frame:Hide()
ns.Theme.RegisterPanel(frame, PANEL_ALPHA)
local text = frame:CreateFontString(nil, "OVERLAY", ns.Theme.Font("body"))
text:SetJustifyH("LEFT")
text:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, -PADDING)
local previewing = false

local function wanted()
  return ns.db ~= nil and ns.db.bgGroupQueueWindow == true and ns.BattlegroundStatus.IsEnabled()
end

local function refresh()
  local lines = {}
  if previewing then
    lines = { (ns.Theme.Hex("accent") or "") .. L.SECTION_BG_GROUP_QUEUE .. "|r" }
  elseif wanted() then
    lines = ns.BattlegroundGroupQueueLines.Lines()
  end
  frame:SetShown(#lines > 0)
  if #lines == 0 then return end
  text:SetWidth(0)
  ns.Widgets.SetTextIfChanged(text, table.concat(lines, "\n"))
  frame:SetSize(math.max(MIN_WIDTH, text:GetStringWidth() or 0) + 2 * PADDING, (text:GetStringHeight() or 0) + 2 * PADDING)
end

-- Sichtbarer Text (Tests)
function Window.Text() return frame:IsShown() and text._text or nil end

ns.Frames.Register({
  id = "battlegroundGroupQueue", frame = frame, owner = ns.EDIT_OWNER, label = "EDIT_FRAME_BATTLEGROUND_GROUP",
  default = { "TOPRIGHT", "TOPRIGHT", -20, -460 },
  settingsPage = ns.HOSTED and "OPTIONS_TAB_BATTLETIME" or "BT_SECTION_WINDOW",
  clickable = true, dragWhenUnlocked = true,
  preview = function(on)
    previewing = on and true or false
    refresh()
  end,
  hide = function() ns.Set("bgGroupQueueWindow", false) end,
})

ns.Every(UPDATE_SECONDS, refresh, function() return wanted() or frame:IsShown() end)
ns.RegisterApply(refresh)
