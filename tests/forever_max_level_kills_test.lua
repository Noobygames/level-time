-- Max-Level ohne XP-Meldungen: Kills kommen aus PARTY_KILL (Forever: GUID im Kampf geheim); mit XP zählt nur die Meldung.
local Stats = addon.Stats
local function kills() return Stats.Get(Stats.LEVEL, Stats.PVE_KILLS) end

wow.login({ level = 60, xp = 0 })
wow.fire("PARTY_KILL", "Player-1-0000ABCD", "Creature-0-1-2-3-299-0000000009")
wow.fire("PARTY_KILL", "Player-1-0000ABCD", wow.SECRET)
wow.fire("PARTY_KILL", "Player-1-0000ABCD", "Player-1-0000FFFF")  -- PvP: nicht hier
expect("Max-Level: Kills aus PARTY_KILL", kills(), 2)

-- Schlachtfeld/Arena: geheime Ziele sind Spieler, kein Mob-Kill
wow.state.instance = { name = "Warsong", type = "pvp" }
wow.fire("PARTY_KILL", "Player-1-0000ABCD", wow.SECRET)
expect("Schlachtfeld: geheimes Ziel zählt nicht", kills(), 2)

-- Name des Kill-Ziels, damit der Tooltip "x-mal getötet" auf Max-Level zählt: lesbare GUID -> Einheit mit dieser
-- GUID bzw. UnitNameFromGUID; geheime GUID bleibt ohne Namen
wow.state.instance = nil
addon.Set("tooltipKillCount", true)
local wolfGuid = "Creature-0-1-2-3-299-0000000010"
wow.state.units.target = { name = "Wolf", guid = wolfGuid, level = 60, hostile = true, dead = true }
wow.fire("PARTY_KILL", "Player-1-0000ABCD", wolfGuid)
expect("Name über Ziel-Einheit", addon.MobKills.Count("Wolf"), 1)
wow.state.units.target = nil
UnitNameFromGUID = function(guid) return guid == wolfGuid and "Wolf" or nil end
wow.fire("PARTY_KILL", "Player-1-0000ABCD", wolfGuid)
expect("Name über UnitNameFromGUID", addon.MobKills.Count("Wolf"), 2)
UnitNameFromGUID = function() return wow.SECRET end
wow.fire("PARTY_KILL", "Player-1-0000ABCD", wolfGuid)
expect("geheimer Name: Kill ohne Namen", addon.MobKills.Count("Wolf"), 2)
expect("trotzdem gezählt", kills(), 5)
UnitNameFromGUID = nil
