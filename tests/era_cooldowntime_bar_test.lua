-- Cooldown Time in Classic Era: Abklingzeit-Leiste ohne Duration-API, Rückfall mit lesbaren Zahlen.
local bar = cooldownTime.CooldownBar
local state = wow.state

expectTrue("Duration-API fehlt in Era", C_DurationUtil == nil)
state.knownSpells = { [10414] = true }
state.spellCooldowns = { [10414] = { 990, 6 } }
wow.login({ class = "SHAMAN" })
wow.advance(1)
wow.update(1)

local button = bar.State().buttons[1]
expect("Symbol da", #bar.State().spellIds, 1)
expect("lesbarer Swipe: Dauer", button.cooldown._cdDuration, 6)
state.spellCooldowns[10414] = { 990, 1.5 }  -- nur globaler Cooldown
wow.fire("SPELL_UPDATE_COOLDOWN")
expect("GCD kein Swipe", rawget(button.cooldown, "_cdDuration"), nil)

-- Bereit-Leuchten im lesbaren Rückfall: aktiv -> bereit
state.spellCooldowns[10414] = { 990, 6 }
wow.fire("SPELL_UPDATE_COOLDOWN")
button.glowAnim:Stop()  -- Leuchten vom Übergang davor
expectTrue("noch kein Leuchten", not button.glowAnim:IsPlaying())
state.spellCooldowns[10414] = nil
wow.fire("SPELL_UPDATE_COOLDOWN")
expectTrue("Leuchten beim Bereitwerden", button.glowAnim:IsPlaying())

-- Schmuck und Gegenstand im lesbaren Rückfall
state.equippedIds = { [13] = 5001 }
state.itemSpells = { [5001] = { name = "Benutzen", id = 900 } }
state.slotCooldowns = { [13] = { GetTime() - 10, 90 } }
state.itemIcons[5512] = 134000
state.itemCounts = { [5512] = 3 }
state.itemCooldowns = { [5512] = { GetTime() - 5, 120 } }
expectTrue("Gegenstand hinzugefügt", bar.AddCustom("item", "5512"))
expect("Zauber, Schmuck, Gegenstand", #bar.State().entries, 3)
expect("Schmuck: lesbarer Swipe", bar.State().buttons[2].cooldown._cdDuration, 90)
expect("Gegenstand: lesbarer Swipe", bar.State().buttons[3].cooldown._cdDuration, 120)
expect("Gegenstand: Anzahl", bar.State().buttons[3].charges._text, "3")
