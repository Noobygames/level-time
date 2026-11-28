-- Kill-Zähler im Tooltip (LT-447): archivierte Kills stehen je Name im Charakter (archivedKills) und werden beim Umzug
-- ins Archiv mitgeschrieben; das Archiv wird nur einmal je Charakter gezählt, nicht in jeder Sitzung gelesen.
local Journal, Archive, MobKills = addon.Journal, addon.JournalArchive, addon.MobKills
Archive.INBOX_MAX, Archive.KEEP_RECENT = 5, 2
local reads = { n = 0 }
local realEntries = Archive.Entries
Archive.Entries = function(...)
  reads.n = reads.n + 1
  return realEntries(...)
end

wow.login({ level = 10 })
for _ = 1, 4 do Journal.AddKill(Journal.PVE, "Wolf") end
expect("erster Tooltip zählt", MobKills.Count("Wolf"), 4)
expect("Archiv einmal gezählt", reads.n, 1)
expectTrue("Tabelle gemerkt", type(addon.character.archivedKills) == "table")
for _ = 1, 4 do Journal.AddKill(Journal.PVE, "Wolf") end
Journal.AddKill(Journal.PVE, "Bär")

-- Nächste Sitzung: der volle Eingang zieht um, die Zählung zieht mit; der Tooltip liest das Archiv nicht mehr
wow.logout()
wow.login({ level = 10 })
expect("Eingang gekürzt", #addon.character.killLog, Archive.KEEP_RECENT)
expect("archivierte Wölfe gemerkt", addon.character.archivedKills.Wolf, 7)
reads.n = 0
expect("Summe aus Tabelle und Eingang", MobKills.Count("Wolf"), 8)
expect("Bär im Eingang", MobKills.Count("Bär"), 1)
expect("Archiv nicht gelesen", reads.n, 0)
Journal.AddKill(Journal.PVE, "Wolf")
expect("neuer Kill zählt sofort", MobKills.Count("Wolf"), 9)
expect("keine Fehler", #wow.errors, 0)
