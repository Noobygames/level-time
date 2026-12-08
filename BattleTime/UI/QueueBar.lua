-- Warteschlangen-Balken im Schlachtfeld-Fenster (UI/BattlegroundDisplay.lua), im Stil der Eroberungsbalken
-- (Grundgerüst aus UI/CaptureBar.lua): Füllung = Wartezeit / Schätzung in Akzentfarbe (voll, sobald die Schätzung
-- überschritten ist; ohne Schätzung leer). Links der Name (eine Zeile, kürzt mit "..."), rechts zwei rechtsbündige
-- Spalten fester Breite: Wartezeit weiß (überfällig mit "+" davor, nie farbig: Gold/Orange auf der Füllung ist unlesbar),
-- "/ Schätzung" gedimmt. Die Spaltenbreiten legt das
-- Fenster fest (größte Breite aller Zeilen), damit die Zeiten untereinander stehen. Nimmt keine Maus an (das Fenster
-- bleibt ziehbar). Eintrag = eine Warteschlange aus BattlegroundStatus.Queues(). Einträge mit seconds sind Countdowns
-- (Einlass bereit: grün, ab 10 s Füllung orange und die Zeit rot mit Warnsymbol; Geistheiler-Welle und Start: Akzent):
-- Füllung = Restzeit / total, die Zeit steht in der Wartezeit-Spalte, die Schätzspalte bleibt leer. Vor dem Namen steht
-- das Marken-Symbol des Schlachtfelds (Assist/BattlegroundMarks.lua); reicht die Breite nicht, entfällt vom Einlass-Text
-- das "Betreten:" (nur der Name bleibt).
local _, ns = ...
local L = ns.L

local QueueBar = {}
ns.QueueBar = QueueBar

local PADDING = 4
local GAP = 8  -- zwischen Name, Wartezeit und Schätzung
local TIME_SAMPLE = "88:88"  -- Mindestbreite der Zeitspalten (Ziffern sind nicht gleich breit)
local URGENT_SECONDS = 10  -- ab hier ist ein Einlass dringend
local ALERT_ICON = "|TInterface\\DialogFrame\\DialogAlertIcon:0|t "  -- Warnsymbol vor der roten Restzeit
local MARK_ICON = "|T%s:0|t "  -- Markensymbol in Zeilenhöhe vor dem Namen
local OVERDUE_PREFIX = "+"  -- vor der Wartezeit, wenn die Schätzung überschritten ist (vorn, damit die Ziffern bündig bleiben)

local function isUrgent(queue)
  return queue.ready and queue.seconds <= URGENT_SECONDS
end

-- Name samt Marken-Symbol; short = ohne den "Betreten:"-Zusatz der Einladung
local function labelText(queue, short)
  local name = queue.name
  local key = ns.QueueMessage.KeyFor(name)
  local icon = key and ns.BattlegroundMarks.IconFor(key)
  if queue.ready and not short then name = string.format(L.BG_QUEUE_READY, name) end
  return (icon and string.format(MARK_ICON, icon) or "") .. name
end

local function isOverdue(queue)
  return not queue.seconds and queue.estimated ~= nil and queue.waited > queue.estimated
end

-- Text der Wartezeit-Spalte
local function waitedText(queue)
  local text = ns.BattlegroundDisplay.Minutes(queue.seconds or queue.waited)
  if isUrgent(queue) then return ALERT_ICON .. text end
  return isOverdue(queue) and OVERDUE_PREFIX .. text or text
end

-- Natürliche Balkenbreite für die gemeinsamen Spaltenbreiten aller Zeilen
function QueueBar.Width(nameWidth, waitedWidth, estimateWidth)
  return PADDING + nameWidth + GAP + waitedWidth + (estimateWidth > 0 and GAP + estimateWidth or 0) + PADDING
end

function QueueBar.Create(parent, height)
  local bar = ns.CaptureBar.CreateBase(parent, height)
  bar:EnableMouse(false)
  bar.waited = bar.time
  bar.estimate = ns.CaptureBar.NewText(bar, "RIGHT")
  bar.estimate:SetTextColor(ns.Theme.RGB("muted"))
  bar.label:SetPoint("LEFT", bar, "LEFT", PADDING, 0)

  -- Natürliche Breite einer Schriftzeile für text
  local function measure(fontString, text)
    fontString:SetWidth(0)
    ns.Widgets.SetTextIfChanged(fontString, text)
    return fontString:GetStringWidth() or 0
  end

  -- Texte setzen und natürliche Breiten liefern: Name, Wartezeit, Schätzung (0 ohne Schätzung)
  function bar:Measure(queue)
    local minutes = ns.BattlegroundDisplay.Minutes
    local waited = math.max(measure(self.waited, TIME_SAMPLE), measure(self.waited, waitedText(queue)))
    if queue.seconds then
      measure(self.estimate, "")
      self.fullWidth = measure(self.label, labelText(queue))
      return self.fullWidth, waited, 0
    end
    local estimate = 0
    if queue.estimated then
      estimate = math.max(measure(self.estimate, string.format(L.BG_QUEUE_ESTIMATE, TIME_SAMPLE)),
        measure(self.estimate, string.format(L.BG_QUEUE_ESTIMATE, minutes(queue.estimated))))
    else
      measure(self.estimate, "")
    end
    self.fullWidth = measure(self.label, labelText(queue))
    return self.fullWidth, waited, estimate
  end

  -- Nach Measure: Balken auf width setzen, Spalten nach den gemeinsamen Breiten ausrichten
  function bar:Layout(queue, width, waitedWidth, estimateWidth)
    if queue.seconds then
      local urgent = isUrgent(queue)
      self.overdue = urgent
      ns.CaptureBar.SetFill(self, queue.seconds / math.max(queue.total or queue.seconds, 1),
        urgent and "warning" or queue.ready and "good" or "accent")
    else
      self.overdue = isOverdue(queue)
      ns.CaptureBar.SetFill(self, queue.estimated and queue.waited / queue.estimated or 0, "accent")
    end
    self.waited:SetTextColor(ns.Theme.RGB(queue.seconds and isUrgent(queue) and "bad" or "text"))
    local columns = waitedWidth + (estimateWidth > 0 and GAP + estimateWidth or 0)
    self.estimate:SetWidth(estimateWidth > 0 and estimateWidth or 1)
    self.estimate:ClearAllPoints()
    self.estimate:SetPoint("RIGHT", self, "RIGHT", -PADDING, 0)
    self.waited:SetWidth(waitedWidth)
    self.waited:ClearAllPoints()
    self.waited:SetPoint("RIGHT", self, "RIGHT", -PADDING - columns + waitedWidth, 0)
    local labelWidth = math.max(1, width - 2 * PADDING - columns - GAP)
    if queue.ready and (self.fullWidth or 0) > labelWidth then ns.Widgets.SetTextIfChanged(self.label, labelText(queue, true)) end
    self.label:SetWidth(labelWidth)
    self:SetWidth(width)
  end
  return bar
end
