-- Dungeon Guide: öffnet beim Betreten einer neuen Kopie mit Trash- und Bossseiten; "Nicht mehr anzeigen" und /lt guide
local Guide, Window = addon.DungeonGuide, addon.DungeonGuideWindow
local DEADMINES = { name = "Die Todesminen", type = "party", difficulty = 1, mapID = 36, maxPlayers = 5 }
local STOCKADE = { name = "Das Verlies", type = "party", difficulty = 1, mapID = 34, maxPlayers = 5 }

local NAMES = { [36] = "Die Todesminen", [34] = "Das Verlies" }
function GetRealZoneText(mapID) return NAMES[mapID] or ("Instanz " .. tostring(mapID)) end

local function enter(instance)
  wow.state.instance = nil
  wow.fire("PLAYER_ENTERING_WORLD")
  wow.state.instance = instance
  wow.fire("PLAYER_ENTERING_WORLD")
end

wow.login({ level = 20, xp = 0, xpMax = 10000 })
expect("verfügbar in Forever", Guide.IsAvailable(), true)
enter(DEADMINES)
expectTrue("öffnet beim Betreten", Window.IsShown())
local escape = false
for _, name in ipairs(UISpecialFrames) do escape = escape or name == "LevelTimerDungeonGuide" end
expectTrue("mit ESC schließbar", escape)
local index, pages, name = Window.Current()
expect("Instanzname", name, "Die Todesminen")
expect("erste Seite Trash", pages[1].trash, true)
expectTrue("Trash mit Mechaniken", #pages[1].units > 0 and pages[1].units[1].mechanics ~= nil)
expect("je Boss eine Seite", #pages, 1 + #addon.InstanceBosses.List(36, 1))
local vanCleef, sneed
for _, page in ipairs(pages) do
  if page.units[1].npcID == 639 then vanCleef = page end
  if page.units[#page.units].npcID == 643 then sneed = page end
end
expectTrue("VanCleef mit Porträt-NPC und Tipps", vanCleef and vanCleef.units[1].mechanics ~= nil)
expect("Schredder (ohne Encounter) vor Sneed auf seiner Seite", sneed and sneed.units[1].npcID, 642)
expect("Start auf der ersten Seite mit Infos", index, 1)
Window.ShowPage(99)
expect("Blättern bleibt in den Grenzen", (Window.Current()), #pages)

-- Nicht mehr anzeigen: nächste Kopie öffnet nichts, /lt guide trotzdem
Window.Hide()
addon.Set("dungeonGuideAuto", false)
enter(STOCKADE)
expect("aus: öffnet nicht", Window.IsShown(), false)
SlashCmdList.LEVELTIMER("guide")
expectTrue("/lt guide öffnet", Window.IsShown())
expect("Verlies", select(3, Window.Current()), "Das Verlies")
SlashCmdList.LEVELTIMER("guide")
expect("/lt guide schließt wieder", Window.IsShown(), false)

-- Draußen: Vorauswahl nach Level (Level 20: Die Todesminen 15-25 mit dem höchsten Mindestlevel der passenden)
wow.state.instance = nil
wow.fire("PLAYER_ENTERING_WORLD")
Window.Hide()
expectTrue("draußen öffnet die Vorauswahl", Guide.Show(true) == false and (SlashCmdList.LEVELTIMER("guide") or true))
expectTrue("Fenster offen", Window.IsShown())
local list = Guide.Dungeons()
for i = 2, #list do expectTrue("nach Level sortiert", list[i - 1].minLevel <= list[i].minLevel) end
local fitting
for _, d in ipairs(list) do if d.minLevel <= 20 and 20 <= d.maxLevel then fitting = d.mapID end end
expect("Vorauswahl passend", select(4, Window.Current()), fitting)
expect("Vorauswahl = SuggestedMapID", Guide.SuggestedMapID(), fitting)

-- Anderen Dungeon per Auswahlliste und per Name
Guide.ShowMap(36)
expect("Dungeon gewechselt", select(4, Window.Current()), 36)
SlashCmdList.LEVELTIMER("guide Verlies")
expect("/lt guide Name", select(3, Window.Current()), "Das Verlies")
addon.Dropdown.Close()

-- Tooltip nur mit Titel (Blättern-Knöpfe): Mauskontakt ohne Lua-Fehler
local titleOnly = CreateFrame("Button")
addon.Widgets.AttachTooltip(titleOnly, function() return "Titel" end)
titleOnly._scripts.OnEnter(titleOnly)
expect("Tooltip nur mit Titel ohne Fehler", #wow.errors, 0)

-- Teilen: Knopf je Gegner postet Name und Mechaniken in den Gruppenchat, Folgezeilen im Sekundentakt
local L = addon.L
Guide.ShowMap(36)
local _, deadmines = Window.Current()
for pageNo, page in ipairs(deadmines) do
  if page.units[1].npcID == 639 then Window.ShowPage(pageNo) end
end
local boss = deadmines[(Window.Current())].units[1]
local shareLines = addon.GuideShare.Messages(boss)
expect("Kopf plus je Mechanik eine Zeile", #shareLines, 1 + #boss.mechanics)
expect("Kopf nennt den Gegner", shareLines[1], string.format(L.GUIDE_SHARE_HEADER, boss.name))
expectTrue("Zeile ohne Symbol und Farbe", not shareLines[2]:find("|T", 1, true) and not shareLines[2]:find("**", 1, true))
expect("Gegner ohne Mechaniken: nichts zu teilen", addon.GuideShare.Messages({ name = "X" }), nil)

wow.sentChat = {}
expectTrue("Knopf Teilen", wow.click(L.GUIDE_SHARE))
expect("allein: nichts gesendet", #wow.sentChat, 0)
expectTrue("allein: Hinweis", wow.printed[#wow.printed]:find(L.GUIDE_SHARE_NO_GROUP, 1, true) ~= nil)

wow.state.inGroup = true
expectTrue("in der Gruppe teilen", wow.click(L.GUIDE_SHARE))
expect("erste Zeile sofort", #wow.sentChat, 1)
expect("an die Gruppe", wow.sentChat[1].chatType, "PARTY")
expectTrue("mit Präfix und Name", wow.sentChat[1].message:find(boss.name, 1, true) ~= nil)
for _ = 2, #shareLines do wow.update(1.1) end
expect("alle Zeilen gesendet", #wow.sentChat, #shareLines)
wow.update(5)
expect("danach nichts mehr", #wow.sentChat, #shareLines)
wow.state.inGroup = false
expect("Teilen ohne Lua-Fehler", #wow.errors, 0)

-- LT-569: das Dungeonbild nimmt Platz vom Bildlauf, das Fenster behält seine Höhe
local guidePanel = _G[addon.GlobalName("DungeonGuide")]
expect("Guide-Fenster behält seine Höhe mit Banner", guidePanel:GetHeight(), 520)

-- LT-588: Position rechts, Kampf klappt auf den Kopf zusammen, Seite teilen, Seitenliste, Banner nur auf Seite 1
expect("Standardposition rechts", select(1, addon.Frames.GetPosition("dungeonGuide")), "RIGHT")
Guide.ShowMap(36)
Window.ShowPage(1)
wow.fire("PLAYER_REGEN_DISABLED")
expectTrue("Kampf: eingeklappt", Window.IsCollapsed())
expectTrue("Kampf: nur der Kopf", guidePanel:GetHeight() < 100)
wow.fire("PLAYER_REGEN_ENABLED")
expectTrue("Kampfende: wieder aufgeklappt", not Window.IsCollapsed())
expect("Kampfende: volle Höhe", guidePanel:GetHeight(), 520)
Window.Hide()
wow.fire("PLAYER_REGEN_DISABLED")
expectTrue("geschlossen bleibt zu: nicht eingeklappt", not Window.IsCollapsed())
wow.fire("PLAYER_REGEN_ENABLED")

Guide.ShowMap(36)
Window.ShowPage(1)
wow.sentChat = {}
wow.state.inGroup = true
local pageLines = addon.GuideShare.PageMessages(select(2, Window.Current())[1].units)
expectTrue("Seite teilen: Zeilen aller Gegner", pageLines ~= nil and #pageLines > 1)
expectTrue("Knopf Seite teilen", wow.click(L.GUIDE_SHARE))
expect("Seite teilen: erste Zeile sofort", #wow.sentChat, 1)
for _ = 2, #pageLines do wow.update(1.1) end
expect("Seite teilen: alle Zeilen", #wow.sentChat, #pageLines)
wow.state.inGroup = false

-- Klick auf den Seitentitel: Liste aller Seiten, besiegte Bosse markiert, Auswahl blättert
local listed
local realOpen = addon.Dropdown.Open
addon.Dropdown.Open = function(_, options) listed = options end
local _, allPages = Window.Current()
allPages[2].units[1].killed = true
Window.PageButton():GetScript("OnClick")(Window.PageButton())
addon.Dropdown.Open = realOpen
expect("Seitenliste: alle Seiten", #listed.entries, #allPages)
expectTrue("Seitenliste: besiegter Boss markiert", listed.entries[2].text:find(L.DUNGEON_GUIDE_KILLED, 1, true) ~= nil)
expectTrue("Seitenliste: unbesiegte ohne Markierung", not listed.entries[1].text:find(L.DUNGEON_GUIDE_KILLED, 1, true))
listed.onPick(3)
expect("Auswahl blättert", (Window.Current()), 3)
expect("Seitenliste ohne Lua-Fehler", #wow.errors, 0)

-- Menü "…": Einstellungen öffnen springt auf die Guide-Seite der Einstellungen
local menuOptions
addon.Dropdown.Open = function(_, options) menuOptions = options end
Window.MenuButton():GetScript("OnClick")(Window.MenuButton())
addon.Dropdown.Open = realOpen
expect("Menü: zwei Einträge", #menuOptions.entries, 2)
local shownPage
local realShow = addon.ShowOptionsPage
addon.ShowOptionsPage = function(page) shownPage = page end
menuOptions.onPick(menuOptions.entries[2].key)
addon.ShowOptionsPage = realShow
expect("Menü: öffnet die Guide-Seite", shownPage, "OPTIONS_PAGE_DUNGEON_GUIDE")

-- Forever-Schlachtzüge (LT-759, LT-763): Hyjal und Hügelgrabtiefen haben Bossseiten mit Mechaniken
for mapID, minBosses in pairs({ [2981] = 10, [3052] = 9 }) do
  expectTrue("Schlachtzug " .. mapID .. " geöffnet", Guide.ShowMap(mapID))
  local _, raidPages = Window.Current()
  local withTips = 0
  for _, page in ipairs(raidPages) do
    for _, unit in ipairs(page.units) do
      if unit.mechanics and #unit.mechanics > 0 then withTips = withTips + 1 end
    end
  end
  expectTrue("Schlachtzug " .. mapID .. ": Bosse mit Tipps", withTips >= minBosses)
end
expect("Schlachtzüge ohne Fehler", #wow.errors, 0)

-- Dungeon Guide v2 (LT-764): Bossleiste, Rollenfilter, Sortierung
Guide.ShowMap(36)
local _, dmPages = Window.Current()
local strip = Window.StripButtons()
local shownButtons = 0
for _, button in ipairs(strip) do if button:IsShown() then shownButtons = shownButtons + 1 end end
expect("Bossleiste: ein Knopf je Seite", shownButtons, #dmPages)
strip[3]:GetScript("OnClick")(strip[3])
expect("Klick auf Leistenknopf springt", (Window.Current()), 3)

Guide.ShowMap(2981)
local _, hyPages = Window.Current()
local bossWithTips
for pageNo, page in ipairs(hyPages) do
  local kinds = {}
  for _, mechanic in ipairs(page.units[1] and page.units[1].mechanics or {}) do kinds[mechanic[2]] = true end
  if kinds.tank and kinds.interrupt or kinds.tank and kinds.dispel then bossWithTips = bossWithTips or pageNo end
end
expectTrue("Hyjal: Boss mit Tank- und Schadens-/Heilertipps", bossWithTips ~= nil)
Window.ShowPage(bossWithTips)
expectTrue("Hyjal: aktuelle Seite sichtbar", Window.StripButtons()[bossWithTips]:IsShown())
addon.Set("dungeonGuideRole", "all")
Window.ShowPage(bossWithTips)
local allRows = #Window.Rows()
expect("Alle: eine Zeile je Mechanik", allRows, #hyPages[bossWithTips].units[1].mechanics)
addon.Set("dungeonGuideRole", "tank")
Window.ShowPage(bossWithTips)
local tankRows = #Window.Rows()
expectTrue("Tank-Filter blendet Zeilen aus", tankRows > 0 and tankRows < allRows)
addon.Set("dungeonGuideRole", "all")
Window.ShowPage(bossWithTips)
local firstKind = hyPages[bossWithTips].units[1].mechanics
local order = addon.MechanicTips.ORDER
local lastPos = 0
for _, row in ipairs(Window.Rows()) do
  local text = row.kindName
  local pos
  for position, kind in ipairs(order) do
    if addon.L["MECHANIC_" .. kind:upper()] == text then pos = position end
  end
  expectTrue("Zeilen nach Typ sortiert", pos ~= nil and pos >= lastPos)
  lastPos = pos
end
-- Gruppenköpfe gehören zur Liste: Typname nicht am Seitenkopf (lag sonst als Text hinter dem Pfeil "<" und als Farbstreifen
-- am linken Rand des Kopfs)
local kindLabels = {}
for _, kind in ipairs(order) do kindLabels[addon.L["MECHANIC_" .. kind:upper()]] = true end
local groupName = wow.findFrame(function(frame)
  return rawget(frame, "_text") and kindLabels[frame._text] and frame:IsShown()
end)
expectTrue("Gruppenkopf mit Typname", groupName ~= nil)
expectTrue("Typname im Gruppenkopf der Liste", groupName and groupName:GetParent():GetHeight() < 40)
expectTrue("Hyjal ohne Fehler", firstKind ~= nil and #wow.errors == 0)

-- LT-802: Hinweisleiste im Kampf: Boss des laufenden Encounters (sonst gewählte Seite), Trash nichts, abschaltbar
local Hints = addon.DungeonCombatHints
wow.state.instance = DEADMINES
wow.fire("PLAYER_ENTERING_WORLD")
Guide.ShowMap(36)
Window.ShowPage(1)  -- Trash
wow.fire("PLAYER_REGEN_DISABLED")
expect("Trash: keine Leiste", Hints.IsShown(), false)
wow.fire("PLAYER_REGEN_ENABLED")
wow.fire("PLAYER_REGEN_DISABLED")
wow.startEncounter(2747, "Edwin VanCleef")
local hintRows, hintTitle = Hints.Rows()
expectTrue("Boss-Encounter: Leiste mit Tipps", Hints.IsShown() and #hintRows >= 1 and #hintRows <= 3)
expectTrue("Titel = Boss", hintTitle ~= nil and hintTitle ~= "")
expect("Guide klappt zusammen", Window.IsCollapsed(), true)
wow.endEncounter(2747, "Edwin VanCleef")
wow.fire("PLAYER_REGEN_ENABLED")
expect("Kampfende: Leiste weg", Hints.IsShown(), false)
for pageNumber, page in ipairs(select(2, Window.Current())) do
  if page.units[1] and page.units[1].npcID == 639 then Window.ShowPage(pageNumber) end
end
wow.fire("PLAYER_REGEN_DISABLED")
expectTrue("gewählte Bossseite ohne Encounter: Leiste", Hints.IsShown())
addon.Set("dungeonCombatHints", false)
expect("Einstellung aus: Leiste weg", Hints.IsShown(), false)
addon.Set("dungeonCombatHints", true)
wow.fire("PLAYER_REGEN_ENABLED")
expect("keine Fehler (LT-802)", #wow.errors, 0)
