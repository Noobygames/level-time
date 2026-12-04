-- LT-572: Ehre in Classic Era über die Chatmeldungen
local Stats = addon.Stats
wow.login()
expect("Pfad Chat", addon.HonorCounter.Source(), "chat")
wow.fire("CHAT_MSG_COMBAT_HONOR_GAIN", "Grimbar stirbt, ehrenhafter Sieg Rang: Gefreiter (Geschätzte Ehrenpunkte: 12)")
expect("Sieg gezählt", Stats.Get(Stats.SESSION, Stats.HONOR_GAINED), 12)
wow.fire("CHAT_MSG_COMBAT_HONOR_GAIN", "Euch wurden 82 Ehrenpunkte zuerkannt.")
expect("Bonus gezählt", Stats.Get(Stats.SESSION, Stats.HONOR_GAINED), 94)
wow.fire("CURRENCY_DISPLAY_UPDATE", 1792, 500, 50)
expect("Währung ignoriert", Stats.Get(Stats.SESSION, Stats.HONOR_GAINED), 94)
