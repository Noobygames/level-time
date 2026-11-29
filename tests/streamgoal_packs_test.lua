-- Level Time Goals, Roadmap 301: fertige Pakete, eigene Pakete aus laufenden Zielen, Teilen und Importieren.
local Goals = streamGoal.Goals
local Packs = streamGoal.Packs
local L = streamGoal.L

wow.login({ level = 10 })

-- Fertiges Paket: Ziele relativ zum Level
SlashCmdList.STREAMGOAL("pack hardcore")
expect("drei Ziele angelegt", #Goals.Active(), 3)
expect("Regel bis Level 20", Goals.Active()[1].target, 20)
expect("Level 15", Goals.Active()[2].target, 15)
expect("Meldung", wow.printed[#wow.printed], "|cfff4c95dLevel Time Goals:|r "
  .. string.format(L.SG_CHAT_PACK_APPLIED, 3, L.SG_PACK_HARDCORE))

-- Kein Platz: nichts angelegt
SlashCmdList.STREAMGOAL("pack selffound")
SlashCmdList.STREAMGOAL("pack explorer")
expect("kein Platz für drei weitere", #Goals.Active(), 6)
expect("Meldung Platz", wow.printed[#wow.printed]:find(string.format(L.SG_ERR_PACK_ROOM, 3, 0), 1, true) ~= nil, true)

-- Eigenes Paket aus den laufenden Zielen (Eingaben vor prepare, z.B. Quest-Kette als Text)
for _, goal in ipairs(Goals.Active()) do Goals.Cancel(goal.id) end
SlashCmdList.STREAMGOAL("add quest 101 102")
SlashCmdList.STREAMGOAL("add custom 3 Drei Wölfe")
SlashCmdList.STREAMGOAL("deadline " .. Goals.Active()[2].id .. " 2h")
expect("ohne Namen", Packs.Save(" "), L.SG_ERR_PACK_NAME)
expect("Name eines fertigen Pakets", Packs.Save("hardcore"), L.SG_ERR_PACK_NAME)

SlashCmdList.STREAMGOAL("")
expectTrue("Reiter Sammlung", wow.click(L.SG_TAB_COLLECTION))
expect("Pakete zuerst", streamGoal.CollectionView.Section(), "packs")
expect("Teilen eigener Ziele nur dort", streamGoal.CollectionView.shareOwnButton:IsShown(), false)
streamGoal.CollectionView.nameBox:SetText("Wolfstag")
expectTrue("Speichern", wow.click(L.SG_PACK_SAVE))
local saved = StreamGoalDB.packs["Wolfstag"]
expectTrue("Paket gespeichert", saved ~= nil and #saved.goals == 2)
expect("Eingabe der Kette", saved.goals[1].params.input, "101 102")
expect("Frist als Eingabe", saved.goals[2].extras.deadline, "7200s")

-- Teilen und Importieren (ein Import für Pakete und eigene Ziele)
expectTrue("Teilen-Knopf", wow.click(L.SG_PACK_SHARE))
SlashCmdList.STREAMGOAL("import")
SlashCmdList.STREAMGOAL("pack import")
local text = Packs.Export("Wolfstag")
expect("Paket ohne Kennung eigener Ziele", select(3, Packs.Decode(text)), false)
expect("Text mit Kennung", text:sub(1, 9), "LT1:goals")
expect("kein |", text:find("|", 1, true), nil)
Packs.Delete("Wolfstag")
expect("Unsinn wird abgelehnt", select(2, Packs.Import("LT1:goals:quatsch")), L.SG_ERR_IMPORT)
local name = Packs.Import(text)
expect("Name aus dem Text", name, "Wolfstag")

-- LT-467: Farb- und Symbolcodes in Paketname, Boss-Name und Checkliste fallen beim Einlesen weg
local coded = Packs.Encode("|TInterface/Icons/x:16|tBunt", {
  { kind = "dungeon", params = { boss = "|cffff0000Edwin|r", mode = "boss" }, target = 1 },
  { kind = "checklist", params = { text = "|TInterface/Icons/x:16|tEins;Zwei" } },
})
expect("Paketname ohne Codes", Packs.Import(coded), "TInterface/Icons/x:16tBunt")
local codedGoals = StreamGoalDB.packs["TInterface/Icons/x:16tBunt"].goals
expect("Boss ohne Codes", codedGoals[1].params.boss, "cffff0000Edwinr")
expect("Checkliste ohne Codes", codedGoals[2].params.text:find("|", 1, true), nil)
Packs.Delete("TInterface/Icons/x:16tBunt")

-- LT-468: Zielwert muss endlich und über 0 sein; Einträge mit falschem Typ brechen Titel und Prüfung nicht ab
for _, target in ipairs({ -5, 0, math.huge }) do
  expect("Zielwert " .. tostring(target) .. " abgelehnt",
    Packs.Decode(Packs.Encode("Kaputt", { { kind = "kills", params = { source = "any" }, target = target } })), nil)
end
local brokenItem = { kind = "checklist", params = { text = true } }
expect("Titel fällt auf die Art zurück", streamGoal.Pool.Title(brokenItem), L.SG_KIND_CHECKLIST)
expect("Prüfung meldet einen Fehlertext", Goals.Check("checklist", brokenItem.params), L.SG_ERR_IMPORT)

-- LT-459: ein zweiter Import überschreibt nicht, zu viele Ziele und zu viele Pakete werden gemeldet
expect("gleicher Name: freier Name", Packs.Import(text), "Wolfstag 2")
Packs.Delete("Wolfstag 2")
local many = {}
for _ = 1, Goals.MAX_ACTIVE + 1 do many[#many + 1] = { kind = "kills", params = { source = "any" }, target = 5 } end
expect("zu viele Ziele abgelehnt", select(2, Packs.Import(Packs.Encode("Viel", many))),
  string.format(L.SG_ERR_PACK_MANY, Goals.MAX_ACTIVE))
expect("nichts gespeichert", StreamGoalDB.packs["Viel"], nil)
local maxPacks = Packs.MAX_PACKS
Packs.MAX_PACKS = 1
expect("Paketgrenze", select(2, Packs.Import(text)), string.format(L.SG_ERR_PACK_FULL, 1))
Packs.MAX_PACKS = maxPacks

for _, goal in ipairs(Goals.Active()) do Goals.Cancel(goal.id) end
streamGoal.CollectionView.ApplyPack("Wolfstag")
expect("importiertes Paket angelegt", #Goals.Active(), 2)
expect("Kette wieder da", Goals.Active()[1].params.quests[2], 102)
expect("Frist wieder da", Goals.Active()[2].deadline.seconds, 7200)

-- Löschen mit Rückfrage
streamGoal.CollectionView.Render()
wow.click(L.SG_PACK_DELETE)
expect("fertige Pakete lassen sich nicht löschen", wow.popup, nil)
expectTrue("Löschen-Knopf", wow.click(L.SG_PACK_DELETE, true))
expect("Rückfrage", wow.popup.name, "STREAMGOAL_DELETE_PACK")
StaticPopupDialogs[wow.popup.name].OnAccept(nil, wow.popup.data)
expect("gelöscht", StreamGoalDB.packs["Wolfstag"], nil)
