-- Schlachtfeld-Vorschau mit Beispieldaten (LT-625): /bt preview av|ab|wsg|ds|off und der Knopf in den Einstellungen;
-- die Beispieldaten ersetzen nur die Getter der Anzeige, echte Daten bleiben unberührt.
local L = addon.L
local Display = battleTime.BattlegroundDisplay
local Status = battleTime.BattlegroundStatus

wow.login({ level = 20 })
local function refresh() wow.update(1) end

-- Draußen, Anzeige aus: nichts
refresh()
expect("aus: verborgen", Display.Shown(), false)
expect("keine Vorschau", Status.PreviewKey(), nil)

-- Arathibecken: laufendes Spiel mit zwei umkämpften Zielen, trotz ausgeschalteter Anzeige
SlashCmdList.BATTLETIME("preview ab")
refresh()
expect("Vorschau ab", Status.PreviewKey(), "ab")
expect("Anzeige zeigt die Vorschau", Display.Shown(), true)
expect("zwei Ziele", #Display.Bars(), 2)
expect("Titel der Vorschau = Kartenname", Display.Title(), string.format(L.BG_PREVIEW_TITLE, L.BT_PREVIEW_NAME_AB))

-- Knopf und Schnellmenü (CyclePreview) melden den Stand wie /bt preview
wow.printed = {}
Status.CyclePreview()
local announced = false
for _, line in ipairs(wow.printed) do
  if tostring(line):find(string.format(L.BT_PREVIEW_ON, L.BT_PREVIEW_NAME_WSG), 1, true) then announced = true end
end
expectTrue("CyclePreview meldet im Chat", announced)
Status.SetPreview("ab")
expectTrue("laufendes Spiel", Display.Text():find(string.format(L.BG_STATE_RUNNING, "7:29"), 1, true) ~= nil)
expect("echter Zustand unberührt", Status.IsInBattleground(), false)
expect("Übersicht sieht kein Schlachtfeld", battleTime.BattlegroundOverview.IsShown(), false)

-- Restzeit läuft weiter und beginnt nach Ablauf wieder bei voller Zeit
wow.advance(5)
local first = Status.Objectives()[1]
expectNear("Restzeit zählt herunter", first.seconds, 7, 0.5)
wow.advance(10)
for _, objective in ipairs(Status.Objectives()) do
  expectTrue("Restzeit im Bereich", objective.seconds > 0 and objective.seconds <= objective.total)
end

-- Alteractal: Türme und Friedhöfe je Fraktion
SlashCmdList.BATTLETIME("preview av")
refresh()
expect("Vorschau av", Status.PreviewKey(), "av")
expect("av: Zeilen für Türme und Friedhöfe", #Display.StandingLines(), 2)
expect("av: zwei Ziele", #Status.Objectives(), 2)

-- Warsongschlucht: nur Spielstand, keine Ziele; Darkspear-Inseln: ein Ziel
SlashCmdList.BATTLETIME("preview wsg")
refresh()
expect("wsg: keine Ziele", #Status.Objectives(), 0)
expect("wsg: keine Türme", #Display.StandingLines(), 0)
expect("wsg: Fenster zeigt Spielstand", Display.Shown(), true)
SlashCmdList.BATTLETIME("preview ds")
refresh()
expect("ds: ein Ziel", #Status.Objectives(), 1)

-- Einklappen funktioniert in der Vorschau
Display.ToggleCollapsed()
refresh()
expect("eingeklappt ohne Balken", #Display.Bars(), 0)
Display.ToggleCollapsed()

-- Einstellungen wirken live: Ziele abschalten
addon.Set("bgDisplayObjectives", false)
refresh()
expect("Ziele aus: keine Balken", #Display.Bars(), 0)
addon.Set("bgDisplayObjectives", true)

-- ohne Angabe: nächstes Schlachtfeld der Reihe, nach dem letzten aus
SlashCmdList.BATTLETIME("preview")
expect("ds -> aus", Status.PreviewKey(), nil)
refresh()
expect("aus: verborgen", Display.Shown(), false)
SlashCmdList.BATTLETIME("preview")
expect("aus -> av", Status.PreviewKey(), "av")
SlashCmdList.BATTLETIME("preview off")
expect("off", Status.PreviewKey(), nil)

-- Knopf in den Einstellungen (Level Time ruft den Haken von Battle Time)
expectTrue("Haken für Level Time", addon.CycleBattlegroundPreview ~= nil)
addon.CycleBattlegroundPreview()
expect("Knopf: av", Status.PreviewKey(), "av")

-- Zonenwechsel beendet die Vorschau
wow.fire("PLAYER_ENTERING_WORLD")
expect("Zonenwechsel beendet", Status.PreviewKey(), nil)
-- Im echten Schlachtfeld keine Vorschau (ersetzte echte Ziele, Spielstand und Verlauf)
SlashCmdList.BATTLETIME("preview off")
wow.state.instance = { name = "Alteractal", type = "pvp" }
SlashCmdList.BATTLETIME("preview av")
expect("im Schlachtfeld: keine Vorschau", Status.PreviewKey(), nil)
wow.state.instance = nil
expect("keine Lua-Fehler", #wow.errors, 0)
