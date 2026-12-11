-- Gesundheitsbalken eines Generals im Schlachtfeld-Fenster (LT-626): Gerüst und Aussehen wie der Eroberungsbalken
-- (UI/CaptureBar.lua), links der Name, rechts die Prozent, Füllung in der Farbe der Fraktion. Die Werte können geheim sein
-- (Forever): Balken und Text bekommen sie ungelesen (SetMinMaxValues/SetValue/SetFormattedText, jeweils in pcall); nichts
-- wird verglichen. Nicht mehr gesehene Bosse stehen gedimmt (Eintrag live = false).
-- Auch für die Flaggenträger (LT-670, Assist/BattlegroundFlags.lua): entry.label (Name, darf geheim sein: SetText ohne
-- Vergleich), entry.class (Klassenfarbe des Namens) und entry.low (0/1, darf geheim sein; nur mit entry.haveLow): Füllwert einer Warnfläche
-- über dem Balken, sie erscheint also nur bei niedrigem Leben, ohne dass das Addon den Wert kennt.
local _, ns = ...
if ns.INERT then return end
local CaptureBar = ns.CaptureBar

local BossBar = {}
ns.BossBar = BossBar

local PADDING = 4
local FACTION_COLOR = { Alliance = "info", Horde = "bad" }
local STALE_ALPHA = 0.5
local PERCENT_FORMAT = "%d%%"
local PERCENT_SAMPLE = "100%"  -- breitester Text: legt die feste Breite der Prozentanzeige fest
local LOW_COLOR = "bad"
local LOW_ALPHA = 0.45

-- Warnfläche (Füllung 0..1 ohne Spur) zwischen Balken und Texten
local function createLowOverlay(bar)
  local overlay = ns.Widgets.CreateProgressBar(bar, "large")
  overlay:SetAllPoints(bar.progressBar)
  overlay:SetFrameLevel(bar.progressBar:GetFrameLevel() + 1)
  bar.top:SetFrameLevel(bar.progressBar:GetFrameLevel() + 2)  -- Texte bleiben über der Warnfläche
  overlay.background:SetAlpha(0)
  overlay:SetProgress(0, LOW_COLOR)
  overlay.fill:SetAlpha(LOW_ALPHA)
  return overlay
end

-- Name setzen: geheime Namen ungelesen (SetText erlaubt sie), danach vergisst SetTextIfChanged den alten Text
local function setLabel(label, text)
  if ns.IsSecret(text) then
    pcall(label.SetText, label, text)
    ns.Widgets.ForgetText(label)
  else
    ns.Widgets.SetTextIfChanged(label, text)
  end
end

function BossBar.Create(parent, height)
  local bar = CaptureBar.CreateBase(parent, height)
  bar.time:SetPoint("RIGHT", bar, "RIGHT", -PADDING, 0)
  ns.Widgets.SetTextIfChanged(bar.time, PERCENT_SAMPLE)
  local percentWidth = bar.time:GetStringWidth() or 0
  bar.time:SetWidth(percentWidth)
  bar.label:SetPoint("LEFT", bar, "LEFT", PADDING, 0)
  bar.lowOverlay = false  -- Warnfläche erst beim ersten Eintrag mit low

  -- entry aus BattlegroundBosses.Seen()
  function bar:SetEntry(entry, width)
    local color = FACTION_COLOR[entry.boss.faction]
    CaptureBar.SetFill(self, 1, color)
    pcall(self.progressBar.SetMinMaxValues, self.progressBar, 0, entry.max)
    pcall(self.progressBar.SetValue, self.progressBar, entry.hp)
    if entry.havePct and pcall(self.time.SetFormattedText, self.time, PERCENT_FORMAT, entry.pct) then
      ns.Widgets.ForgetText(self.time)  -- an SetTextIfChanged vorbei gesetzt (der Wert darf geheim sein)
    else
      ns.Widgets.SetTextIfChanged(self.time, "")
    end
    local name = entry.boss.name
    if ns.IsSecret(entry.label) or type(entry.label) == "string" then name = entry.label end
    setLabel(self.label, name)
    self.label:SetTextColor(unpack(ns.Theme.ClassColor(entry.class, { ns.Theme.RGB("text") })))
    if entry.haveLow and not self.lowOverlay then self.lowOverlay = createLowOverlay(self) end
    if self.lowOverlay then
      self.lowOverlay:SetShown(entry.haveLow == true)
      if entry.haveLow then pcall(self.lowOverlay.SetValue, self.lowOverlay, entry.low) end
    end
    self.label:SetWidth(math.max(1, width - 3 * PADDING - percentWidth))
    self:SetWidth(width)
    self:SetAlpha(entry.live and 1 or STALE_ALPHA)
    self.bossKey = entry.boss.key
  end
  return bar
end
