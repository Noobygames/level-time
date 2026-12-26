-- Questreste in den Taschen (Roadmap 352): Gegenstände abgegebener/abgebrochener Quests als Vorschlag beim Händler
-- und im Hinweis "Taschen fast voll"; Gegenstände, die eine offene Quest braucht, bleiben außen vor.
local L = addon.L
local QuestLeftovers = addon.QuestLeftovers

wow.state.questLog = {
  { questID = 70, title = "Fackeln", specialItem = { "|cffffffff|Hitem:5000::::|h[Fackel]|h|r", 134000 } },
  { questID = 71, title = "Pelze", objectives = { { text = "Pelz: 1/5", finished = false } } },
}
wow.state.bags = { [0] = {
  { itemID = 5000, stackCount = 1 },
  { itemID = 6000, stackCount = 3 },
  { itemID = 7000, stackCount = 2 },
} }

wow.login({ level = 12 })
-- Gelernt: 6000 gehört zu 72 (abgegeben gleich), 7000 zu 72 und zur offenen 71
LevelTimerStatsDB.questMobs = {
  [72] = { [1] = { mobs = {}, items = { [6000] = 2, [7000] = 2 }, itemNames = { [6000] = "Zahnrad", [7000] = "Pelz" } } },
  [71] = { [1] = { mobs = {}, items = { [7000] = 2 }, itemNames = { [7000] = "Pelz" } } },
}
addon.Set("questLeftovers", true)
wow.update(2)  -- Quest-Items im Log merken
wow.fire("QUEST_LOG_UPDATE")

