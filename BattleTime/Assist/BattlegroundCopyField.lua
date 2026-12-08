-- Kopierfeld für Chatzeilen, die Addons nicht selbst senden dürfen (Chat-Sperre in WoW Forever): kleines Fenster mit
-- Text. Das Feld nimmt den Tastaturfokus nicht von selbst (der Spieler soll sich weiter bewegen können): ein Klick
-- fokussiert und wählt alles, Strg+C (Mac: Cmd+C) kopiert, gibt den Fokus ab und zeigt den nächsten Teil oder schließt.
-- Enter gibt den Fokus ab, Esc ebenfalls, ein zweites Esc schließt; beim Verlassen des Schlachtfelds schließt es auch.
-- BattlegroundCopyField.Show(parts, slash): Liste von Zeilen, "1/3" im Titel bei mehreren Teilen; slash = Chatbefehl
-- des Kanals für den Hinweis (z. B. "/i").
local _, ns = ...
if not ns.Widgets then return end
local L = ns.L
local Widgets = ns.Widgets

local BattlegroundCopyField = {}
ns.BattlegroundCopyField = BattlegroundCopyField

local WIDTH = 460
local HEIGHT = 110
local MARGIN = 16
local HEADER_HEIGHT = 32
local EDIT_HEIGHT = 24
local COPY_DELAY = 0.1  -- Sekunden: erst nach dem Tastendruck schließen, damit das Kopieren fertig ist

local panel, header, editBox, hint
local queue, index = {}, 1

local function showPart()
  local text = queue[index]
  header:SetTitle(#queue > 1 and string.format("%s %d/%d", L.BG_SHARE_COPY_TITLE, index, #queue) or L.BG_SHARE_COPY_TITLE)
  editBox:SetText(text)
  editBox:HighlightText()
end

local function advance()
  if index >= #queue then
    panel:Hide()
    return
  end
  index = index + 1
  showPart()
end

local function build()
  panel = Widgets.CreatePanel(ns.GlobalName("ShareCopy"), 0.97)
  panel:SetSize(WIDTH, HEIGHT)
  panel:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
  panel:SetFrameStrata("FULLSCREEN_DIALOG")
  panel:SetScript("OnDragStart", panel.StartMoving)
  panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
  panel:Hide()
  table.insert(UISpecialFrames, ns.GlobalName("ShareCopy"))  -- mit Esc schließen

  header = Widgets.CreateWindowHeader(panel, "")

  editBox = CreateFrame("EditBox", nil, panel)
  editBox:SetHeight(EDIT_HEIGHT)
  editBox:SetPoint("TOPLEFT", MARGIN, -(HEADER_HEIGHT + MARGIN / 2))
  editBox:SetPoint("TOPRIGHT", -MARGIN, -(HEADER_HEIGHT + MARGIN / 2))
  editBox:SetAutoFocus(false)
  editBox:SetFontObject("ChatFontNormal")
  editBox:SetScript("OnEscapePressed", editBox.ClearFocus)  -- erstes Esc: Fokus abgeben, zweites schließt (UISpecialFrames)
  editBox:SetScript("OnEnterPressed", function(self)
    self:ClearFocus()
    if #queue == 1 then panel:Hide() end
  end)
  editBox:SetScript("OnEditFocusGained", editBox.HighlightText)
  editBox:SetScript("OnKeyDown", function(self, key)
    local modifier = IsControlKeyDown() or (IsMetaKeyDown and IsMetaKeyDown())
    if key == "C" and modifier then
      C_Timer.After(COPY_DELAY, function()
        self:ClearFocus()
        advance()
      end)
    end
  end)
  -- Text bleibt unverändert: Eingaben zurücksetzen
  editBox:SetScript("OnTextChanged", function(self, userInput)
    if userInput and self:GetText() ~= queue[index] then
      self:SetText(queue[index])
      self:HighlightText()
    end
  end)

  -- normale Textfarbe: die Anleitung darf nicht grau sein
  hint = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  hint:SetPoint("BOTTOMLEFT", MARGIN, MARGIN - 4)
  hint:SetPoint("BOTTOMRIGHT", -MARGIN, MARGIN - 4)
  hint:SetJustifyH("LEFT")
  panel.header, panel.editBox = header, editBox
end

function BattlegroundCopyField.Show(parts, slash)
  if #parts == 0 then return end
  if not panel then build() end
  queue, index = parts, 1
  hint:SetText(string.format(L.BG_SHARE_COPY_HINT, slash or "/i"))
  panel:Show()
  showPart()
  return panel
end

ns.RegisterEvent("PLAYER_ENTERING_WORLD", function()
  if panel and panel:IsShown() and not ns.BattlegroundStatus.IsInBattleground() then panel:Hide() end
end)
