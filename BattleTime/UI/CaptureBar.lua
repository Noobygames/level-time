-- Eroberungsbalken (Schlachtfeld-Fenster, Übersicht und Karten-Überlagerung teilen ihn): dunkler Balken mit 1-px-Rand,
-- Füllung in der Farbe des Angreifers (Allianz blau, Horde rot, wie die Übersicht; ohne Angreifer Akzent), die mit
-- der Restzeit abnimmt (voll beim Angriff, leer bei der Eroberung; ohne total, weil die Zeit vom Spiel kam, voll).
-- Links Fraktionswappen des Angreifers (wer das Ziel danach hält) und Name (eine Zeile, kürzt mit "..."), rechts die
-- Restzeit m:ss in eigener, rechtsbündiger Zeichenkette, die nie gekürzt wird. Eintrag = ein Punkt aus
-- BattlegroundStatus.Objectives(). Breite: width, sonst passend zum Inhalt (Name höchstens maxNameWidth).
-- Mit opts.share sendet ein Klick die Zeit an die Gruppe (Assist/BattlegroundShare.lua) und der Balken hat einen Tooltip.
local _, ns = ...
local L = ns.L

local CaptureBar = {}
ns.CaptureBar = CaptureBar

local DEFAULT_HEIGHT = 16
local GAP = 4
local PADDING = 4
local BORDER = 1
local EMBLEM_PATH = "Interface\\Icons\\PVPCurrency-Honor-"  -- + Alliance/Horde (Wappen auf Blizzards Ehrensymbol)
local EMBLEM_COORDS = { 0.07, 0.93, 0.07, 0.93 }  -- Symbolrand abschneiden
local FACTION_COLOR = { Alliance = "info", Horde = "bad" }
local FILL_ALPHA = 0.55  -- weißer Text bleibt auf hellem Blau lesbar
local TIME_SAMPLE = "88:88"  -- breiteste Zeit: legt die feste Breite der Zeitanzeige fest

-- opts: height (Standard 16), hideName (nur Wappen und Zeit), width (nil = passend), maxNameWidth (nur ohne width),
-- share (Klick teilt die Zeit)
function CaptureBar.Create(parent, opts)
  opts = opts or {}
  local height = opts.height or DEFAULT_HEIGHT
  local bar = CreateFrame("Button", nil, parent)
  bar:SetHeight(height)
  bar:RegisterForClicks("LeftButtonUp")
  bar.border = bar:CreateTexture(nil, "BACKGROUND")
  bar.border:SetAllPoints(bar)
  bar.border:SetColorTexture(ns.Theme.RGB("divider"))
  bar.progressBar = ns.Widgets.CreateProgressBar(bar, "large")
  bar.progressBar:SetPoint("TOPLEFT", bar, "TOPLEFT", BORDER, -BORDER)
  bar.progressBar:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -BORDER, BORDER)
  bar.progressBar.background:SetColorTexture(ns.Theme.RGB("surface"))
  -- Wappen und Texte auf eigener Ebene über dem Balken (der StatusBar ist ein Kindrahmen und läge sonst darüber)
  local top = CreateFrame("Frame", nil, bar)
  top:SetAllPoints(bar)
  top:SetFrameLevel(bar.progressBar:GetFrameLevel() + 1)
  bar.logo = top:CreateTexture(nil, "OVERLAY")
  bar.logo:SetSize(height - 2 * BORDER, height - 2 * BORDER)
  bar.label = top:CreateFontString(nil, "OVERLAY", ns.Theme.Font("body"))
  bar.time = top:CreateFontString(nil, "OVERLAY", ns.Theme.Font("body"))
  for _, text in ipairs({ bar.label, bar.time }) do
    text:SetWordWrap(false)
    text:SetShadowColor(0, 0, 0, 1)
    text:SetShadowOffset(1, -1)
  end
  bar.label:SetJustifyH("LEFT")
  bar.time:SetJustifyH("RIGHT")
  bar.time:SetPoint("RIGHT", bar, "RIGHT", -PADDING, 0)
  ns.Widgets.SetTextIfChanged(bar.time, TIME_SAMPLE)
  local timeWidth = bar.time:GetStringWidth() or 0
  bar.time:SetWidth(timeWidth)

  -- Eintrag anzeigen; width überschreibt opts.width
  function bar:SetEntry(entry, width)
    width = width or opts.width
    local color = FACTION_COLOR[entry.attacker]
    self.entry = entry
    self.colorName = color or "accent"
    self.progressBar:SetProgress(entry.total and entry.total > 0 and entry.seconds / entry.total or 1, self.colorName)
    self.progressBar.fill:SetAlpha(FILL_ALPHA)
    local x = PADDING
    self.logo:SetShown(color ~= nil)
    self.logoFaction = color and entry.attacker or false  -- false statt nil (Test-Stub)
    if color then
      self.logo:SetTexture(EMBLEM_PATH .. entry.attacker)
      self.logo:SetTexCoord(unpack(EMBLEM_COORDS))
      self.logo:ClearAllPoints()
      self.logo:SetPoint("LEFT", self, "LEFT", BORDER, 0)
      x = BORDER + height - 2 * BORDER + GAP
    end
    ns.Widgets.SetTextIfChanged(self.time, ns.BattlegroundDisplay.Minutes(entry.seconds))
    self.label:ClearAllPoints()
    self.label:SetPoint("LEFT", self, "LEFT", x, 0)
    local reserved = x + GAP + timeWidth + PADDING  -- links vom Namen, Lücke, Zeit, Rand
    self.label:SetShown(not opts.hideName)
    if opts.hideName then
      ns.Widgets.SetTextIfChanged(self.label, entry.name)  -- bleibt für GetText gesetzt
      self:SetWidth(width or (x + timeWidth + PADDING))
      return
    end
    if not width then
      self.label:SetWidth(0)
      ns.Widgets.SetTextIfChanged(self.label, entry.name)
      local name = self.label:GetStringWidth() or 0
      width = reserved + (opts.maxNameWidth and math.min(name, opts.maxNameWidth) or name)
    end
    ns.Widgets.SetTextIfChanged(self.label, entry.name)
    self.label:SetWidth(math.max(1, width - reserved))
    self:SetWidth(width)
  end

  -- "Name m:ss" (Tests, Prüfungen)
  function bar:GetText() return self.label._text .. " " .. self.time._text end

  if opts.share then
    bar:SetScript("OnClick", function(self) ns.BattlegroundShare.Click(self.entry) end)
    ns.Widgets.AttachTooltip(bar, function() return bar.entry and bar.entry.name or "" end,
      function() return L.BG_SHARE_TIP end)
  end
  return bar
end
