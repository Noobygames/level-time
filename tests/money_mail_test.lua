-- LT-499: Post-Gold vom eigenen Charakter, zurückerstattete Gebote und Senden an eigene Charaktere sind weder
-- Einnahme noch Ausgabe; echte Auktionsverkäufe bleiben Einnahme.
local Stats = addon.Stats

wow.state.clock = os.time({ year = 2026, month = 10, day = 14, hour = 12 })
wow.login({ money = 100000 })
local twinKey = addon.Database.CharacterKey("Zwilling", addon.Database.RealmName())
LevelTimerStatsDB.characters[twinKey] = {}

local function income() return Stats.Get(Stats.SESSION, Stats.MONEY_EARNED) end
local function spent() return Stats.Get(Stats.SESSION, Stats.SPENT_OTHER) end

local function takeMail(mail)
  wow.state.inbox = { mail }
  wow.fire("MAIL_SHOW")
  TakeInboxMoney(1)
  wow.fire("PLAYER_MONEY")
  wow.fire("MAIL_CLOSED")
  wow.advance(10)
end

takeMail({ sender = "Zwilling", subject = "Gold", money = 500, canReply = true })
expect("eigener Twink: kein Einkommen", income(), 0)
takeMail({ sender = twinKey, subject = "Gold", money = 250 })
expect("eigener Twink mit Realm: kein Einkommen", income(), 0)
takeMail({ sender = "Auktionshaus", subject = "Überboten: Leinenstoff", money = 700 })
expect("Rückerstattung: kein Einkommen", income(), 0)
takeMail({ sender = "Auktionshaus", subject = "Auktion abgebrochen: Leinenstoff", money = 80 })
expect("abgebrochen: kein Einkommen", income(), 0)
takeMail({ sender = "Fremder", subject = "Danke", money = 300 })
expect("fremder Spieler: Einkommen", income(), 300)
expect("fremder Spieler: Post", Stats.Get(Stats.SESSION, Stats.INCOME_MAIL), 300)
takeMail({ sender = "Auktionshaus", subject = "Auktion erfolgreich: Leinenstoff", money = 900 })
expect("AH-Verkauf: Einkommen", income(), 1200)
expect("AH-Verkauf: als Post gebucht", Stats.Get(Stats.SESSION, Stats.INCOME_MAIL), 1200)

-- Senden an den eigenen Twink: Gold keine Ausgabe, Porto schon
wow.fire("MAIL_SHOW")
wow.state.sendMailMoney, wow.state.postage = 1000, 30
SendMail("Zwilling")
wow.fire("PLAYER_MONEY")
expect("Senden an Twink: nur Porto", spent(), 30)
wow.state.sendMailMoney, wow.state.postage = 400, 0
SendMail("Fremder")
wow.fire("PLAYER_MONEY")
expect("Senden an Fremde: Ausgabe", spent(), 430)
