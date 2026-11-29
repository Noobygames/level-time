-- Rekord "beste Session-XP/h" verlangt 30 Minuten gewertete Zeit: mit xpRateWithoutAfk zählt AFK-Zeit nicht mit, sonst
-- entstünde aus 40 Minuten AFK und 2 Minuten Abgaben ein Rekord, den niemand mehr schlägt (LT-529).
local TimeBreakdown = addon.TimeBreakdown
local Stats = addon.Stats
local Records = addon.PersonalRecords
local Experience = addon.Experience

wow.login({ level = 10, xp = 0, xpMax = 100000, playedSeconds = 0 })
addon.Set("xpRateWithoutAfk", true)

wow.state.afk = true
TimeBreakdown.Update(1)                         -- Wechsel in AFK
for _ = 1, 40 do TimeBreakdown.Update(60) end   -- 40 Minuten AFK
wow.advance(40 * 60)
wow.state.afk = false
TimeBreakdown.Update(1)
wow.advance(120)
Stats.Increment(Stats.XP_GAINED, 5000)
expectTrue("rohe Session-Zeit über der Grenze", addon.Session.GetSeconds() > 30 * 60)
expectTrue("gewertete Zeit darunter", Experience.ScopeRateSeconds(Stats.SESSION) < 30 * 60)
wow.update(61)
expect("kein Rekord aus zwei gewerteten Minuten", Records.Get(Records.BEST_SESSION_RATE), nil)

-- Ohne die Einstellung zählt die ganze Session-Zeit
addon.Set("xpRateWithoutAfk", false)
wow.update(61)
expectTrue("volle Zeit: Rekord gespeichert", Records.Get(Records.BEST_SESSION_RATE) ~= nil)

-- LT-555: ein vor LT-529 gespeicherter Rekord wird beim Login einmal verworfen, andere Arten bleiben
addon.PersonalRecords.Offer(Records.BIGGEST_GAIN, 5000)
LevelTimerStatsDB.personalRecordsVersion = nil
wow.login()
expect("alter Session-Rekord verworfen", Records.Get(Records.BEST_SESSION_RATE), nil)
expect("größter Gewinn bleibt", Records.Get(Records.BIGGEST_GAIN).value, 5000)
Records.Offer(Records.BEST_SESSION_RATE, 1234)
wow.login()
expect("nur einmal", Records.Get(Records.BEST_SESSION_RATE).value, 1234)
expect("keine Lua-Fehler", #wow.errors, 0)
