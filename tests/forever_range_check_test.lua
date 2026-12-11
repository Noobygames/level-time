-- Abstandsanzeige /lt range (UnitDistanceSquared, auch in der Kampfsperre lesbar)
local RangeCheck = addon.RangeCheck

wow.login({ level = 60 })
wow.state.inRaid = true
wow.state.groupSize = 4
wow.state.units.raid1 = { name = "Ich" }
wow.state.units.raid2 = { name = "Nah", distance = 6 }
wow.state.units.raid3 = { name = "Fern", distance = 25 }
wow.state.units.raid4 = { name = "Geheim", distance = wow.SECRET }

expect("anfangs aus", RangeCheck.frame:IsShown(), false)
SlashCmdList["LEVELTIMER"]("range")
expectTrue("an", RangeCheck.frame:IsShown())
expect("nur der Nahe in 10 m (Geheim ignoriert)", RangeCheck.Text(), "Nah (6 m)")

wow.state.combatLockdown = true
SlashCmdList["LEVELTIMER"]("range 30")
expect("Kampfsperre, 30 m: sortiert", RangeCheck.Text(), "Nah (6 m)\nFern (25 m)")

wow.state.units.raid2.distance = 50
wow.state.units.raid3.distance = 40
RangeCheck.Update()
expect("niemand zu nah ", RangeCheck.Text(), "Niemand zu nah")

SlashCmdList["LEVELTIMER"]("range 500")
expect("ungültiger Abstand ändert nichts", RangeCheck.frame:IsShown(), true)
SlashCmdList["LEVELTIMER"]("range")
expect("aus", RangeCheck.frame:IsShown(), false)
