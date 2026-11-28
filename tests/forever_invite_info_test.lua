-- Einladungen mit Infos auf WoW Forever (LT-484): PARTY_INVITE_REQUEST hat dort zusätzlich isCrossShard, die GUID
-- steht eine Stelle weiter hinten; die Zeile nennt trotzdem Volk, Klasse und den Freund-Hinweis.
local L = addon.L
local GUID = "Player-6937-00271B69"

wow.login({ level = 20 })
addon.Set("inviteInfo", true)
wow.state.playerInfo = { [GUID] = { "Krieger", "WARRIOR", "Orc", "Orc", 2, "Twoblade", "Realm" } }
wow.state.friends = { Twoblade = true }
wow.printed = {}
-- PARTY_INVITE_REQUEST(name, isTank, isHealer, isDamage, isNativeRealm, isCrossShard, allowMultipleRoles, inviterGUID,
-- questSessionActive)
wow.fire("PARTY_INVITE_REQUEST", "Twoblade", false, false, false, true, false, false, GUID, false)
local line = wow.printed[1]
expectTrue("Volk und Klasse", line ~= nil and line:find("Orc Krieger", 1, true) ~= nil)
expectTrue("Freund markiert", line:find(L.INVITE_INFO_TRUSTED, 1, true) ~= nil)
expectTrue("nicht unbekannt", line:find(L.INVITE_INFO_UNKNOWN, 1, true) == nil)
expect("keine Lua-Fehler", #wow.errors, 0)
