-- Neue Session im Tod, Belohnungs-Vergleich mit Zweihänder bzw. ohne Fernkampfplatz und Schwierigkeitswechsel zwischen
-- zwei Kopien derselben Instanz.
local Stats, Instances = addon.Stats, addon.Instances
wow.login({ level = 22, xp = 0, xpMax = 100000 })

-- Totzeit gehört in die alte Session
wow.advance(100)
wow.state.dead = true
wow.fire("PLAYER_DEAD")
wow.advance(600)
addon.Session.StartNew()
local old = addon.character.sessionHistory[1]
expect("Totzeit in der alten Session", old.counters.deadSeconds, 600)
expect("neue Session ohne Totzeit", addon.DeathCounter.GetDeadSeconds(Stats.SESSION), 0)
wow.advance(60)
wow.state.dead = false
wow.fire("PLAYER_ALIVE")
expect("nur die Zeit danach", Stats.Get(Stats.SESSION, Stats.DEAD_SECONDS), 60)

-- Zweihänder: der leere Nebenhand-Platz ist kein Gewinn
local function link(id) return "|cnIQ2:|Hitem:" .. id .. "::::|h[Item " .. id .. "]|h|r" end
wow.state.questChoices = { link(1), link(2) }
wow.state.itemIcons = { [1] = 1, [2] = 2, [8] = 8, [9] = 9 }
wow.state.equipLocs = { [1] = "INVTYPE_CHEST", [2] = "INVTYPE_SHIELD", [8] = "INVTYPE_CHEST", [9] = "INVTYPE_2HWEAPON" }
wow.state.itemLevels = { [1] = 28, [2] = 18, [8] = 20, [9] = 30 }
wow.state.equipped = { [5] = link(8), [16] = link(9) }
local index, gain = addon.QuestRewards.BestUpgrade(2, false)
expect("Brust statt Schild", index, 1)
expect("Gewinn der Brust", gain, 8)

-- Ohne Fernkampfplatz ersetzt ein Bogen die Waffenhand
C_PaperDollInfo = { IsRangedSlotShown = function() return false end }
wow.state.equipLocs[2] = "INVTYPE_RANGED"
wow.state.equipLocs[9] = "INVTYPE_WEAPON"
wow.state.itemLevels[2] = 20
wow.state.questChoices = { link(2) }
expect("Bogen gegen die bessere Waffe", addon.QuestRewards.BestUpgrade(1, false), nil)
C_PaperDollInfo = nil

-- Normal, heroisch, zurück in die normale Kopie
local function enter(difficulty)
  wow.state.instance = difficulty and { name = "Burg", type = "party", difficulty = difficulty } or nil
  wow.fire("PLAYER_ENTERING_WORLD")
end
enter(nil)
enter(1)
wow.advance(100)
enter(nil)
wow.advance(10)
enter(2)
wow.advance(200)
enter(nil)
wow.advance(10)
enter(1)
local run = Instances.GetCurrentRun()
expect("offen ist der normale Lauf", run.difficultyID, 1)
expect("mit seiner Zeit", Instances.GetRunSeconds(run), 100)
local log = addon.character.instanceLog
expect("heroisch beendet", log[#log] and log[#log].difficultyID, 2)
expect("mit seiner Zeit (heroisch)", log[#log] and log[#log].seconds, 200)
expect("keine Lua-Fehler", #wow.errors, 0)
