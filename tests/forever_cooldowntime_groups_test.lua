-- Cooldown Time: Gruppen der Abklingzeit-Leiste (LT-725). Schocks des Schamanen sind standardmäßig ein Symbol (erstes
-- gelerntes Mitglied zeigt Symbol und Duration-Objekt), Auflösen, Zusammenfassen, Selbstauflösung, geheime Werte im Kampf.
local bar, spells = cooldownTime.CooldownBar, cooldownTime.CooldownSpells
local state = wow.state
local EARTH, FLAME, FROST = 10414, 10448, 10473

state.knownSpells = { [EARTH] = true, [FLAME] = true, [FROST] = true }
wow.login({ class = "SHAMAN" })
wow.advance(1)
wow.update(1)

local snapshot = bar.State()
expect("Standard: drei Schocks als ein Symbol", #snapshot.entries, 1)
expect("Gruppensymbol: Erdschock zuerst", snapshot.entries[1].id, EARTH)
expect("Mitglieder in Gruppenreihenfolge", table.concat(snapshot.entries[1].members, ","), EARTH .. "," .. FLAME .. "," .. FROST)

-- Abklingzeit des Vertreters im Duration-Objekt; im Kampf mit geheimen Werten ohne Vergleich und Fehler
state.cdFake[EARTH] = { remaining = 4, total = 6 }
wow.fire("SPELL_UPDATE_COOLDOWN")
expectTrue("Swipe aus dem Duration-Objekt des Vertreters", bar.State().buttons[1].cooldown._cdObject ~= nil)
state.cdSecret = true
wow.fire("SPELL_UPDATE_COOLDOWN")
expect("geheim: weiter ein Symbol", #bar.State().entries, 1)
state.cdSecret = false
wow.fire("SPELL_UPDATE_COOLDOWN")

-- erstes gelerntes Mitglied: ohne Erdschock führt Flammenschock
state.knownSpells = { [FLAME] = true, [FROST] = true }
cooldownTime.ApplySettings()
snapshot = bar.State()
expect("ohne Erdschock ein Symbol", #snapshot.entries, 1)
expect("Flammenschock führt", snapshot.entries[1].id, FLAME)
state.knownSpells = { [EARTH] = true, [FLAME] = true, [FROST] = true }

-- Auflösen: wieder drei Symbole
spells.Dissolve(1)
expect("aufgelöst: drei Symbole", #bar.State().entries, 3)
expect("Gruppe gespeichert leer, Standard kommt nicht zurück", #cooldownTime.db.cdGroups.SHAMAN, 0)

-- Zusammenfassen (Erdschock + Frostschock), Flammenschock bleibt einzeln
spells.Combine(8042, 8056)
snapshot = bar.State()
expect("zwei Symbole", #snapshot.entries, 2)
expect("Gruppe an Platz des ersten", snapshot.entries[1].id, EARTH)
expect("Gruppe hat zwei Mitglieder", #snapshot.entries[1].members, 2)
spells.Combine(8056, 8050)
expect("zur Gruppe dazu: ein Symbol", #bar.State().entries, 1)

-- Selbstauflösung: Mitglied nicht mehr verfolgt -> Gruppe unter zwei Mitgliedern verschwindet
spells.SetTracked({ preset = true, key = 8050 }, false)
expect("zwei Mitglieder bleiben", #spells.Groups()[1], 2)
spells.SetTracked({ preset = true, key = 8056 }, false)
expect("Gruppe löst sich auf", #spells.Groups(), 0)
expect("nur noch Erdschock", #bar.State().entries, 1)
expectTrue("Erdschock ohne Mitglieder", bar.State().entries[1].members == nil)

-- Einstellungsfenster kennt die Gruppen
SlashCmdList.COOLDOWNTIME("")
expectTrue("Seite hat Gruppen", #cooldownTime.OptionsWindow.Search(cooldownTime.L.CT_GROUP_DISSOLVE) > 0)
expect("keine Lua-Fehler", #wow.errors, 0)
