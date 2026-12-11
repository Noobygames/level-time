-- LT-653: Bausteine mit abweichendem Wert zeigen das Symbol "geändert"; Klick darauf oder Rechtsklick auf den Baustein
-- setzt nur diese eine Einstellung zurück, der Tooltip nennt den Standard.
local L = addon.L
local options = addon.OptionsWindow
local db = function() return LevelTimerDB end

local function shownMarks()
  local list = {}
  for _, mark in ipairs(options.ChangedMarks()) do
    if mark:IsShown() then table.insert(list, mark) end
  end
  return list
end

-- Schalter mit dieser Beschriftung
local function checkboxOf(text)
  return wow.findFrame(function(f)
    local label = rawget(f, "label")
    return label and label._text == text and f._scripts.OnClick ~= nil and rawget(f, "_checked") ~= nil
  end)
end

local function markOf(frame)
  for _, mark in ipairs(options.ChangedMarks()) do
    if mark:GetParent() == frame then return mark end
  end
end

wow.login()
SlashCmdList.LEVELTIMER("config")

-- Frisch eingeloggt: nichts weicht vom Standard ab
local marks = shownMarks()
expect("frisch: keine Markierung", #marks, 0)

expectTrue("Symbole angelegt", #options.ChangedMarks() > 100)

-- Jeder Tooltip lässt sich bauen (Standard-Text aus den Standardwerten), auch bei verborgenen Symbolen
for _, mark in ipairs(options.ChangedMarks()) do mark._scripts.OnEnter(mark) end
expect("Tooltips ohne Fehler", #wow.errors, 0)

-- Schalter geändert: Symbol erscheint, Tooltip nennt den Standard
options.ShowPage("OPTIONS_PAGE_ALERT_KINDS")
local before = db().alertSound
addon.Set("alertSound", not before)
local checkbox = checkboxOf(L.ALERT_SOUND)
expectTrue("Schalter gefunden", checkbox ~= nil)
local mark = markOf(checkbox)
expectTrue("Symbol am Schalter", mark ~= nil and mark:IsShown())
mark._scripts.OnEnter(mark)
expect("Tooltip-Titel", GameTooltip:GetText(), L.OPTIONS_CHANGED)
local expected = string.format(L.OPTIONS_CHANGED_DEFAULT, before and L.OPTIONS_VALUE_ON or L.OPTIONS_VALUE_OFF)
expectTrue("Tooltip nennt Standard", (GameTooltip._lines[1] or ""):find(expected, 1, true) == 1)

-- Rechtsklick auf den Schalter setzt zurück, andere Werte bleiben
addon.Set("alertDuration", 7)
checkbox._scripts.OnMouseUp(checkbox, "RightButton")
expect("Schalter zurück", db().alertSound, before)
expect("Symbol weg", mark:IsShown(), false)
expect("andere Einstellung unberührt", db().alertDuration, 7)

-- Linksklick setzt nichts zurück (nur Rechtsklick)
addon.Set("alertSound", not before)
checkbox._scripts.OnMouseUp(checkbox, "LeftButton")
expect("Linksklick: bleibt", db().alertSound, not before)

-- Klick aufs Symbol
mark._scripts.OnClick(mark, "LeftButton")
expect("Symbol-Klick: zurück", db().alertSound, before)

-- Regler: Standard im Tooltip im Format des Reglers
local slider = wow.findFrame(function(f)
  local label = rawget(f, "label")
  return label and label._text == L.ALERT_DURATION and rawget(f, "slider") ~= nil
end)
expectTrue("Regler gefunden", slider ~= nil)
local sliderMark = markOf(slider)
expectTrue("Regler markiert", sliderMark ~= nil and sliderMark:IsShown())
slider.slider._scripts.OnMouseUp(slider.slider, "RightButton")
expect("Regler zurück", db().alertDuration, addon.SettingDefault("alertDuration"))

-- Lange Beschriftung (fr/es): der Regler wird breiter, statt den Wert zu überdecken
expect("Regler: Standardbreite", slider:GetWidth(), addon.Widgets.SLIDER_MAX_WIDTH)
local shortLabel = L.ALERT_DURATION
rawset(L, "ALERT_DURATION", string.rep("x", 60))
addon.ApplySettings()
expectTrue("lange Beschriftung: breiter als Beschriftung plus Wert",
  slider:GetWidth() >= slider.label:GetStringWidth() + slider.valueText:GetStringWidth())
rawset(L, "ALERT_DURATION", shortLabel)
addon.ApplySettings()
expect("kurze Beschriftung: wieder Standardbreite", slider:GetWidth(), addon.Widgets.SLIDER_MAX_WIDTH)
expect("alles zurück", #shownMarks(), 0)

LevelTimerOptions:Hide()
expect("keine Fehler", #wow.errors, 0)
