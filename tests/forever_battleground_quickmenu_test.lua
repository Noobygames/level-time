-- Schnellmenü am Schlachtfeld-Fenster (LT-627): Rechtsklick zeigt Schalter direkt am Fenster statt der Einstellungen.
local L = addon.L
local Display = battleTime.BattlegroundDisplay
local Menu = addon.QuickMenu
local state = wow.state

wow.login({ level = 20 })
addon.Set("bgDisplay", true)
addon.Set("bgDisplayQueue", true)
state.battlefieldQueues = { { status = "queued", mapName = "Warsongschlucht", waited = 65000, estimated = 180000 } }
wow.update(1)
expectTrue("Fenster sichtbar", Display.Shown())

local frame = addon.Frames.Get("battleground").frame
local function rightClick() frame._scripts.OnMouseUp(frame, "RightButton") end

expectTrue("Hinweis nennt das Schnellmenü", addon.Frames.ActionsText("battleground"):find(L.FRAME_ACTION_QUICKMENU, 1, true) ~= nil)
rightClick()
local menu = Menu.State()
expectTrue("Menü offen", menu.open)
expect("Einstellungen bleiben zu", LevelTimerOptions:IsShown(), false)
-- 5 Schalter, Vorschau, Ausblenden, Einstellungen
expect("Einträge", #menu.entries, 8)
expect("erster: Warteschlange", menu.entries[1].label, "BG_QUEUE_TOGGLE")
expectTrue("Warteschlange an", menu.entries[1].checked)
expectTrue("Fußzeile: Ausblenden", menu.entries[7].footer)
expectTrue("Trenner vor den Fußzeilen", menu.divider:IsShown())
expect("Schrift aus dem Theme", menu.entries[1].row.label._fontObject, addon.Theme.Font("body"))

-- Schalter ändert die Einstellung, das Menü bleibt offen
menu.entries[1].row._scripts.OnClick(menu.entries[1].row)
expect("Einstellung geändert", addon.db.bgDisplayQueue, false)
expectTrue("Menü bleibt offen", Menu.State().open)
expect("Haken weg", Menu.State().entries[1].checked, false)

-- Eigene Karte (Standard aus) lässt sich hier mit einem Klick einschalten
expect("vierter: eigene Karte", Menu.State().entries[4].label, "BG_MAP_HUD_TOGGLE")
expect("Karte anfangs aus", Menu.State().entries[4].checked, false)
Menu.State().entries[4].row._scripts.OnClick(Menu.State().entries[4].row)
expect("Karte eingeschaltet", addon.db.bgDisplayMap, true)

-- Rechtsklick auf das Fenster schließt es wieder
rightClick()
expect("zweiter Rechtsklick schließt", Menu.State().open, false)

-- Alle Einstellungen
rightClick()
local entries = Menu.State().entries
entries[8].row._scripts.OnClick(entries[8].row)
expect("Menü zu", Menu.State().open, false)
expect("Einstellungen offen", LevelTimerOptions:IsShown(), true)
LevelTimerOptions:Hide()

-- Ausblenden: Anzeige aus, Hinweis im Chat
rightClick()
entries = Menu.State().entries
entries[7].row._scripts.OnClick(entries[7].row)
expect("Anzeige aus", addon.db.bgDisplay, false)
local hinted = false
for _, line in ipairs(wow.printed) do
  if line:find(string.format(L.QUICKMENU_HIDDEN, L.EDIT_FRAME_BATTLEGROUND, L.OPTIONS_TAB_BATTLETIME), 1, true) then hinted = true end
end
expectTrue("Hinweis, wo man es zurückholt", hinted)

-- Klick daneben schließt
rightClick()
expectTrue("wieder offen", Menu.State().open)
Menu.State().catcher._scripts.OnMouseDown()
expect("Klick daneben schließt", Menu.State().open, false)
expect("keine Lua-Fehler", #wow.errors, 0)
