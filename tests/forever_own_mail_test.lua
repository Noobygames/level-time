-- WoW Forever: Post an und von eigenen Charakteren ("Vorname Nachname") ist kein Verdienst und keine Ausgabe, auch in
-- anderer Schreibweise; ein Fremder mit gleichem Vornamen zählt.
local Stats = addon.Stats
wow.login({ name = "Arthas", surname = "Menethil", realm = "Forever", money = 100000 })
LevelTimerStatsDB.characters["Jaina-Forever"] = { name = "Jaina", surname = "Prachtmeer", realm = "Forever" }
wow.fire("MAIL_SHOW")

local function spent() return Stats.Get(Stats.SESSION, Stats.SPENT_OTHER) end
local function send(recipient, money, postage)
  wow.advance(10)
  wow.state.sendMailMoney, wow.state.postage = money, postage or 0
  SendMail(recipient)
  wow.fire("PLAYER_MONEY")
end

send("Jaina Prachtmeer", 50000, 30)
expect("eigener Twink: nur das Porto", spent(), 30)
send("jaina prachtmeer", 1000)
expect("Schreibweise egal", spent(), 30)
send("Jaina Anders", 1000)
expect("Fremde mit gleichem Vornamen", spent(), 1030)
send("Jaina", 1000)
expect("nur der Vorname ist nicht der Twink", spent(), 2030)

wow.advance(10)
wow.state.inbox = { { sender = "Jaina Prachtmeer", subject = "Gold", money = 500, canReply = true },
  { sender = "Jaina Anders", subject = "Gold", money = 700, canReply = true } }
TakeInboxMoney(1)
wow.fire("PLAYER_MONEY")
wow.advance(10)
expect("Gold vom Twink ist kein Verdienst", Stats.Get(Stats.SESSION, Stats.MONEY_EARNED), 0)
TakeInboxMoney(2)
wow.fire("PLAYER_MONEY")
wow.advance(10)
expect("Gold einer Fremden schon", Stats.Get(Stats.SESSION, Stats.MONEY_EARNED), 700)
expect("keine Lua-Fehler", #wow.errors, 0)
