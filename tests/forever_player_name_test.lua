-- WoW Forever: Spielernamen bestehen aus Vor- und Nachname (UnitName liefert beide getrennt, Chat, Beute-Historie und
-- Gruppensuche "Vorname Nachname"). Client.FullName baut den ganzen Namen, IsOwnSender vergleicht ihn ganz.
wow.state.surname = "Ontwitch"
wow.login({ name = "Nerzal", level = 20 })
wow.state.units.party1 = { name = "Anna", surname = "Schmidt", isPlayer = true }
wow.state.units.party2 = { name = "Bert", isPlayer = true }

local Client, GroupChat = addon.Client, addon.GroupChat
expect("own full name", Client.FullName("player"), "Nerzal Ontwitch")
expect("full name of a unit", Client.FullName("party1"), "Anna Schmidt")
expect("unit without surname", Client.FullName("party2"), "Bert")
expect("missing unit", Client.FullName("party4"), nil)

expect("own message", GroupChat.IsOwnSender("Nerzal Ontwitch"), true)
expect("own message, first name only", GroupChat.IsOwnSender("Nerzal"), true)
expect("own message with realm", GroupChat.IsOwnSender("Nerzal Ontwitch-" .. GetNormalizedRealmName()), true)
expect("same first name, other surname", GroupChat.IsOwnSender("Nerzal Schmidt"), false)
expect("other player", GroupChat.IsOwnSender("Anna Schmidt"), false)
