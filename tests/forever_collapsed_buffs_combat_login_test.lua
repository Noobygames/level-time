-- LT-659, WoW Forever: Login im Kampf (Auren gesperrt) baut keinen Aura-Container; erst nach der Sperre
local CollapsedBuffs = addon.CollapsedBuffs
BuffFrame = CreateFrame("Frame", "BuffFrame", UIParent)
BuffFrame.IsExpanded = function() return false end
wow.state.aurasSecret = true
wow.state.combatLockdown = true
wow.login()
wow.update(1)
expect("im Kampf nicht gebaut", #(wow.state.auraContainers or {}), 0)
wow.state.aurasSecret = false
wow.state.combatLockdown = false
wow.update(1)
expect("danach gebaut", #(wow.state.auraContainers or {}), 1)
expectTrue("Zustand gebaut", CollapsedBuffs.ContainerState().built)
expect("keine Fehler", #wow.errors, 0)
