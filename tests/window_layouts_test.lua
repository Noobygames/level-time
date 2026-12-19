-- Roadmap 360-362: Hauptfenster aus Modell und Layouts. Modell (Zeilen je Bereich, Reihenfolge, Kurzlabels), jedes
-- Layout baut ohne Fehler und passt in fr/es, kein Neuzeichnen ohne Änderung, Prognose/Splits einmal je Takt,
-- Sichtbarkeitsregeln und ausgegraute Einstellungen.
local L = addon.L
local WindowModel = addon.WindowModel
local Layouts = addon.WindowLayouts
local window = LevelTimerFrame
UIParent:SetWidth(1000000)  -- die Leiste bricht ab 60 % der Bildschirmbreite um (eigener Test unten)

wow.state.xp, wow.state.xpMax, wow.state.rested = 250, 1000, 0
wow.login({ level = 20, playedSeconds = 3600 })
wow.update(1)

---------------------------------------------------------------------------
-- Modell
---------------------------------------------------------------------------
local db = addon.db
addon.ApplyStatPreset(addon.STAT_PRESETS[2])  -- Leveln: XP/h, XP, Level-Up in, Max-Level in, Kills, Tode, Quests, Gold
local model = WindowModel.New():Build(db, WindowModel.VISIBLE)
local keys = {}
for index, row in ipairs(model.rows) do keys[index] = row.key end
expect("Zeilen in STAT_LINES-Reihenfolge", table.concat(keys, ","),
  "ROW_XP_RATE,ROW_XP_GAINED,ROW_LEVEL_ETA,ROW_MAX_LEVEL_ETA,ROW_PVE_KILLS,ROW_DEATHS,ROW_QUESTS,ROW_MONEY")
expect("Kurzlabel vorhanden", model.rows[3].shortLabel, L.ROW_LEVEL_ETA_SHORT)
expect("ohne Kurzlabel: normale Beschriftung", model.rows[1].shortLabel, L.ROW_XP_RATE)
expect("Reiter Level", model.tabs[1].text, string.format(L.TAB_LEVEL, 20))
expect("Level aktiv", model.tabs[1].active, true)

-- Instanz-Bereich ohne Lauf: Zeit "keine Instanz", Werte "-"
db.windowScope = "instance"
model:Build(db, WindowModel.VISIBLE)
expect("Instanz ohne Lauf: Zeit", model.time.text, L.INSTANCE_NONE)
expect("Instanz ohne Lauf: Wert", model.rows[1].value, "-")
db.windowScope = "level"

-- Reihenfolge: Tode nach oben (über die eingeschalteten), dann zurück
expectTrue("nach oben", WindowModel.MoveStat(db, "showDeaths", -1))
model:Invalidate()
model:Build(db, WindowModel.VISIBLE)
expect("Tode vor Kills", model.rows[5].key .. "," .. model.rows[6].key, "ROW_DEATHS,ROW_PVE_KILLS")
expect("Reihenfolge gespeichert", WindowModel.ParseList(db.rowOrder)[1], "showXpRate")
expectTrue("ganz oben geht nicht weiter", not WindowModel.MoveStat(db, "showXpRate", -1))
addon.Set("rowOrder", "")

