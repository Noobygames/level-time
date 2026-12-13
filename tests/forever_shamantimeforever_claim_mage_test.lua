-- Shaman Time Forever und Cooldown Time zugleich, Spieler ist Magier: Cooldown Time zeigt wie gewohnt, das Klassen-Addon
-- bleibt still (keine Regeln, kein Schmuck, kein Hinweis).
local state = wow.state
wow.login({ class = "MAGE" })
wow.advance(1)
wow.update(1)

expect("CT zeigt Zauber", #cooldownTime.ClassSets.ForPlayer("cooldowns") > 0, true)
expect("CT nicht beansprucht", cooldownTime.ClassSets.ClaimedBy(), nil)
expect("STF: keine Regeln", #shamanTime.AuraRules.ForPlayer(), 0)
expect("STF: keine Zauber", #shamanTime.ClassSets.ForPlayer("cooldowns"), 0)
state.equippedIds = { [13] = 1234 }
local function hasSlot(ns)
  for _, e in ipairs(ns.CooldownBar.BuildEntries()) do if e.kind == "slot" then return true end end
  return false
end
expect("STF zeigt keinen Schmuck", hasSlot(shamanTime), false)
for _, line in ipairs(wow.printed) do
  expectTrue("kein Hinweis auf das Klassen-Addon", not line:find("Shaman Time Forever", 1, true))
end
expect("keine Fehler", #wow.errors, 0)
