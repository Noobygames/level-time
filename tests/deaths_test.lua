-- Tode, Zeit tot/als Geist und Kills pro Tod.
local Stats = addon.Stats
local DeathCounter = addon.DeathCounter

wow.login()
expect("Kills/Tod ohne Tod", DeathCounter.GetKillsPerDeath(Stats.LEVEL), nil)

wow.fire("CHAT_MSG_COMBAT_XP_GAIN", "Wolf stirbt, Ihr bekommt 100 Erfahrung.")
wow.fire("CHAT_MSG_COMBAT_XP_GAIN", "Wolf stirbt, Ihr bekommt 100 Erfahrung.")

wow.state.dead = true
wow.fire("PLAYER_DEAD")
wow.advance(30)
wow.fire("PLAYER_ALIVE")  -- Geist freigelassen, noch nicht lebendig
wow.fire("PLAYER_DEAD")   -- doppeltes Event
expectNear("laufende Zeit tot", DeathCounter.GetDeadSeconds(Stats.LEVEL), 30)

wow.advance(60)
wow.state.dead = false
wow.fire("PLAYER_UNGHOST")

expect("ein Tod", Stats.Get(Stats.LEVEL, Stats.DEATHS), 1)
expectNear("Zeit tot gesamt", DeathCounter.GetDeadSeconds(Stats.LEVEL), 90)
expect("Kills pro Tod", DeathCounter.GetKillsPerDeath(Stats.LEVEL), 2)

wow.advance(100)
expectNear("lebendig: Zeit läuft nicht weiter", DeathCounter.GetDeadSeconds(Stats.LEVEL), 90)

-- Wiederbelebung im Ladebildschirm ohne PLAYER_ALIVE/PLAYER_UNGHOST: Tot-Zeit endet, der nächste Tod zählt (LT-519)
wow.state.dead = true
wow.fire("PLAYER_DEAD")
wow.advance(10)
wow.state.dead = false
wow.fire("PLAYER_ENTERING_WORLD", false, false)
wow.advance(50)
expectNear("Ladebildschirm beendet die Tot-Zeit", DeathCounter.GetDeadSeconds(Stats.LEVEL), 100)
wow.state.dead = true
wow.fire("PLAYER_DEAD")
expect("nächster Tod zählt", Stats.Get(Stats.LEVEL, Stats.DEATHS), 3)
