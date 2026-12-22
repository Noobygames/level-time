-- Layout und Technik unserer Fenster automatisch prüfen (statt "nichts abgeschnitten / kein Fragezeichen" von Hand):
--   - abgeschnittene Texte: sichtbare FontStrings mit IsTruncated() (SimpleFontStringAPI, auch Forever), je Fenster und
--     Text einmal je Sitzung, mit Sprache und Breite;
--   - fehlende Symbole: sichtbare Texturen mit dem Fragezeichen-Symbol (Datei-ID QUESTION_MARK_ICON oder Pfad); leere
--     Texturen zählen nicht (leere Rahmen sind oft gewollt);
--   - Speicher je eigenem Addon (UpdateAddOnMemoryUsage/GetAddOnMemoryUsage) beim Login, alle MEMORY_SECONDS, beim
--     Logout.
-- Fenster: UISpecialFrames mit unseren Namen (alle Fenster, die ESC schließt) und die Anzeigen aus Frames.All. Läuft
-- außerhalb des Kampfs alle SCAN_SECONDS, je Durchgang höchstens MAX_NODES Rahmen und Texte.
-- Nicht geprüft: Fenster außerhalb des Bildschirms (Frames.Register klemmt alle an den Bildschirm) und 1-px-Linien.
local _, X = ...
local ns = X.LT
if not ns then return end
local DebugLog = X.DebugLog

local SCAN_SECONDS = 30
local MEMORY_SECONDS = 600
local MAX_NODES = 3000
local MAX_FINDINGS = 100
local TEXT_CHARS = 80
local QUESTION_MARK_ICON = 134400
local QUESTION_MARK_PATH = "inv_misc_questionmark"
local OWN_PREFIXES = { "LevelTimer", "CooldownTime", "ShamanTime", "PaladinTime", "BattleTime", "StreamGoal" }
local OWN_ADDONS = { "LevelTimer", "LevelTimer_Core", "CooldownTime", "CooldownTime_Core", "ShamanTimeForever",
  "PaladinTimeForever", "BattleTime", "StreamGoal", "LevelTimer_DataExtractor" }

local LayoutProbe = {}
X.LayoutProbe = LayoutProbe

local reported, findings = {}, 0

local function ours(name)
  if type(name) ~= "string" then return false end
  for _, prefix in ipairs(OWN_PREFIXES) do
    if name:sub(1, #prefix) == prefix then return true end
  end
  return false
end

-- Sichtbare Wurzelfenster: { { name, frame }, ... }
local function roots()
  local list = {}
  for _, name in ipairs(UISpecialFrames or {}) do
    local frame = ours(name) and _G[name]
    if frame and frame.IsVisible and frame:IsVisible() then list[#list + 1] = { name = name, frame = frame } end
  end
  for _, reg in ipairs(ns.Frames and ns.Frames.All() or {}) do
    local frame = reg.frame
    if frame and frame.IsVisible and frame:IsVisible() then list[#list + 1] = { name = reg.id, frame = frame } end
  end
  return list
end

local function report(kind, window, detail)
  -- Ziffern zählen nicht: eine laufende Uhr wäre sonst je Sekunde ein neuer Befund
  local key = kind .. "|" .. window .. "|" .. tostring(detail.text or detail.texture):gsub("%d+", "#")
  if reported[key] or findings >= MAX_FINDINGS then return end
  reported[key], findings = true, findings + 1
  detail.window, detail.locale = window, GetLocale()
  DebugLog.Write({ area = "layout", event = "layout." .. kind, extra = detail })
end

local function checkFontString(region, window)
  if not (region.IsTruncated and region:IsVisible() and region:IsTruncated()) then return end
  local text = region:GetText()
  if ns.IsSecret(text) then return end
  report("truncated", window, { text = tostring(text):sub(1, TEXT_CHARS),
    width = math.floor((region:GetWidth() or 0) + 0.5) })
end

local function checkTexture(region, window)
  if not region:IsVisible() then return end
  local texture = region:GetTexture()
  if ns.IsSecret(texture) then return end
  local missing = texture == QUESTION_MARK_ICON
    or (type(texture) == "string" and texture:lower():find(QUESTION_MARK_PATH, 1, true) ~= nil)
  if missing then report("questionMark", window, { texture = texture }) end
end

-- Einen Fensterbaum prüfen; Rückgabe: noch erlaubte Knoten
local function scan(frame, window, budget)
  if budget <= 0 or not frame:IsVisible() then return budget end
  budget = budget - 1
  for _, region in ipairs({ frame:GetRegions() }) do
    budget = budget - 1
    local kind = region.GetObjectType and region:GetObjectType()
    if kind == "FontString" then
      checkFontString(region, window)
    elseif kind == "Texture" then
      checkTexture(region, window)
    end
  end
  for _, child in ipairs({ frame:GetChildren() }) do
    budget = scan(child, window, budget)
    if budget <= 0 then break end
  end
  return budget
end

-- Ein Durchgang über alle sichtbaren Fenster (für Tests öffentlich)
function LayoutProbe.Scan()
  if not DebugLog.IsEnabled() or InCombatLockdown() then return end
  local budget = MAX_NODES
  for _, root in ipairs(roots()) do
    budget = scan(root.frame, root.name, budget)
    if budget <= 0 then break end
  end
end

-- Speicher je eigenem geladenen Addon in KB
local function writeMemory(reason)
  if not DebugLog.IsEnabled() or type(UpdateAddOnMemoryUsage) ~= "function"
    or type(GetAddOnMemoryUsage) ~= "function" then return end
  UpdateAddOnMemoryUsage()
  local memory = {}
  for _, name in ipairs(OWN_ADDONS) do
    local ok, kilobytes = pcall(GetAddOnMemoryUsage, name)
    if ok and type(kilobytes) == "number" and kilobytes > 0 then memory[name] = math.floor(kilobytes + 0.5) end
  end
  DebugLog.Write({ area = "perf", event = "perf.memory", extra = { reason = reason, kilobytes = memory } })
end

ns.Every(SCAN_SECONDS, function() pcall(LayoutProbe.Scan) end)
ns.Every(MEMORY_SECONDS, function() writeMemory("timer") end)
ns.OnLogin(function() C_Timer.After(0, function() writeMemory("login") end) end)
ns.OnLogout(function() writeMemory("logout") end)