-- Gewählte Zeilen (schmale Layouts): die ersten drei sichtbaren Zeilen in der Reihenfolge von rowOrder
model:Invalidate()
model:Build(db, WindowModel.VISIBLE)
local visibleKeys = {}
for index, row in ipairs(model.rows) do visibleKeys[index] = row.key end
model:Invalidate()
model:Build(db, WindowModel.CHOSEN)
keys = {}
for index, row in ipairs(model.rows) do keys[index] = row.key end
expect("gewählte Zeilen", table.concat(keys, ","), table.concat(visibleKeys, ",", 1, WindowModel.MAX_CHOSEN_ROWS))
expect("höchstens drei", #model.rows, WindowModel.MAX_CHOSEN_ROWS)

-- Bereich weiterschalten (Layouts ohne Reiter): Level, Session, Instanz, dann wieder Level
expect("Bereich nach Level", WindowModel.NextScope("level"), "session")
expect("Bereich nach Session", WindowModel.NextScope("session"), "instance")
expect("Bereich nach Instanz", WindowModel.NextScope("instance"), "level")

---------------------------------------------------------------------------
-- Jedes Layout: baut ohne Fehler, Inhalt passt in de/fr/es (Breite >= gemessene Breite der sichtbaren Texte)
---------------------------------------------------------------------------
-- Sichtbare Texte des Fensters (ohne Kacheln, die messen gegen ihre Kachel)
local function shownTexts(el)
  local list = { el.time, el.big, el.sub }
  for _, row in ipairs(el.rows) do
    table.insert(list, row.label)
    table.insert(list, row.value)
  end
  for _, field in ipairs(el.fields) do table.insert(list, field) end
  local shown = {}
  for _, fontString in ipairs(list) do
    if fontString:IsShown() and fontString._text ~= "" then table.insert(shown, fontString) end
  end
  return shown
end
local checked = { count = 0 }

for _, language in ipairs({ "deDE", "frFR", "esES" }) do
  addon.Set("language", language)
  for _, id in ipairs(Layouts.ORDER) do
    addon.Set("windowLayout", id)
    wow.update(0.3)
    expect(language .. " " .. id .. ": aktiv", addon.TimerWindow.ActiveLayout(), id)
    expectTrue(language .. " " .. id .. ": Höhe", window:GetHeight() > 0)
    local active = Layouts.Get(id)
    local wanted = active.Measure(addon.TimerWindow.Elements(), addon.TimerWindow.Model(), addon.db)
    expectTrue(language .. " " .. id .. ": Breite reicht", window:GetWidth() >= wanted)
    -- Kein sichtbarer Text des Fensters ist breiter als das Fenster, keine Kachel-Beschriftung breiter als die Kachel
    for _, fontString in ipairs(shownTexts(addon.TimerWindow.Elements())) do
      checked.count = checked.count + 1
      expectTrue(language .. " " .. id .. ": " .. fontString._text, fontString:GetStringWidth() <= window:GetWidth())
    end
    for _, tile in ipairs(addon.TimerWindow.Elements().tiles) do
      if tile.frame:IsShown() then
        checked.count = checked.count + 1
        expectTrue(language .. " Kachel " .. tile.label._text, tile.label:GetStringWidth() <= tile.frame:GetWidth())
      end
    end
  end
end
addon.Set("language", "deDE")
expectTrue("Texte geprüft", checked.count > 100)

-- Leiste mit Kurzlabels: in fr schmaler als mit den vollen Beschriftungen
addon.Set("language", "frFR")
addon.Set("windowLayout", "bar")
local elements = addon.TimerWindow.Elements()
local short = elements.rows[3].label:GetText()
expect("Leiste: Kurzlabel", short, L.ROW_LEVEL_ETA_SHORT)
expectTrue("Kurzlabel ist kürzer", #short < #L.ROW_LEVEL_ETA)
addon.Set("language", "deDE")

-- Feste Breite: 0g und 100g Bilanz ergeben nach einem Neuaufbau dieselbe Breite (Platz nach dem Beispielwert der Zeile);
-- in der Leiste bleibt die nächste Bezeichnung stehen, ein längerer Wert als das Beispiel vergrößert seinen Platz
local Stats = addon.Stats
local function moneyRow()
  for index, row in ipairs(addon.TimerWindow.Model().rows) do
    if row.key == "ROW_MONEY" then return elements.rows[index], elements.rows[index + 1], index end
  end
end
local function rebuiltWidth()
  addon.ApplySettings()
  wow.update(0.3)
  return window:GetWidth()
end
addon.Set("showIncome", true)  -- Zeilen nach "Gold", damit in der Leiste etwas daran hängt
for _, id in ipairs({ "bar", "table", "tiles" }) do
  addon.Set("windowLayout", id)
  local before = rebuiltWidth()
  local row, nextRow, rowIndex = moneyRow()
  local value = row.value
  if id == "tiles" then
    for tileIndex, tileRow in ipairs(elements.tileRows) do
      if tileRow == rowIndex then value = elements.tiles[tileIndex].value end
    end
  end
  expectTrue(id .. ": Platz nach Beispiel (breiter als 0g)", Layouts.ValueWidth(value) > value:GetStringWidth())
  local nextAnchor = id == "bar" and select(4, nextRow.label:GetPoint(1))
  Stats.Increment(Stats.MONEY_EARNED, 1000000)
  wow.update(0.3)
  expect(id .. ": Breite bleibt bei 100g", window:GetWidth(), before)
  expect(id .. ": Breite bleibt nach Neuaufbau", rebuiltWidth(), before)
  if id == "bar" then expect("Leiste: nächste Spalte bleibt", select(4, nextRow.label:GetPoint(1)), nextAnchor) end
  Stats.Increment(Stats.MONEY_EARNED, -1000000)
end
addon.Set("windowLayout", "bar")
rebuiltWidth()
local _, nextRow, rowIndex = moneyRow()
local slot = elements.barSlots[rowIndex]
Stats.Increment(Stats.MONEY_EARNED, 999990000)  -- länger als das Beispiel
wow.update(0.3)
expectTrue("Leiste: Platz wächst mit dem Wert", elements.barSlots[rowIndex] > slot)
expect("Leiste: nächste Spalte rückt nach", select(4, nextRow.label:GetPoint(1)), elements.barSlots[rowIndex] + 16)
expectTrue("Leiste: Fenster wächst mit", window:GetWidth() >= Layouts.Get("bar").Measure(elements, addon.TimerWindow.Model(), db))
Stats.Increment(Stats.MONEY_EARNED, -999990000)
addon.Set("showIncome", false)

-- Text: ohne Grund und Rand, Bezeichnungen abschaltbar; Chroma bleibt
addon.Set("windowLayout", "text")
expect("Text: kein Grund", window.themeParts.background._colorTexture[4], 0)
expect("Text: Kontur", elements.rows[1].value._fontObject, addon.Theme.Font("small", true))
addon.Set("textLabels", false)
expect("Text: ohne Bezeichnung", elements.rows[1].label:IsShown(), false)
addon.Set("textLabels", true)
addon.Set("windowBackground", "green")
expect("Text mit Chroma: deckend", window.themeParts.background._colorTexture[4], 1)
addon.Set("windowBackground", "default")

-- Kacheln: Spalten aus der Einstellung
addon.Set("windowLayout", "tiles")
addon.Set("tileColumns", 2)
local twoColumns = window:GetWidth()
addon.Set("tileColumns", 4)
expectTrue("mehr Spalten = breiter", window:GetWidth() > twoColumns)
expect("Kacheln: Zeit im Kopfblock", elements.time:IsShown(), true)
local firstTile = addon.TimerWindow.Model().rows[elements.tileRows[1]]
expect("Kacheln: erste Kachel = erste Zeile", elements.tiles[1].label:GetText(), firstTile.shortLabel)
expectTrue("Kacheln: Reiter sichtbar", elements.tabs[2]:IsShown())
elements.tabs[2]._scripts.OnClick(elements.tabs[2], "LeftButton")
expect("Kacheln: Reiter wählt Session", addon.db.windowScope, "session")
wow.advance(1)
expect("Kacheln: Session gewählt", addon.TimerWindow.Model().scopeText, L.TAB_SESSION)
addon.Set("windowScope", "level")

-- XP-Balken-Layout: Texte immer / bei Mauskontakt / nie
addon.ApplyStatPreset(addon.STAT_PRESETS[1])  -- wenige Werte: die Texte passen in die feste Breite
addon.Set("showLevelEta", false)
addon.Set("windowLayout", "xpbar")
expect("Balken: feste Breite", window:GetWidth(), addon.db.xpbarWidth)
expect("Balken: Texte", elements.fields[2]:IsShown(), true)
addon.Set("xpbarText", "never")
expect("nie: versteckt", elements.fields[2]:IsShown(), false)
addon.Set("xpbarText", "mouseover")
expect("Maus: erst versteckt", elements.fields[2]:IsShown(), false)
window._scripts.OnEnter(window)
expect("Maus: bei Kontakt sichtbar", elements.fields[2]:IsShown(), true)
window._scripts.OnLeave(window)
expect("Maus: danach versteckt", elements.fields[2]:IsShown(), false)
addon.Set("xpbarText", "always")
addon.UndoStatPreset()

-- Kompakt mit großer Zeit (früher Uhr): Zeit in der großen Schrift, Bereichszeile klickbar
addon.Set("windowLayout", "compact")
addon.Set("bigTime", true)
expect("große Zeit sichtbar", elements.big:IsShown(), true)
expect("normale Zeit versteckt", elements.time:IsShown(), false)
elements.scopeButton._scripts.OnClick(elements.scopeButton)
expect("Klick auf die Bereichszeile: Session", addon.db.windowScope, "session")
elements.scopeButton._scripts.OnClick(elements.scopeButton)
expect("nochmal: Instanz", addon.db.windowScope, "instance")
elements.scopeButton._scripts.OnClick(elements.scopeButton)
expect("nochmal: Level", addon.db.windowScope, "level")
addon.Set("bigTime", false)

-- 5.0-Aufbau der übrigen Layouts: Zeit als Hero links, Bezeichnungen in Bezeichnungsgrün, Werte rechts (Kompakt, Text)
local labelColor = { addon.Theme.RGB("labelText") }
for _, id in ipairs({ "compact", "text" }) do
  addon.Set("windowLayout", id)
  local x = select(4, elements.time:GetPoint(1))
  expect(id .. ": Zeit links", x, Layouts.PADDING_X)
  expect(id .. ": Wert rechts", (elements.rows[1].value:GetPoint(1)), "TOPRIGHT")
  expectTrue(id .. ": Breite mindestens 240", window:GetWidth() >= 240)
end
addon.Set("windowLayout", "compact")
expect("Kompakt: Bezeichnung grün", elements.rows[1].label._textColor[1], labelColor[1])
addon.Set("windowLayout", "tiles")
expect("Kacheln: Beschriftung grün", elements.tiles[1].label._textColor[1], labelColor[1])
expectTrue("Kacheln: Breite mindestens 340", window:GetWidth() >= 340)
expect("Kacheln: XP-Balken 12 hoch", elements.xpBar.background:GetHeight(), 12)
addon.Set("windowLayout", "bar")
expect("Leiste: Beschriftung grün", elements.rows[1].label._textColor[1], labelColor[1])
expect("Leiste: Wert rechts neben der Bezeichnung", select(2, elements.rows[1].value:GetPoint(1)), elements.rows[1].label)
expect("Leiste: Wert auf derselben Höhe", select(5, elements.rows[1].value:GetPoint(1)), 0)
expect("Leiste: Zeit hängt in der Zeile am letzten Reiter", select(2, elements.time:GetPoint(1)), elements.tabs[#elements.tabs])
expect("Leiste: keine Trennlinie unter den Reitern", elements.tabRule:IsShown(), false)
expect("normale Zeit", elements.time:IsShown(), true)
expect("große Zeit weg", elements.big:IsShown(), false)

---------------------------------------------------------------------------
-- Kein Neuzeichnen ohne Änderung; Prognose einmal je Takt
---------------------------------------------------------------------------
addon.Set("windowLayout", "table")
addon.Set("showMaxLevelEta", true)
addon.Goal.Set(60)
addon.Set("showGoal", true)
wow.update(0.3)
local value = elements.rows[1].value
local setTexts = { count = 0 }
local original = value.SetText
value.SetText = function(self, text)
  setTexts.count = setTexts.count + 1
  original(self, text)
end
local renders = addon.TimerWindow.RenderCount()
wow.update(0.3)
wow.update(0.3)
expect("unveränderter Wert: kein SetText", setTexts.count, 0)
expect("nichts geändert: kein Neuzeichnen", addon.TimerWindow.RenderCount(), renders)
value.SetText = nil

-- Max-Level-Zeile und Session-Ziel (Level 60) fragen dieselbe Prognose ab: einmal je Takt
local computed = { count = 0 }
local secondsToLevel = addon.Experience.GetSecondsToLevel
addon.Experience.GetSecondsToLevel = function(scope)
  if scope == addon.Stats.LEVEL then computed.count = computed.count + 1 end
  return secondsToLevel(scope)
end
addon.Set("showLevelEta", false)
wow.update(0.3)
computed.count = 0
wow.advance(1)
wow.update(0.3)
expect("Prognose einmal je Takt", computed.count, 1)
-- Roadmap 399: innerhalb derselben Sekunde ohne Ereignis keine Werte lesen; viele Frames, wenige Takte
computed.count = 0
for _ = 1, 60 do wow.update(0.016) end
expect("gleiche Sekunde, kein Ereignis: nichts gelesen", computed.count, 0)
for _ = 1, 10 do
  wow.advance(0.25)
  for _ = 1, 16 do wow.update(0.016) end
end
expectTrue("2,5 s mit 160 Frames: höchstens drei Takte lesen", computed.count <= 3)
computed.count = 0
wow.fire("PLAYER_XP_UPDATE", "player")
wow.update(0.3)
expect("Ereignis: sofort gelesen", computed.count, 1)
-- Außerhalb eines Takts rechnet sie immer neu (Ereignisse dürfen nichts Veraltetes sehen)
computed.count = 0
addon.Forecast.SecondsToLevel(60)
addon.Forecast.SecondsToLevel(60)
expect("außerhalb des Takts: jedes Mal", computed.count, 2)
addon.Experience.GetSecondsToLevel = secondsToLevel

-- Split gesamt: einmal je Takt, auch wenn Fenster-Zeile und Split-Liste fragen
local totals = { count = 0 }
local levelDelta = addon.Splits.GetCurrentDelta
addon.Splits.GetCurrentDelta = function() totals.count = totals.count + 1 return levelDelta() end
addon.TickCache.Run(function()
  addon.Splits.GetTotalDelta()
  addon.Splits.GetTotalDelta()
end)
expect("Split gesamt einmal je Takt", totals.count, 1)
addon.Splits.GetCurrentDelta = levelDelta

---------------------------------------------------------------------------
-- Sichtbarkeitsregeln
---------------------------------------------------------------------------
addon.Set("fadeAlpha", 0.3)
addon.Set("windowVisibility", "outOfCombat")
expect("nicht im Kampf: voll", window:GetAlpha(), 1)
wow.state.inCombat = true
wow.fire("PLAYER_REGEN_DISABLED")
expect("im Kampf: abgeblendet", window:GetAlpha(), 0.3)
expect("abgeblendet, nicht versteckt", window:IsShown(), true)
wow.state.inCombat = false
wow.fire("PLAYER_REGEN_ENABLED")
expect("nach dem Kampf: voll", window:GetAlpha(), 1)

addon.Set("windowVisibility", "inCombat")
expect("nur im Kampf: außerhalb abgeblendet", window:GetAlpha(), 0.3)
addon.Set("fadeAlpha", 0)
expect("Deckkraft 0: versteckt", window:IsShown(), false)
wow.state.inCombat = true
wow.fire("PLAYER_REGEN_DISABLED")
expect("im Kampf: da", window:IsShown(), true)
wow.state.inCombat = false
wow.fire("PLAYER_REGEN_ENABLED")

addon.Set("windowVisibility", "instanceOnly")
expect("außerhalb der Instanz versteckt", window:IsShown(), false)
wow.state.instance = { name = "Todesminen", type = "party" }
wow.fire("PLAYER_ENTERING_WORLD")
expect("in der Instanz da", window:IsShown(), true)
wow.state.instance = nil
wow.fire("ZONE_CHANGED_NEW_AREA")
expect("wieder draußen versteckt", window:IsShown(), false)

addon.Set("windowVisibility", "mouseover")
expect("Maus: da, aber durchsichtig", window:IsShown() and window:GetAlpha(), 0)
window._scripts.OnEnter(window)
expect("Maus darüber: voll", window:GetAlpha(), 1)
window._scripts.OnLeave(window)
expect("Maus weg: durchsichtig", window:GetAlpha(), 0)

-- Edit-Modus zeigt das Fenster immer voll
addon.Set("windowVisibility", "instanceOnly")
SlashCmdList.LEVELTIMER("edit")
expect("Edit-Modus: sichtbar", window:IsShown(), true)
expect("Edit-Modus: voll", window:GetAlpha(), 1)
SlashCmdList.LEVELTIMER("edit")
expect("nach dem Edit-Modus wieder versteckt", window:IsShown(), false)

-- Split-Liste mit eigener Regel
addon.Set("showSplitList", true)
addon.Set("splitListVisibility", "inCombat")
expect("Split-Liste außerhalb des Kampfs versteckt", LevelTimerSplits:IsShown(), false)
wow.state.inCombat = true
wow.fire("PLAYER_REGEN_DISABLED")
expect("Split-Liste im Kampf da", LevelTimerSplits:IsShown(), true)
wow.state.inCombat = false
wow.fire("PLAYER_REGEN_ENABLED")
addon.Set("splitListVisibility", "always")

---------------------------------------------------------------------------
-- LT-795: Tabelle nach MainV2: Reiter mit Trennlinie, Hero-Zeit, "Level-Up in" rechts oben, Gruppen mit Kopf
---------------------------------------------------------------------------
addon.Set("windowLayout", "table")
addon.Set("language", "deDE")
addon.ApplyStatPreset(addon.STAT_PRESETS[2])
addon.Set("showXpBar", true)
wow.update(0.3)
do
  local el = addon.TimerWindow.Elements()
  local tableModel = addon.TimerWindow.Model()
  expectTrue("Tabelle: Fenster mindestens klein (340)", window:GetWidth() >= 340)
  expect("Tabelle: Trennlinie unter den Reitern", el.tabRule:IsShown(), true)
  expect("Tabelle: Kopf der ersten Gruppe", el.headers[1].label:IsShown(), true)
  expectTrue("Tabelle: Gruppenkopf trägt den Gruppennamen", el.headers[1].label._text == L[tableModel.rows[1].group])
  local heroIndex
  for index, row in ipairs(tableModel.rows) do
    if row.key == "ROW_LEVEL_ETA" then heroIndex = index end
  end
  expectTrue("Tabelle: Level-Up in als Zeile im Modell", heroIndex ~= nil)
  local hero = el.rows[heroIndex]
  expect("Tabelle: Level-Up in steht rechts oben (TOPRIGHT, im Kopfblock)", hero.value._points[#hero.value._points][1], "TOPRIGHT")
  local y = -hero.value._points[#hero.value._points][5]
  local timeY = -el.time._points[#el.time._points][5]
  expect("Tabelle: Level-Up in auf Höhe der Zeit", y, timeY)
  -- Zeilen gleicher Gruppe liegen beieinander: Y steigt in der Reihenfolge der Anordnung
  local lastY = timeY
  for index, row in ipairs(el.rows) do
    if index ~= heroIndex and row.value:IsShown() then
      local rowY = -row.value._points[#row.value._points][5]
      expectTrue("Tabelle: Zeile " .. index .. " unter dem Kopfblock", rowY > lastY - 20)
    end
  end
  expectTrue("Tabelle: XP-Text unter dem Balken", el.xpLeft:IsShown() and el.xpRight:IsShown())
end

-- Auf der Höchststufe ausgeblendet (früher die Regel "nur beim Leveln")
addon.Set("windowVisibility", "always")
addon.Set("windowVisibilityMaxLevel", "hidden")
expect("beim Leveln da", window:IsShown(), true)

addon.Set("windowVisibilityMaxLevel", "sameAsLeveling")
addon.Set("windowLayout", "table")
wow.levelUp(60)
wow.update(0.3)
expect("Max-Level: Balken weg", elements.xpBar.background:IsShown(), false)

-- Auf Max-Level versteckt (fadeAlpha 0)
addon.Set("windowVisibilityMaxLevel", "hidden")
expect("Max-Level: versteckt", window:IsShown(), false)

-- Eigene Regel auf der Höchststufe: beim Leveln immer, auf Max-Level nur in Instanzen (Dungeon, Schlachtfeld)
addon.Set("windowVisibility", "always")
addon.Set("windowVisibilityMaxLevel", "instanceOnly")
expect("Max-Level-Regel: draußen versteckt", window:IsShown(), false)
wow.state.instance = { name = "Alteractal", type = "pvp" }
wow.fire("PLAYER_ENTERING_WORLD")
expect("Max-Level-Regel: im Schlachtfeld da", window:IsShown(), true)
wow.state.instance = nil
wow.fire("ZONE_CHANGED_NEW_AREA")
expect("Max-Level-Regel: wieder draußen versteckt", window:IsShown(), false)
addon.Set("windowVisibilityMaxLevel", "hidden")
expect("Max-Level: ausgeblendet", window:IsShown(), false)
addon.Set("windowVisibilityMaxLevel", "sameAsLeveling")
expect("Wie beim Leveln: Regel darüber (immer)", window:IsShown(), true)

-- Einstellungen (Allgemein > Layout): was nur ein anderes Layout nutzt, ist ausgegraut und nicht bedienbar
SlashCmdList.LEVELTIMER("config")
local tileSlider = wow.findFrame(function(frame)
  local label = rawget(frame, "label")
  return label and label._text == L.TILE_COLUMNS and rawget(frame, "slider") ~= nil
end)
expectTrue("Regler Spalten gefunden", tileSlider ~= nil)
addon.OptionsWindow.ShowPage("OPTIONS_PAGE_LAYOUT")  -- Unterseite zeigen: nur sichtbare Seiten folgen sofort
addon.Set("windowLayout", "table")
expect("Tabelle: Spalten ausgegraut", tileSlider:GetAlpha(), 0.4)
expect("Tabelle: Regler gesperrt", tileSlider.slider:IsMouseEnabled(), false)
addon.Set("windowLayout", "tiles")
expect("Kacheln: Spalten bedienbar", tileSlider:GetAlpha(), 1)
expectTrue("Layout-Auswahl: Kacheln", wow.click(L.LAYOUT_TABLE))
expect("Auswahl schaltet", addon.db.windowLayout, "table")
SlashCmdList.LEVELTIMER("config")

expect("Fehlerfrei", #wow.errors, 0)