wow.fire("QUEST_TURNED_IN", 72, 100, 0)
wow.fire("QUEST_REMOVED", 70)  -- abgebrochen: das Quest-Item bleibt übrig
wow.state.sellPrices = {}
local found = QuestLeftovers.InBags()
expect("zwei Reste", #found, 2)
expect("Pelz bleibt (offene Quest braucht ihn)", addon.character.questLeftovers[7000], nil)
expect("Text", QuestLeftovers.Text(), "Item 5000, Zahnrad (3)")

-- Beim Händler: Hinweis
wow.fire("MERCHANT_SHOW")
local shown = false
for _, line in ipairs(wow.printed) do
  if line:find(string.format(L.QUEST_LEFTOVERS, "Item 5000, Zahnrad (3)"), 1, true) then shown = true end
end
expectTrue("Hinweis beim Händler", shown)

-- Verkauft: vergessen
wow.state.bags[0][2] = nil
expect("verkauft: ein Rest", #QuestLeftovers.InBags(), 1)
expect("vergessen", addon.character.questLeftovers[6000], nil)
expect("Taschen-Zusatz", QuestLeftovers.BagsHint(), string.format(L.QUEST_LEFTOVERS_SHORT, "Item 5000"))

-- Eigene Müll-Markierung: Alt+Rechtsklick auf den Taschenplatz
wow.state.bags[0][4] = { itemID = 8000, stackCount = 1 }
wow.state.sellPrices[8000] = 25
local slotButton = CreateFrame("Button")
slotButton.GetBagID = function() return 0 end
slotButton.GetID = function() return 4 end
ContainerFrameItemButton_OnModifiedClick(slotButton, "RightButton")
expect("ohne Alt: keine Markierung", QuestLeftovers.IsMarked(8000), false)
wow.state.altDown = true
ContainerFrameItemButton_OnModifiedClick(slotButton, "LeftButton")
expect("Linksklick: keine Markierung", QuestLeftovers.IsMarked(8000), false)
ContainerFrameItemButton_OnModifiedClick(slotButton, "RightButton")
wow.state.altDown = false
expectTrue("Alt+Rechtsklick markiert", QuestLeftovers.IsMarked(8000))
expect("markiert zählt als Rest", #QuestLeftovers.InBags(), 2)

-- Löschen: nur Reste ohne Verkaufswert, erst nach Bestätigung
MerchantFrame = CreateFrame("Frame")
local function deleteButton()
  return wow.findFrame(function(frame) return rawget(frame, "_parent") == MerchantFrame end)
end
expect("unbekannter Preis: nicht löschbar", #QuestLeftovers.Deletable(), 0)
wow.fire("MERCHANT_SHOW")
expect("nichts zu löschen: kein Knopf", deleteButton(), nil)
wow.state.sellPrices[5000] = 0
wow.fire("MERCHANT_SHOW")
expectTrue("Löschknopf am Händlerfenster", deleteButton() ~= nil and deleteButton():IsShown())
expect("Knopf beschriftet", deleteButton().label._text, L.QUEST_LEFTOVERS_DELETE)
deleteButton()._scripts.OnClick(deleteButton(), "LeftButton")
expect("Knopf fragt nach", wow.popup and wow.popup.name, "LEVELTIMER_DELETE_LEFTOVERS")
wow.popup = nil
local deletable = QuestLeftovers.Deletable()
expect("nur ohne Verkaufswert löschbar", #deletable, 1)
expect("das ist die Fackel", deletable[1].itemID, 5000)
QuestLeftovers.ConfirmDelete()
expect("Rückfrage", wow.popup and wow.popup.name, "LEVELTIMER_DELETE_LEFTOVERS")
expect("noch da vor der Bestätigung", wow.state.bags[0][1] ~= nil, true)
-- Tasche ändert sich zwischen Rückfrage und "Ja": der Platz hält etwas anderes, ein neuer wertloser Rest kam dazu
local torch, confirmed = wow.state.bags[0][1], wow.popup.data
addon.character.junkMarks[9000] = true
wow.state.sellPrices[9000] = 0
wow.state.bags[0][1] = { itemID = 9000, stackCount = 1 }
wow.state.bags[0][5] = torch
StaticPopupDialogs[wow.popup.name].OnAccept(nil, confirmed)
expect("anderer Gegenstand am bestätigten Platz bleibt", wow.state.bags[0][1].itemID, 9000)
expect("nicht bestätigter Platz bleibt", wow.state.bags[0][5], torch)
wow.state.bags[0][1], wow.state.bags[0][5] = torch, nil
addon.character.junkMarks[9000] = nil
-- Eine offene Quest braucht den Gegenstand inzwischen
LevelTimerStatsDB.questMobs[71][1].items[5000] = 2
wow.fire("QUEST_LOG_UPDATE")
StaticPopupDialogs[wow.popup.name].OnAccept(nil, confirmed)
expect("von offener Quest gebraucht: bleibt", wow.state.bags[0][1], torch)
LevelTimerStatsDB.questMobs[71][1].items[5000] = nil
wow.fire("QUEST_LOG_UPDATE")
StaticPopupDialogs[wow.popup.name].OnAccept(nil, confirmed)
expect("Fackel gelöscht", wow.state.bags[0][1], nil)
wow.fire("MERCHANT_SHOW")
expect("alles gelöscht: Knopf weg", deleteButton():IsShown(), false)
expect("markierter Gegenstand bleibt", wow.state.bags[0][4].itemID, 8000)

-- LT-439: Funktion aus -> die Markierung wirkt nicht, der Schrottverkauf lässt den Gegenstand liegen
addon.Set("questLeftovers", false)
addon.Set("autoSellJunk", true)
wow.fire("MERCHANT_SHOW")
wow.runTimers()
expect("Funktion aus: markierter Gegenstand bleibt", wow.state.bags[0][4].itemID, 8000)
wow.fire("MERCHANT_CLOSED")
addon.Set("questLeftovers", true)

-- Schrottverkauf nimmt markierte Gegenstände mit
addon.Set("autoSellJunk", true)
wow.fire("MERCHANT_SHOW")
expect("markiert verkauft", wow.state.bags[0][4], nil)
addon.Set("autoSellJunk", false)

addon.Set("questLeftovers", false)
expect("aus: kein Zusatz", QuestLeftovers.BagsHint(), nil)
expect("Fehler?", #wow.errors, 0)

-- LT-817: was eine Quest im Log noch braucht (auch erfülltes, nicht abgegebenes Ziel), wird weder verkauft noch zum
-- Löschen oder Verkaufen angeboten
wow.state.questLog = { { questID = 38, title = "Westfalleintopf",
  objectives = { { text = "Murlocauge: 3/3", finished = true, type = "item" } } } }
wow.state.bags = { [0] = { { itemID = 730, itemName = "Murlocauge", quality = 1, stackCount = 3 } } }
wow.state.sellPrices = { [730] = 13 }
addon.character.junkMarks, addon.character.questLeftovers = { [730] = true }, {}
addon.Set("questLeftovers", true)
addon.Set("autoSellJunk", true)
wow.fire("QUEST_LOG_UPDATE")
wow.fire("MERCHANT_SHOW")
wow.runTimers()
expectTrue("von offener Quest gebraucht: nicht verkauft", wow.state.bags[0][1] ~= nil)
expect("nicht vorgeschlagen", #QuestLeftovers.InBags(), 0)
wow.state.sellPrices[730] = 0
expect("nicht löschbar", #QuestLeftovers.Deletable(), 0)
wow.state.questLog = {}
wow.fire("QUEST_LOG_UPDATE")
expect("ohne die Quest wieder löschbar", #QuestLeftovers.Deletable(), 1)
addon.Set("autoSellJunk", false)
expect("keine Fehler", #wow.errors, 0)
