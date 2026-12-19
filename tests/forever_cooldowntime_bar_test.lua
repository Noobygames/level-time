-- Cooldown Time in WoW Forever: Abklingzeit-Leiste. Symbole der gelernten Zauber, Swipe und Restzeit aus Duration-Objekten,
-- globaler Cooldown gefiltert, Ladungen, geheime Werte nie gelesen, Einstellungen ändern das Layout.
local bar = cooldownTime.CooldownBar
local state = wow.state

local EARTH_SHOCK, FROST_SHOCK = 10414, 10473
state.knownSpells = { [EARTH_SHOCK] = true, [FROST_SHOCK] = true, [8042] = true }  -- Rang 1 zählt nicht, höchster gilt
wow.login({ class = "SHAMAN" })
cooldownTime.db.cdGroups.SHAMAN = {}  -- Schocks hier einzeln; Gruppen: forever_cooldowntime_groups
expect("Standard: feste Plätze (V2), bereit = goldener Rand", cooldownTime.db.cdOnlyActive, false)
cooldownTime.db.cdOnlyActive = false  -- hier zuerst alle Symbole
cooldownTime.ApplySettings()
wow.advance(1)
wow.update(1)

local snapshot = bar.State()
expect("Leiste gezeigt", snapshot.shown, true)
expect("zwei gelernte Zauber, höchster Rang", #snapshot.spellIds, 2)
expect("Erdschock höchster Rang", snapshot.spellIds[1], EARTH_SHOCK)
expectTrue("Registrierung für den Edit-Modus", cooldownTime.Frames.Get("cooldowns") ~= nil)

-- bereit: kein Swipe, Alpha 1 (immer zeigen)
local first, second = snapshot.buttons[1], snapshot.buttons[2]
expect("bereit: Alpha 1", first:GetAlpha(), 1)

-- Abklingzeit: Swipe und Textbindung hängen am Objekt
state.cdFake[EARTH_SHOCK] = { remaining = 4, total = 6 }
wow.fire("SPELL_UPDATE_COOLDOWN")
expectTrue("Swipe aus dem Duration-Objekt", first.cooldown._cdObject ~= nil)

-- globaler Cooldown allein: Objekt leer (ignoreGCD), nur bei Abklingzeit blendet das Symbol aus
state.cdFake[FROST_SHOCK] = { remaining = 1.2, total = 1.5, gcd = true }
cooldownTime.db.cdOnlyActive = true
cooldownTime.ApplySettings()
wow.fire("SPELL_UPDATE_COOLDOWN")
expect("nur bei Abklingzeit: Erdschock sichtbar", first:GetAlpha(), 1)
expect("GCD gefiltert: Frostschock ausgeblendet", second:GetAlpha(), 0)

-- Ladungen
state.cdFake[FROST_SHOCK] = { remaining = 0, total = 0, charges = { current = 1, max = 2, remaining = 3, total = 8 } }
wow.fire("SPELL_UPDATE_CHARGES")
expect("Ladungen angezeigt", second.charges._text, "1")

-- Geheime Werte im Kampf: nichts wird gelesen oder verglichen, Anzeige läuft weiter
state.cdSecret = true
wow.fire("SPELL_UPDATE_COOLDOWN")
expectTrue("geheime Ladung ungelesen weitergereicht", second.charges._text == wow.SECRET)
expectTrue("Alpha aus Kurve bleibt geheim, ohne Fehler", first:GetAlpha() == wow.SECRET)
state.cdSecret = false
wow.fire("SPELL_UPDATE_COOLDOWN")

-- Einstellungen: Größe, Abstand, Richtung
cooldownTime.db.cdOnlyActive = false
cooldownTime.db.cdIconSize, cooldownTime.db.cdSpacing = 40, 6
cooldownTime.ApplySettings()
snapshot = bar.State()
expect("Symbolgröße", snapshot.buttons[1]._width, 40)
expect("Breite = 2 Symbole + Abstand", snapshot.anchor._width, 86)
cooldownTime.db.cdGrow = "down"
cooldownTime.ApplySettings()
snapshot = bar.State()
expect("senkrecht: Breite ein Symbol", snapshot.anchor._width, 40)
expect("senkrecht: Höhe zwei Symbole", snapshot.anchor._height, 86)

cooldownTime.db.cdBarShow = false
cooldownTime.ApplySettings()
expect("Leiste aus", bar.State().shown, false)

-- Edit-Modus: entsperrt Alarme und Leiste, die Leiste zeigt Beispielsymbole (auch ungelernte Zauber)
cooldownTime.db.cdBarShow = true
state.knownSpells = { [EARTH_SHOCK] = true }
cooldownTime.ApplySettings()
expect("ohne Edit-Modus: ein Symbol", #bar.State().spellIds, 1)
cooldownTime.EditMode.Enter()
expect("Edit-Modus: Beispielsymbole", #bar.State().spellIds, 4)
expect("Edit-Modus: Leiste sichtbar", bar.State().shown, true)
cooldownTime.EditMode.Leave()
expect("nach dem Edit-Modus: wieder ein Symbol", #bar.State().spellIds, 1)
state.knownSpells = { [EARTH_SHOCK] = true, [FROST_SHOCK] = true, [8042] = true }
cooldownTime.db.cdIconSize, cooldownTime.db.cdSpacing, cooldownTime.db.cdGrow = 30, 0, "right"
cooldownTime.ApplySettings()
snapshot = bar.State()
first, second = snapshot.buttons[1], snapshot.buttons[2]

-- Sortierung nach Restzeit (lesbar): kürzeste Restzeit zuerst
local function slotOf(button) return button._points[1][4] end
state.cdFake[EARTH_SHOCK] = { remaining = 5, total = 6 }
state.cdFake[FROST_SHOCK] = { remaining = 2, total = 6 }
cooldownTime.db.cdSortByRemaining = true
cooldownTime.ApplySettings()
expect("sortiert: Frostschock (2 s) an Platz 1", slotOf(second), 0)
expect("sortiert: Erdschock (5 s) an Platz 2", slotOf(first), 30)
cooldownTime.db.cdSortByRemaining = false
cooldownTime.ApplySettings()
expect("unsortiert: Erdschock wieder vorn", slotOf(first), 0)

-- "nur bei Abklingzeit": Lücke schließen (Frostschock rückt auf, bereiter Erdschock ausgeblendet)
state.cdFake[EARTH_SHOCK] = nil
cooldownTime.db.cdOnlyActive = true
cooldownTime.ApplySettings()
expect("Lücke geschlossen: Frostschock an Platz 1", slotOf(second), 0)
expect("bereiter Zauber ausgeblendet", first:GetAlpha(), 0)

-- Im Kampf mit geheimen Werten bleiben die festen Plätze
state.cdSecret = true
wow.fire("SPELL_UPDATE_COOLDOWN")
expect("geheim: feste Plätze, Frostschock an Platz 2", slotOf(second), 30)
state.cdSecret = false
wow.fire("SPELL_UPDATE_COOLDOWN")

-- Bereit-Leuchten: nur beim Übergang aktiv -> bereit, abschaltbar
cooldownTime.db.cdOnlyActive = false
first.glowAnim:Stop()  -- Leuchten vom Bereitwerden weiter oben
state.cdFake[EARTH_SHOCK] = { remaining = 3, total = 6 }
cooldownTime.ApplySettings()
expectTrue("noch kein Leuchten", not first.glowAnim:IsPlaying())
state.cdFake[EARTH_SHOCK] = nil
wow.fire("SPELL_UPDATE_COOLDOWN")
expectTrue("Leuchten beim Bereitwerden", first.glowAnim:IsPlaying())
first.glowAnim:Stop()
cooldownTime.db.cdReadyGlow = false
state.cdFake[EARTH_SHOCK] = { remaining = 3, total = 6 }
wow.fire("SPELL_UPDATE_COOLDOWN")
state.cdFake[EARTH_SHOCK] = nil
wow.fire("SPELL_UPDATE_COOLDOWN")
expectTrue("Leuchten abgeschaltet", not first.glowAnim:IsPlaying())

-- Einstellungsfenster hat die Seite Abklingzeiten
SlashCmdList.COOLDOWNTIME("")
expectTrue("Seite Abklingzeiten im Fenster", #cooldownTime.OptionsWindow.Search(cooldownTime.L.CT_BAR_ICON_SIZE) > 0)
expectTrue("Einstellungen: Eigene Einträge", #cooldownTime.OptionsWindow.Search(cooldownTime.L.CT_BAR_ADD_ITEM) > 0)

-- Schmuck, eigene Gegenstände und Zauber, Ausblenden von Voreinstellungen
cooldownTime.db.cdOnlyActive = false
state.equippedIds = { [13] = 5001, [14] = 5002 }
state.itemSpells = { [5001] = { name = "Benutzen", id = 900 } }  -- nur Platz 13 hat einen Benutzen-Effekt
state.slotCooldowns = { [13] = { GetTime() - 10, 90 } }
cooldownTime.ApplySettings()
snapshot = bar.State()
expect("Schmuck: Platz 13 als dritter Eintrag", snapshot.entries[3] and snapshot.entries[3].kind, "slot")
expect("Schmuck: ein Eintrag", #snapshot.entries, 3)
expectTrue("Schmuck: Swipe aus Duration-Objekt", snapshot.buttons[3].cooldown._cdObject ~= nil)
expectNear("Schmuck: Restzeit 80 s", snapshot.buttons[3].cooldown._cdObject._remaining, 80, 0.5)
-- V2: Nebenzeile (Schmuck) kleiner und unter der Kern-Zeile, bereit = goldener Rand, Abklingzeit ohne Rand
local core, side = snapshot.buttons[1], snapshot.buttons[3]
expect("Kern-Symbol: eingestellte Größe", core:GetWidth(), 30)
expect("Nebenzeile: acht kleiner", side:GetWidth(), 22)
expectTrue("Nebenzeile liegt unter dem Kern", side._points[1][5] < core._points[1][5])
expect("Erdschock bereit: goldener Rand", snapshot.buttons[1].ring:IsShown(), true)
expect("Schmuck mit Abklingzeit: kein Rand", side.ring:IsShown(), false)
state.cdFake[EARTH_SHOCK] = { remaining = 4, total = 6 }
wow.fire("SPELL_UPDATE_COOLDOWN")
expect("Erdschock läuft: kein Rand", core.ring:IsShown(), false)
state.cdFake[EARTH_SHOCK] = nil
wow.fire("SPELL_UPDATE_COOLDOWN")
cooldownTime.db.cdTrinkets = false
cooldownTime.ApplySettings()
expect("Schmuck abgeschaltet", #bar.State().entries, 2)

state.itemIcons[5512] = 134000
state.itemCounts = { [5512] = 2 }
state.itemCooldowns = { [5512] = { GetTime() - 5, 120 } }
expectTrue("Gegenstand hinzugefügt", bar.AddCustom("item", "5512"))
expect("unbekannter Gegenstand abgelehnt", bar.AddCustom("item", "999"), false)
snapshot = bar.State()
expect("Gegenstand auf der Leiste", snapshot.entries[3].kind, "item")
expect("Gegenstand: Anzahl", snapshot.buttons[3].charges._text, "2")
expectNear("Gegenstand: Restzeit 115 s", snapshot.buttons[3].cooldown._cdObject._remaining, 115, 0.5)
state.cdSecret = true  -- geheime Werte gehen ohne Fehler durch
wow.fire("BAG_UPDATE_COOLDOWN")
state.cdSecret = false
state.itemCounts[5512] = 0
wow.fire("BAG_UPDATE_DELAYED")
expect("Gegenstand verbraucht: weg", #bar.State().entries, 2)
bar.RemoveCustom("item", 5512)
expect("Gegenstand entfernt", #cooldownTime.db.cdItems, 0)

-- eigener Zauber per Name
state.spellByName = { ["Hand des Schutzes"] = 1022 }
state.spellNames[1022] = "Hand des Schutzes"
expectTrue("Zauber per Name", bar.AddCustom("spell", "Hand des Schutzes"))
expect("unbekannter Zauber abgelehnt", bar.AddCustom("spell", "Nichts"), false)
expect("ungelernt: noch nicht auf der Leiste", #bar.State().entries, 2)
state.knownSpells[1022] = true
cooldownTime.ApplySettings()
expect("eigener Zauber auf der Leiste", bar.State().entries[3].id, 1022)
bar.RemoveCustom("spell", 1022)
expect("eigener Zauber entfernt", #bar.State().entries, 2)

-- Voreinstellung ausblenden (über den niedrigsten Rang)
cooldownTime.db.cdHidden[8042] = true
cooldownTime.ApplySettings()
expect("Erdschock ausgeblendet", bar.State().entries[1].id, FROST_SHOCK)
cooldownTime.db.cdHidden[8042] = nil
cooldownTime.ApplySettings()
expect("Erdschock wieder da", bar.State().entries[1].id, EARTH_SHOCK)

-- Feste Vorschau der Seite "Abklingzeiten" (LT-729): Plätze, Größe und Richtung aus den Einstellungen, ein Swipe läuft
local barPreview = cooldownTime.BarPreview
local cooldownsView = barPreview.Instance(barPreview.COOLDOWNS)
cooldownTime.OptionsWindow.ShowPage("CT_PAGE_BARS")
cooldownTime.Set("cdOnlyActive", false)
cooldownTime.Set("cdReadyGlow", true)
cooldownTime.db.cdIconSize, cooldownTime.db.cdSpacing, cooldownTime.db.cdGrow = 32, 4, "right"
cooldownTime.ApplySettings()
local view = barPreview.State(cooldownsView)
expect("Vorschau: fünf Kern-, zwei Neben- und drei Vorbereitungssymbole", #view.buttons, 10)
expect("Vorschau: zweites Symbol rechts daneben", view.buttons[2].x, 36)
expect("Vorschau: Symbolgröße", view.buttons[1].size, 32)
expectTrue("Vorschau: Swipe auf dem zweiten", view.buttons[2].cooling and not view.buttons[1].cooling)
expectTrue("Vorschau: bereites Symbol goldener Rand", view.buttons[1].ready and not view.buttons[2].ready)
expect("Vorschau: Nebenzeile kleiner und darunter", view.buttons[6].size, 24)
expect("Vorschau: Nebenzeile darunter y", view.buttons[6].y, -36)
cooldownTime.Set("cdOnlyActive", true)
expect("Vorschau: nur bei Abklingzeit zeigt drei plus Vorbereitung", #barPreview.State(cooldownsView).buttons, 6)
cooldownTime.Set("cdOnlyActive", false)
cooldownTime.db.cdGrow = "down"
cooldownTime.db.cdIconSize, cooldownTime.db.cdSpacing = 48, 16
cooldownTime.ApplySettings()
view = barPreview.State(cooldownsView)
expect("Vorschau abwärts: zweites Symbol unten", view.buttons[2].y, -64)
expectTrue("Vorschau: große Leiste verkleinert", view.scale < 1)
cooldownTime.Set("cdBarShow", false)
expectTrue("Vorschau: Leiste aus = blass", barPreview.State(cooldownsView).alpha < 1)
cooldownTime.Set("cdBarShow", true)
