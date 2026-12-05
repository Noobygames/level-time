-- LT-588 Nachbesserung: Erinnerungen warten im Kampf, dringende Warnungen (urgent) nicht. Zurückgehaltene Karten mit
-- erledigtem key (Buff wieder da) erscheinen nach dem Kampf nicht mehr; Karten stehen zusätzlich im Chat.
local Alerts = addon.Alerts

local function cardTitle()
  return LevelTimerNotice:IsShown() and LevelTimerNotice.title:GetText() or nil
end

wow.login({ level = 10 })
addon.Set("hintsCollect", false)
Alerts.Clear()

-- Im Kampf: normale Erinnerung wartet, dringende kommt sofort
wow.state.inCombat = true
Alerts.Notify({ key = "test:held", title = "Gehalten", text = "wartet" }, Alerts.WARNING_COLOR)
expect("Erinnerung im Kampf zurückgehalten", cardTitle(), nil)
Alerts.Notify({ title = "Dringend", text = "sofort" }, Alerts.WARNING_COLOR, { urgent = true })
expect("dringende Warnung im Kampf sofort", cardTitle(), "Dringend")
-- ohne Chatzeile (der Stub legt den Text einmal ab; eine echte Chatzeile hätte das Präfix "Level Time")
local urgentInChat = false
for _, line in ipairs(wow.printed) do
  if line:find("sofort", 1, true) and line:find(addon.DISPLAY_NAME, 1, true) then urgentInChat = true end
end
expect("dringende Warnung ohne Chatzeile", urgentInChat, false)

-- Erledigt sich der Hinweis im Kampf (Buff wieder da), erscheint er danach nicht mehr
Alerts.Clear()
Alerts.Notify({ key = "test:held", title = "Gehalten", text = "wartet" }, Alerts.WARNING_COLOR)
Alerts.DismissKey("test:held")
wow.state.inCombat = false
wow.fire("PLAYER_REGEN_ENABLED")
wow.update(1)
expect("erledigter Hinweis nach dem Kampf nicht gezeigt", cardTitle(), nil)

-- Karten verschwinden nach kurzer Zeit oder fallen aus der vollen Warteschlange: ihr Text steht zusätzlich im Chat
Alerts.Clear()
wow.printed = {}
for index = 1, 6 do
  Alerts.Notify({ title = "Karte " .. index, text = "Text " .. index }, Alerts.WARNING_COLOR)
end
local inChat = 0
for _, line in ipairs(wow.printed) do
  if line:find("Text 2", 1, true) then inChat = inChat + 1 end
end
expect("verdrängte Erinnerung steht im Chat", inChat, 1)
