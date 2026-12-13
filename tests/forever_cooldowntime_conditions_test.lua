-- Cooldown Time: Anzeigebedingungen (LT-734). Kampf als eigener Schalter, Orte als Menge (keiner gewählt = überall);
-- versteckt wird nur über die Deckkraft eigener Rahmen, der Halter der Blizzard-Container bleibt gezeigt.
local conditions = cooldownTime.Conditions
local state = wow.state
state.class = "SHAMAN"
state.knownSpells = { [10414] = true }  -- Erdschock: die Leiste hat ein Symbol
wow.login({ class = "SHAMAN" })
wow.advance(1)

expectTrue("ohne Eintrag immer", conditions.Met("alert:maelstrom"))

-- Kampf allein
conditions.Set("alert:maelstrom", "combat", true)
expect("nur Kampf: außerhalb", conditions.Met("alert:maelstrom"), false)
state.inCombat = true
wow.fire("PLAYER_REGEN_DISABLED")
expect("nur Kampf: im Kampf", conditions.Met("alert:maelstrom"), true)

-- Kampf und Ort kombiniert: beides muss zutreffen
conditions.Set("alert:maelstrom", "raid", true)
expect("Kampf und Raid: im Kampf, kein Raid", conditions.Met("alert:maelstrom"), false)
state.instance = { name = "Raid", type = "raid" }
wow.fire("PLAYER_ENTERING_WORLD")
expect("Kampf und Raid: beides", conditions.Met("alert:maelstrom"), true)
state.inCombat = false
wow.fire("PLAYER_REGEN_ENABLED")
expect("Kampf und Raid: kein Kampf", conditions.Met("alert:maelstrom"), false)

-- Orte sind eine Menge (oder)
conditions.Set("alert:maelstrom", "combat", false)
conditions.Set("alert:maelstrom", "dungeon", true)
expect("Raid oder Dungeon: im Raid", conditions.Met("alert:maelstrom"), true)
state.instance = { name = "Dungeon", type = "party" }
wow.fire("ZONE_CHANGED_NEW_AREA")
expect("Raid oder Dungeon: im Dungeon", conditions.Met("alert:maelstrom"), true)
state.instance = nil
wow.fire("ZONE_CHANGED_NEW_AREA")
expect("Raid oder Dungeon: draußen", conditions.Met("alert:maelstrom"), false)
conditions.Set("alert:maelstrom", "raid", false)
conditions.Set("alert:maelstrom", "dungeon", false)
conditions.Set("alert:maelstrom", "group", true)
state.inGroup = true
wow.fire("GROUP_ROSTER_UPDATE")
expect("Gruppe: in Gruppe", conditions.Met("alert:maelstrom"), true)
state.inGroup = false
wow.fire("GROUP_ROSTER_UPDATE")
expect("Gruppe: allein", conditions.Met("alert:maelstrom"), false)
conditions.Set("alert:maelstrom", "group", false)
expect("alles abgewählt: Eintrag entfällt", cooldownTime.db.showWhen["alert:maelstrom"], nil)
expectTrue("alles abgewählt: überall", conditions.Met("alert:maelstrom"))

-- Schlachtfeld und Arena
conditions.Set("bar:cooldowns", "battleground", true)
conditions.Set("bar:cooldowns", "arena", true)
state.instance = { name = "WSG", type = "pvp" }
wow.fire("PLAYER_ENTERING_WORLD")
expectTrue("Schlachtfeld", conditions.Met("bar:cooldowns"))
state.instance = { name = "Arena", type = "arena" }
wow.fire("PLAYER_ENTERING_WORLD")
expectTrue("Arena", conditions.Met("bar:cooldowns"))
state.instance = nil
wow.fire("PLAYER_ENTERING_WORLD")

-- Leiste: Deckkraft des Ankers folgt der Bedingung, ohne Show/Hide
local bar = cooldownTime.CooldownBar
wow.update(1)
expect("Leiste außerhalb: durchsichtig", bar.State().anchor:GetAlpha(), 0)
expectTrue("Leiste bleibt gezeigt", bar.State().anchor:IsShown())
state.instance = { name = "WSG", type = "pvp" }
wow.fire("PLAYER_ENTERING_WORLD")
expect("Leiste im Schlachtfeld: sichtbar", bar.State().anchor:GetAlpha(), 1)
state.instance = nil
wow.fire("PLAYER_ENTERING_WORLD")
conditions.Set("bar:cooldowns", "battleground", false)
conditions.Set("bar:cooldowns", "arena", false)
expect("Leiste ohne Bedingung: sichtbar", bar.State().anchor:GetAlpha(), 1)

-- Alarm im Kampf mit Sperre: der Halter wird nur durchsichtig
conditions.Set("alert:maelstrom", "combat", true)
state.inCombat, state.combatLockdown, state.aurasSecret = false, true, true
wow.fire("ADDON_RESTRICTION_STATE_CHANGED")
wow.update(1)
for _, entry in ipairs(cooldownTime.AuraAlerts.State()) do
  if entry.id == "maelstrom" then expect("kein Kampf: Halter durchsichtig", entry.holderShown, false) end
end

-- Einstellungen: ein gemeinsames Bedienelement je Seite
SlashCmdList.COOLDOWNTIME("")
cooldownTime.OptionsWindow.ShowPage("CT_PAGE_BARS")
expectTrue("Seite Abklingzeiten: Kampf-Schalter", #cooldownTime.OptionsWindow.Search(cooldownTime.L.CT_WHEN_COMBAT) > 0)
expectTrue("Seite Abklingzeiten: Arena-Schalter", #cooldownTime.OptionsWindow.Search(cooldownTime.L.CT_WHEN_ARENA) > 0)
expect("keine Lua-Fehler", #wow.errors, 0)
