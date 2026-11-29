-- Aktuelle XP/h: Rate über die letzten 15 Minuten.
local RecentXpRate = addon.RecentXpRate
local Stats = addon.Stats

wow.login({ level = 10 })
expect("direkt nach Login: noch keine Rate", RecentXpRate.Get(), nil)

-- 10 min lang 100 XP/min = 6000 XP/h
for _ = 1, 20 do
  wow.advance(30)
  Stats.Increment(Stats.XP_GAINED, 50)
  RecentXpRate.Sample()
end
expectNear("gleichmäßig", RecentXpRate.Get(), 6000, 1)

-- Danach 15 min nichts (Flugroute): Fenster enthält nur noch die Pause
for _ = 1, 30 do
  wow.advance(30)
  RecentXpRate.Sample()
end
expectNear("nach Pause: 0", RecentXpRate.Get(), 0, 1)
local average = addon.Experience.CalculateRate(Stats.Get(Stats.SESSION, Stats.XP_GAINED), 25 * 60)
expectTrue("Durchschnitt reagiert langsamer", average > 2000)

-- Wieder 5 min leveln: Rate steigt sofort
for _ = 1, 10 do
  wow.advance(30)
  Stats.Increment(Stats.XP_GAINED, 100)
  RecentXpRate.Sample()
end
expectNear("Erholung sichtbar", RecentXpRate.Get(), 1000 / 900 * 3600, 50)

-- Neue Session setzt den XP-Zähler auf 0: Rate bleibt richtig, nie negativ
wow.advance(1)
addon.StartNewSession()
expectTrue("nach neuer Session nicht negativ", RecentXpRate.Get() >= 0)
expectNear("Zuwächse bleiben", RecentXpRate.Get(), 1000 / 900 * 3600, 50)
wow.advance(30)
Stats.Increment(Stats.XP_GAINED, 100)
RecentXpRate.Sample()
expectTrue("neue XP zählen", RecentXpRate.Get() > 1000 / 900 * 3600)

-- Zwei neue Sessions in derselben Sekunde (gleiches startedAt): der Zähler der zweiten zählt wieder ab 0 (LT-523)
local beforeDouble = RecentXpRate.Get()
addon.StartNewSession()
Stats.Increment(Stats.XP_GAINED, 500)
RecentXpRate.Sample()
addon.StartNewSession()
expectTrue("zweite Session derselben Sekunde: kein negativer Zuwachs", RecentXpRate.Get() > beforeDouble)
