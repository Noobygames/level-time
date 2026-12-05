-- Crits (LT-573), Classic Era: Kampflog zählt Treffer und Heilungen des Spielers, Crit-Quote, Höchstwert je Bereich,
-- Rekord des Charakters; die Einblendung kommt nur, wenn ein früherer Rekord übertroffen wird.
local CritCounter = addon.CritCounter
local Stats = addon.Stats
local L = addon.L
local PLAYER = "Player-1-0001"

wow.state.guid = PLAYER
wow.login({ level = 20 })
expect("Era: Kampflog-Pfad", CritCounter.Source(), "combatlog")

local function fire(subevent, source, ...)
  wow.state.combatLog = { wow.state.now, subevent, false, source, "Ich", 0, 0, "Creature-9", "Eber", 0, 0, ... }
  wow.fire("COMBAT_LOG_EVENT_UNFILTERED")
end
local function swing(amount, crit, source) fire("SWING_DAMAGE", source or PLAYER, amount, 0, 1, 0, 0, 0, crit) end
local function spell(amount, crit, source, name)
  fire("SPELL_DAMAGE", source or PLAYER, 133, name or "Feuerball", 4, amount, 0, 0, 0, 0, 0, crit)
end
local function heal(amount, crit) fire("SPELL_HEAL", PLAYER, 2061, "Blitzheilung", 2, amount, 0, 0, crit) end
local function get(counter) return Stats.Get(Stats.LEVEL, counter) end

-- Aus: nichts gezählt
swing(100, true)
expect("aus: nichts", get(Stats.CRIT_HITS), 0)

addon.Set("showCrits", true)
addon.Set("alertCritRecord", true)
addon.Set("alertStyle", "banner")

swing(100, nil)
expect("Treffer ohne Crit: Kandidat", get(Stats.CRIT_CANDIDATES), 1)
expect("kein Crit", get(Stats.CRIT_HITS), 0)
swing(150, true)
expect("Crit gezählt", get(Stats.CRIT_HITS), 1)
expect("Höchstwert", get(Stats.CRIT_MAX_DAMAGE), 150)
expect("erster Crit: Rekord ohne Einblendung", LevelTimerNotice:IsShown(), false)
expect("Rekord Betrag", addon.character.critRecord.damage.amount, 150)
expect("Rekord Nahkampf", addon.character.critRecord.damage.spell, L.CRIT_MELEE)

-- Fremde Quelle zählt nicht
swing(999, true, "Player-1-0002")
spell(999, true, "Pet-1-0003")
expect("fremde Quelle ignoriert", get(Stats.CRIT_HITS), 1)
expect("fremde Quelle kein Kandidat", get(Stats.CRIT_CANDIDATES), 2)

-- Zauber, kein Crit; niedrigerer Crit ändert Rekord nicht
spell(300, nil)
spell(120, true)
expect("Zauber-Crit gezählt", get(Stats.CRIT_HITS), 2)
expect("Höchstwert bleibt", get(Stats.CRIT_MAX_DAMAGE), 150)
expect("Rekord bleibt", addon.character.critRecord.damage.amount, 150)

-- Heil-Crit: erster ohne Einblendung, höherer mit
heal(400, nil)
heal(500, true)
expect("Heil-Crit gezählt", get(Stats.CRIT_HEALS), 1)
expect("Heil-Höchstwert", get(Stats.CRIT_MAX_HEAL), 500)
expect("erster Heil-Crit ohne Einblendung", LevelTimerNotice:IsShown(), false)
expect("Quote: Crits / Treffer", get(Stats.CRIT_CANDIDATES), 6)

-- Neuer Rekord schlägt den alten: Einblendung mit Zaubername
spell(2000, true, nil, "Feuerball")
expect("Rekord neu", addon.character.critRecord.damage.amount, 2000)
expect("Rekord Zauber", addon.character.critRecord.damage.spell, "Feuerball")
expectTrue("Einblendung", LevelTimerNotice:IsShown())
expect("Einblendungstext", LevelTimerNotice.title:GetText(), string.format(L.ALERT_CRIT_RECORD, CritCounter.RecordText("damage")))
addon.Alerts.Clear()
heal(900, true)
expect("Heil-Rekord Text", LevelTimerNotice.title:GetText(), string.format(L.ALERT_CRIT_RECORD_HEAL, CritCounter.RecordText("heal")))

-- Anzeige: Zeilen
local crits
for _, stat in ipairs(addon.STAT_LINES) do if stat.setting == "showCrits" then crits = stat end end
expect("Zeile Crits", crits.rows[1].value(Stats.LEVEL), "5")
expect("Zeile Quote", crits.rows[2].value(Stats.LEVEL), "63%")  -- 5 von 8
expect("Zeile höchster Crit", crits.rows[3].value(Stats.LEVEL), addon.Format.Number(2000))

-- Geheime Werte: kein Fehler, kein Crit-Höchstwert
swing(wow.SECRET, true)
expect("geheimer Betrag: Crit gezählt", get(Stats.CRIT_HITS), 4)
expect("geheimer Betrag: Höchstwert bleibt", get(Stats.CRIT_MAX_DAMAGE), 2000)
expect("keine Lua-Fehler", #wow.errors, 0)

-- Höchstwert in der Session auch, Summe der Historie nimmt das Maximum
expect("Session-Höchstwert", Stats.Get(Stats.SESSION, Stats.CRIT_MAX_DAMAGE), 2000)
expect("Summe nimmt Maximum", addon.History.Summarize({
  { counters = { critMaxDamage = 5 } }, { counters = { critMaxDamage = 9 } } }).counters.critMaxDamage, 9)

-- Era liest Beträge aus dem Kampflog: Höchstwert und Rekord bleiben
expect("Era: Beträge", addon.CritCounter.HasAmounts(), true)
expectTrue("Zeile Crit-Rekord", addon.WindowModel.IsRowAvailable("ROW_CRIT_RECORD"))
