-- Paladin Time Forever bei einem Magier: bleibt still und schaltet sich für diesen Charakter aus; Cooldown Time zeigt normal.
wow.login({ class = "MAGE" })
wow.advance(1)
wow.update(1)
expect("PTF: keine Regeln", #paladinTime.AuraRules.ForPlayer(), 0)
expectTrue("CT zeigt Zauber", #cooldownTime.ClassSets.ForPlayer("cooldowns") > 0)
expect("ausgeschaltet", wow.disabledAddOns[1][1], "PaladinTimeForever")
expect("keine Fehler", #wow.errors, 0)
