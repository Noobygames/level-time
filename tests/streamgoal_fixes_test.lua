-- LT-818: Historie löschen, Paket-Links, Fertigkeitsnamen, Regeln, Level-Obergrenze, Checkliste, Bearbeiten, Fallen.
local Goals = streamGoal.Goals
local Packs = streamGoal.Packs
local L = streamGoal.L

SKILL_RANK_UP = "Your skill in %s has increased to %d."
-- wie Forever: nur C_SkillInfo, keine globalen GetSkillLineInfo
local skillLines = {
  { name = "Weapon Skills", isHeader = true, rank = 0 },
  { name = "Two-Handed Swords", isHeader = false, rank = 99 },
  { name = "Swords", isHeader = false, rank = 40 },
}
C_SkillInfo = {
  GetNumSkillLines = function() return #skillLines end,
  GetSkillLineInfo = function(index) return skillLines[index] end,
}
wow.login({ level = 58 })

local function clear()
  local list = {}
  for _, goal in ipairs(Goals.Active()) do list[#list + 1] = goal end
  for _, goal in ipairs(list) do Goals.Cancel(goal.id) end
end

-- Fertigkeit: exakter Name vor "enthält", Stand aus C_SkillInfo
local swords = Goals.Create("skill", { skill = "Swords" }, 100)
expect("Fertigkeit: Name", swords.params.skill, "Swords")
expect("Fertigkeit: Startstand", swords.progress, 40)
wow.fire("CHAT_MSG_SKILL", "Your skill in Two-Handed Swords has increased to 100.")
expect("andere Fertigkeit zählt nicht", swords.progress, 40)
wow.fire("CHAT_MSG_SKILL", "Your skill in Swords has increased to 41.")
expect("eigene Fertigkeit zählt", swords.progress, 41)
clear()

-- Quest-Link in Paketen wird zur ID
Goals.Create("quest", { mode = "ids", input = "|cffffff00|Hquest:123:20|h[Kill 5 Wolves]|h|r" })
Packs.Save("Q")
clear()
local name = Packs.Import(Packs.Export("Q"))
expect("Paket angelegt", Packs.Apply(name), 1)
expect("eine Quest mit der ID aus dem Link", tostring(table.concat(Goals.Active()[1].params.quests, ",")), "123")
clear()

-- interne Werte und falsche Typen aus fremdem Text
local bad = Packs.Import(Packs.Encode("Bad", {
  { kind = "item", params = { item = "6948", boss = true }, target = 1 },
  { kind = "dungeon", params = { mode = "tour", doneInstances = "abc" }, target = 2 },
}))
local count = Packs.Apply(bad)
expect("Item mit falschem Boss abgelehnt", count, 1)
expectTrue("Dungeon-Karte ohne Lua-Fehler", pcall(Goals.Body, Goals.Active()[1]))
clear()

-- Level-Obergrenze (60)
expect("über dem Höchstlevel", select(2, Goals.Create("level", {}, 63)), string.format(L.SG_ERR_LEVEL_CAP, 60))
expect("Paket: drei Ziele", Packs.Apply("hardcore"), 3)
expect("Regel auf Höchstlevel begrenzt", Goals.Active()[1].target, 60)
expect("Level auf Höchstlevel begrenzt", Goals.Active()[2].target, 60)
clear()

-- tägliche Regel ohne Level: gehalten = geschafft
local rule = Goals.Create("rule", { rule = "nodeath" }, nil, { repeatPeriod = "daily" })
wow.advance(86400)
wow.update(60)
expect("Regel gehalten", rule.status, "done")
expect("Serie fortgeführt", Goals.Active()[1].recur.streak, 1)
clear()
Goals.ClearHistory()

-- Historie löschen lässt Bingo-Felder und wartende Wiederholungen stehen
local premade = streamGoal.Pool.PREMADE
streamGoal.Pool.PREMADE = {}
for i = 1, 9 do streamGoal.Library.AddText("Feld " .. i) end
local board = streamGoal.Bingo.CreateBoard(3)
Goals.Step(board.params.cells[1], 1)
Goals.Step(board.params.cells[2], 1)
local daily = Goals.Create("custom", { text = "daily" }, nil, { repeatPeriod = "daily" })
Goals.Step(daily.id, 1)
Goals.ClearHistory()
expect("Bingo-Felder bleiben", streamGoal.Bingo.DoneCount(board), 2)
Goals.Step(board.params.cells[3], 1)
expect("Reihe vollendet", board.status, "done")
wow.advance(86400)
wow.update(60)
expectTrue("tägliches Ziel wieder da", Goals.Active()[1] and Goals.Active()[1].recur ~= nil)
clear()

-- beendete Scheine verdrängen keine älteren echten Ziele
Goals.ClearHistory()
streamGoal.db.goals = {}
local oldest = Goals.Create("custom", { text = "alt" })
Goals.Cancel(oldest.id)
local max = Goals.MAX_HISTORY
Goals.MAX_HISTORY = 5
local closed = streamGoal.Bingo.CreateBoard(3)
Goals.Cancel(closed.id)
expectTrue("älteres echtes Ziel bleibt", Goals.Get(oldest.id) ~= nil)
expect("Grenze eingehalten", #Goals.History(), 5)
Goals.MAX_HISTORY = max
streamGoal.Pool.PREMADE = premade

-- Checkliste: offenes Teilziel = kein Abschluss per Klick; beim Abbrechen wieder eigenständig
local list = Goals.Create("checklist", { text = "A" })
local sub = Goals.Create("custom", { text = "sub" }, 5)
streamGoal.Checklist.Attach(list, sub)
Goals.Step(list.id, 1)
expect("keine Nachfrage", streamGoal.ClickStep.Click(list, false), "stepped")
Goals.Cancel(list.id)
local other = Goals.Create("checklist", { text = "B" })
expect("Teilziel wieder wählbar", streamGoal.Checklist.Candidates(other)[1], sub)
Goals.Cancel(other.id)
expect("Paket speichern nimmt es mit", Packs.Save("Sub"), nil)
clear()

-- Bearbeiten: nur die Frist ändert sich, Fraktion nicht sichtbar
local listed = true
C_Reputation = {
  GetNumFactions = function() return listed and 1 or 0 end,
  GetFactionDataByIndex = function()
    return { name = "Stormwind", reaction = 5, currentStanding = 4000, isHeader = false }
  end,
}
local rep = Goals.Create("reputation", { mode = "standing", standing = 6, faction = "Stormwind" })
listed = false
expect("Frist ändern", Goals.Edit(rep, { mode = "standing", standing = 6, faction = "Stormwind" }, nil,
  { deadline = "2h", deadlineMode = "real" }, { deadline = true }), nil)
expectTrue("Frist gesetzt", rep.deadline ~= nil)
clear()

-- geleerter Zähler wird gemeldet
local counter = Goals.Create("custom", { text = "count" }, 5)
expect("leerer Zähler", Goals.Edit(counter, { text = "count" }, nil, {}, {}), L.SG_ERR_AMOUNT)
clear()

-- Ladebildschirm ist kein Sturz
local fall = Goals.Create("moment", { mode = "fall" }, 1)
wow.state.falling = true
wow.update(0.1)
wow.advance(6)
wow.state.falling = false
wow.fire("PLAYER_ENTERING_WORLD", false, false)
wow.update(0.1)
expect("kein Sturz durch das Portal", fall.status, "active")
