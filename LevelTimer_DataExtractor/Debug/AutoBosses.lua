-- Automatische Prüfungen für Dungeon-/Raid-Bosse und Beute (LT-290): statt /lte check <Name> von Hand löst die Situation
-- die Prüfung aus (CheckReminders.Fire). Je Prüfung gibt es nur eine Situation (SetWhen überschreibt die alte).
-- Neue Trigger: instanceLoot (Beute in der Instanz), bossTargeted (Boss im Ziel, außer Kampf).
local _, X = ...
local ns = X.LT
if not ns then return end
local Reminders = X.CheckReminders
if not Reminders then return end

-- LT708.raid.restrictions/castIdentity: statt afterCombat jetzt vor dem Pull (Anleitung LT-708)
local SITUATIONS = {
  ["LT740.reals.currency"] = { trigger = "instanceLoot", instance = true },
  ["LT740.reals.reset"] = { trigger = "instanceLoot", instance = true },
  ["LT195.report.bossName"] = { trigger = "instanceLoot", instance = true },
  ["LT708.raid.restrictions"] = { trigger = "bossTargeted", instance = true },
  ["LT708.raid.castIdentity"] = { trigger = "bossTargeted", instance = true },
  ["LT230.bossLoot.tooltip"] = { trigger = "bossTargeted", instance = true },
  ["LT200.instance.master"] = { trigger = "instance" },
  ["LT227.questCheck"] = { trigger = "instance" },
  ["LT226.runs.live"] = { trigger = "bossKill", instance = true, minSeconds = 0 },  -- jeder Kill: Endstand sichtbar
}
for name, when in pairs(SITUATIONS) do X.DebugLog.SetWhen(name, when) end

local function inInstance() return (IsInInstance()) and true or false end

-- Beute geschlossen oder Währung erhalten, während der Spieler in einer Instanz ist
local function onLoot()
  if inInstance() then Reminders.Fire("instanceLoot", { instance = true }) end
end
X.On("LOOT_CLOSED", onLoot)
X.On("CHAT_MSG_CURRENCY", onLoot)

-- Boss im Ziel? Klassifizierung und Stufe sind in Forever-Instanzen lesbar, die GUID nicht immer
local function targetIsBoss()
  if not UnitExists("target") then return false end
  local classification = UnitClassification("target")
  if ns.IsSecret(classification) then return false end
  if classification == "worldboss" then return true end
  local level = UnitLevel("target")
  return not ns.IsSecret(level) and level == -1 and classification == "elite"
end

X.On("PLAYER_TARGET_CHANGED", function()
  if not inInstance() or UnitAffectingCombat("player") then return end
  if targetIsBoss() then Reminders.Fire("bossTargeted", { instance = true }) end
end)
