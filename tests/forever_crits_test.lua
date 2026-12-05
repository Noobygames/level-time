-- Crits (LT-573), WoW Forever: kein lesbares Kampflog, UNIT_COMBAT zählt nur eindeutig eigene Treffer (allein, ohne
-- Begleiter, kurz nach dem eigenen Schlag oder Zauber); geheime Beträge zählen, aber ohne Höchstwert und Rekord.
local CritCounter = addon.CritCounter
local Stats = addon.Stats

wow.state.spellNames[133] = "Feuerball"
wow.login({ level = 20 })
expect("Forever: UNIT_COMBAT-Pfad", CritCounter.Source(), "unitcombat")
local function get(counter) return Stats.Get(Stats.LEVEL, counter) end

wow.state.units.target = { name = "Eber" }
wow.fire("PLAYER_SWING", 2, 0)
wow.fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 100, 1)
expect("aus: nichts", get(Stats.CRIT_HITS), 0)

addon.Set("showCrits", true)

-- Schlag, Treffer ohne Crit, Crit
wow.fire("PLAYER_SWING", 2, 0)
wow.fire("UNIT_COMBAT", "target", "WOUND", "", 80, 1)
wow.fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 160, 1)
expect("Crit gezählt", get(Stats.CRIT_HITS), 1)
expect("Kandidaten", get(Stats.CRIT_CANDIDATES), 2)
expect("lesbarer Betrag: Höchstwert", get(Stats.CRIT_MAX_DAMAGE), 160)
expect("Rekord Zauber leer (Nahkampf)", addon.character.critRecord.damage.spell, addon.L.CRIT_MELEE)

-- Fehlschlag, Ausweichen: kein Kandidat; Schaden auf den Spieler: ignoriert
wow.fire("UNIT_COMBAT", "target", "WOUND", "MISS", 0, 1)
wow.fire("UNIT_COMBAT", "player", "WOUND", "CRITICAL", 50, 1)
expect("Fehlschlag kein Kandidat", get(Stats.CRIT_CANDIDATES), 2)
expect("Schaden auf den Spieler ignoriert", get(Stats.CRIT_HITS), 1)

-- Zauber: Name für den Rekord
wow.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 133)
wow.fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 300, 1)
expect("Zauber-Crit", get(Stats.CRIT_HITS), 2)
expect("Zaubername im Rekord", addon.character.critRecord.damage.spell, "Feuerball")

-- Selbstheilung zählt, Heilung auf das Ziel nicht
wow.fire("UNIT_COMBAT", "player", "HEAL", "CRITICAL", 200, 1)
expect("Selbstheil-Crit", get(Stats.CRIT_HEALS), 1)
wow.fire("UNIT_COMBAT", "target", "HEAL", "CRITICAL", 200, 1)
expect("Heilung auf das Ziel nie eindeutig", get(Stats.CRIT_HEALS), 1)

-- Außerhalb des Zeitfensters
wow.advance(5)
wow.fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 999, 1)
expect("außerhalb des Fensters", get(Stats.CRIT_HITS), 2)

-- Gruppe, Begleiter: nichts
wow.fire("PLAYER_SWING", 2, 0)
wow.state.inGroup = true
wow.fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 999, 1)
expect("in der Gruppe nicht", get(Stats.CRIT_HITS), 2)
wow.state.inGroup = false
wow.state.units.pet = { name = "Wolf" }
wow.fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 999, 1)
expect("mit Begleiter nicht", get(Stats.CRIT_HITS), 2)
wow.state.units.pet = nil

-- Geheimer Betrag: gezählt, aber kein Höchstwert, kein Rekord
local record = addon.character.critRecord.damage.amount
wow.fire("PLAYER_SWING", 2, 0)
wow.fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", wow.SECRET, 1)
expect("geheim: Crit gezählt", get(Stats.CRIT_HITS), 3)
expect("geheim: Höchstwert bleibt", get(Stats.CRIT_MAX_DAMAGE), 300)
expect("geheim: Rekord bleibt", addon.character.critRecord.damage.amount, record)
local sample = CritCounter.LastSample()
expect("Probe: Betrag geheim", sample.amountSecret, true)
expect("Probe: zugeordnet", sample.attributed, true)
expect("keine Lua-Fehler", #wow.errors, 0)

-- Beträge sind im Kampf geheim: Höchstwert/Rekord-Zeilen und die Rekord-Einblendung gibt es auf Forever nicht
expect("Forever: keine Beträge", CritCounter.HasAmounts(), false)
expect("keine Zeile Höchster Crit", addon.WindowModel.IsRowAvailable("ROW_CRIT_MAX"), false)
expect("keine Zeile Crit-Rekord", addon.WindowModel.IsRowAvailable("ROW_CRIT_RECORD"), false)
expectTrue("Crit-Zeile bleibt", addon.WindowModel.IsRowAvailable("ROW_CRITS"))
