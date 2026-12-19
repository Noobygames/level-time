-- Rolle des Spielers in der Gruppe (Ansagen für Heiler: Mana, Kontrollverlust).
--   GroupRole.Role()                     "TANK", "HEALER", "DAMAGER" (UnitGroupRolesAssigned), sonst nil (keine Rolle, geheim)
--   GroupRole.IsHealerInGroupInstance()  Rolle Heiler (UnitGroupRolesAssigned), in einem Dungeon oder Schlachtzug
--                                        und in einer Gruppe, die man anschreiben kann (GroupChat.PartyChannel)
local _, ns = ...

local GroupRole = {}
ns.GroupRole = GroupRole

local HEALER = "HEALER"
local GROUP_INSTANCES = { party = true, raid = true }

function GroupRole.Role()
  if not UnitGroupRolesAssigned then return nil end
  local role = UnitGroupRolesAssigned("player")
  if ns.IsSecret(role) or role == "NONE" then return nil end
  return role
end

function GroupRole.IsHealer()
  if not UnitGroupRolesAssigned then return false end
  local role = UnitGroupRolesAssigned("player")
  return not ns.IsSecret(role) and role == HEALER
end

function GroupRole.IsHealerInGroupInstance()
  if not GroupRole.IsHealer() then return false end
  local inInstance, instanceType = IsInInstance()
  return inInstance and GROUP_INSTANCES[instanceType] == true and ns.GroupChat.PartyChannel() ~= nil
end
