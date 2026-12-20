-- LT-810: Ragefireabgrund hat keinen festen Endboss; der Lauf gilt erst nach dem letzten der vier Bosse als
-- abgeschlossen, auch wenn Bazzalan (letzter der Bossliste) vor Jergosh fällt
local Bosses = addon.InstanceBosses
local FLINTAUGE, TARAGAMAN, JERGOSH, BAZZALAN = 2732, 2733, 2734, 2735

wow.login({ level = 15, xp = 0, xpMax = 100000 })
wow.state.instance = { name = "Ragefireabgrund", type = "party", difficulty = 1, mapID = 389, maxPlayers = 5 }
wow.fire("PLAYER_ENTERING_WORLD")
local run = addon.Instances.GetCurrentRun()

local completedBy = {}
Bosses.OnCompleted(function(_, encounterID) completedBy[#completedBy + 1] = encounterID end)

for _, id in ipairs({ FLINTAUGE, TARAGAMAN, BAZZALAN }) do
  wow.fire("ENCOUNTER_END", id, "Boss", 1, 5, 1)
end
expect("Fortschritt nach Bazzalan", Bosses.ProgressText(run), "3/4")
expectTrue("Bazzalan schließt nicht ab, solange Jergosh lebt", not addon.InstanceRuns.IsCompleted(run))
expect("keine Abschlussmeldung vor Jergosh", #completedBy, 0)

wow.fire("ENCOUNTER_END", JERGOSH, "Jergosh", 1, 5, 1)
expectTrue("Jergosh als letzter Boss schließt ab", addon.InstanceRuns.IsCompleted(run))
expect("eine Abschlussmeldung", #completedBy, 1)
expect("Abschluss durch Jergosh", completedBy[1], JERGOSH)
expectTrue("Bazzalan ist in diesem Lauf kein Endboss", not Bosses.IsEndBoss(run, BAZZALAN))
expectTrue("Jergosh ist der abschließende Kill", Bosses.IsEndBoss(run, JERGOSH))

-- Andere Dungeons behalten den festen Endboss der Liste
expect("Todesminen: Endboss bleibt fest", Bosses.IsEndBoss({ mapID = 36, difficultyID = 1, bosses = "" },
  Bosses.EndBoss(Bosses.List(36, 1))), true)
