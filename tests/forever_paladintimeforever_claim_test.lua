-- Paladin Time Forever neben Cooldown Time, Paladin: das Klassen-Addon zeigt das Set, Cooldown Time nichts mehr.
wow.login({ class = "PALADIN" })
wow.advance(1)
wow.update(1)
expect("CT beansprucht von", cooldownTime.ClassSets.ClaimedBy(), "Paladin Time Forever")
expect("CT: keine Zauber", #cooldownTime.ClassSets.ForPlayer("cooldowns"), 0)
expectTrue("PTF: Zauber", #paladinTime.ClassSets.ForPlayer("cooldowns") > 10)
expect("nicht ausgeschaltet", #(wow.disabledAddOns or {}), 0)
expect("keine Fehler", #wow.errors, 0)
