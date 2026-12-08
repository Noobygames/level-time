-- Taste der Schlachtfeld-Übersicht (UI/BattlegroundOverview.lua, BattleTime/Bindings.xml LEVELTIMER_BG_OVERVIEW, LT-593):
-- Im Schlachtfeld belegt das Addon Shift+Tab (Einstellung bgOverviewTab) per SetOverrideBinding mit der Übersicht,
-- "vorheriges Ziel" per Shift+Tab entfällt dort. Hat der Spieler eine eigene Taste für die Übersicht gesetzt
-- (GetBindingKey), bleibt Shift+Tab unberührt. Die eigene Override-Bindung zählt dabei nie als Spielertaste
-- (LT-606: ob GetBindingKey Overrides sieht, ist in den Docs offen): liefert es bei aktiver Bindung genau unsere Taste,
-- gilt das als frei. Kein Lösen und Neusetzen je Prüfung, denn Bindungsänderungen lösen selbst UPDATE_BINDINGS aus.
-- Setzen und Lösen sind in der Kampfsperre verboten und werden
-- nach dem Kampf nachgeholt.
local _, ns = ...
local L = ns.L

local BattlegroundKey = {}
ns.BattlegroundKey = BattlegroundKey

local ACTION = "LEVELTIMER_BG_OVERVIEW"
local KEY = "SHIFT-TAB"  -- Tab bleibt Ziel-Wechseln

local owner = CreateFrame("Frame", "LevelTimerBattlegroundKeyFrame", UIParent)
owner:Hide()
BattlegroundKey.owner = owner
local active = false

-- Eigene Taste des Spielers für die Übersicht; unsere eigene Override-Bindung zählt nicht
local function playerKey()
  local key = GetBindingKey(ACTION)
  if key == nil or (active and key == KEY) then return nil end
  return key
end

local function wanted()
  local overview = ns.BattlegroundOverview
  return ns.db ~= nil and ns.db.bgOverview == true and ns.db.bgOverviewTab == true
    and overview.IsAvailable() and ns.BattlegroundStatus.IsInBattleground() and not playerKey()
end

-- Soll- und Istzustand angleichen; in der Kampfsperre erst nach dem Kampf (PLAYER_REGEN_ENABLED)
local function evaluate()
  if InCombatLockdown() then return end
  local want = wanted()
  if want == active then return end
  if want then
    SetOverrideBinding(owner, true, KEY, ACTION)
  else
    ClearOverrideBindings(owner)
  end
  active = want
end

function BattlegroundKey.IsActive() return active end

if ns.BattlegroundOverview.IsAvailable() then
  for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "UPDATE_BINDINGS", "PLAYER_REGEN_ENABLED" }) do
    ns.RegisterEvent(event, evaluate)
  end
  ns.RegisterApply(evaluate)
end

-- Produktname, nicht übersetzt (ns.DISPLAY_NAME wäre mit Level Time "Level Time")
local BINDING_HEADER = "Battle Time"

ns.RegisterApply(function()
  BINDING_HEADER_BATTLETIME = BINDING_HEADER
  BINDING_NAME_LEVELTIMER_BG_OVERVIEW = L.BG_OVERVIEW_BINDING
end)
