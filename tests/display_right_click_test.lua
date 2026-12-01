-- Roadmap 404: Rechtsklick auf eine Anzeige öffnet außerhalb des Edit-Modus deren Unterseite der Einstellungen
-- (zentral in Lib/Frames.lua); ein zweiter Rechtsklick schließt sie. Die Einblendung bleibt klickdurchlässig.
wow.login()
local options = addon.OptionsWindow
local Frames = addon.Frames

local function rightClick(frame)
  frame._scripts.OnMouseUp(frame, "RightButton")
end

local cases = {
  { id = "main", tab = "OPTIONS_TAB_MAIN", sub = "OPTIONS_PAGE_WINDOW" },
  { id = "splitList", tab = "OPTIONS_TAB_STREAM_SPEEDRUN", sub = "OPTIONS_PAGE_SPLIT_LIST" },
  { id = "levelUp", tab = "OPTIONS_TAB_HINTS", sub = "OPTIONS_PAGE_LEVEL_UP" },
  { id = "flight", tab = "OPTIONS_TAB_HINTS", sub = "COMFORT_PAGE_TRAVEL" },
  { id = "lootRolls", tab = "OPTIONS_TAB_DUNGEONS", sub = "OPTIONS_PAGE_LOOT_ROLLS" },
  { id = "routeReplay", tab = "OPTIONS_TAB_STREAM_SPEEDRUN", sub = "OPTIONS_PAGE_ROUTE_REPLAY" },
}
for _, case in ipairs(cases) do
  local frame = Frames.Get(case.id).frame
  expectTrue(case.id .. ": nimmt die Maus", frame:IsMouseEnabled())
  rightClick(frame)
  expect(case.id .. ": Einstellungen offen", LevelTimerOptions:IsShown(), true)
  local tab, sub = options.CurrentPage()
  expect(case.id .. ": Reiter", tab, case.tab)
  expect(case.id .. ": Unterseite", sub, case.sub)
  rightClick(frame)
  expect(case.id .. ": zweiter Rechtsklick schließt", LevelTimerOptions:IsShown(), false)
end

-- Andere Seite offen: Rechtsklick springt um statt zu schließen
addon.ShowOptionsPage("OPTIONS_PAGE_COMPARE")
rightClick(LevelTimerFrame)
local _, sub = options.CurrentPage()
expect("springt auf die Seite des Fensters", sub, "OPTIONS_PAGE_WINDOW")
expect("bleibt offen", LevelTimerOptions:IsShown(), true)
LevelTimerOptions:Hide()

-- Linksklick tut das nicht; Level-Reiter gibt den Rechtsklick weiter
LevelTimerFrame._scripts.OnMouseUp(LevelTimerFrame, "LeftButton")
expect("Linksklick öffnet nichts", LevelTimerOptions:IsShown(), false)

-- LT-561: Shift+Rechtsklick auf das Hauptfenster startet ohne Rückfrage eine neue Session statt der Einstellungen
local function printed(text)
  for _, line in ipairs(wow.printed) do
    if line:find(text, 1, true) then return true end
  end
  return false
end
local startedAt = addon.character.currentSession.startedAt
wow.advance(5)
wow.state.shiftDown = true
rightClick(LevelTimerFrame)
wow.state.shiftDown = false
expect("Shift: keine Einstellungen", LevelTimerOptions:IsShown(), false)
expectTrue("Shift: neue Session", addon.character.currentSession.startedAt ~= startedAt)
expectTrue("Shift: Chatzeile", printed(addon.L.NEW_SESSION_STARTED))
expectTrue("Bedienhinweis nennt Shift+Rechtsklick",
  Frames.ActionsText("main"):find(addon.L.FRAME_ACTION_NEW_SESSION, 1, true) ~= nil)

-- Einblendung: kein Mausziel (klickdurchlässig)
expect("Einblendung nimmt keine Maus", LevelTimerAlert:IsMouseEnabled(), false)

-- Im Edit-Modus gehört der Rechtsklick dem Menü der Fläche, nicht der Anzeige
addon.EditMode.Enter()
rightClick(LevelTimerFrame)
expect("Edit-Modus: keine Einstellungen", LevelTimerOptions:IsShown(), false)
addon.EditMode.Leave()

expect("keine Fehler", #wow.errors, 0)
