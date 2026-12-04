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
