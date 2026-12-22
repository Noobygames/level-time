-- Shaman Time Forever und Cooldown Time zugleich (WoW Forever): das Klassen-Addon gewinnt, Cooldown Time zeigt für
-- Schamanen nichts (Regeln, Zauber, Schmuck), sagt es auf der Alarm-Seite und einmal im Chat; andere Klassen bleiben bei Cooldown Time.
local state = wow.state

expect("STF besitzt die Klasse", CooldownTimeCore.ClassOwner("SHAMAN"), "Shaman Time Forever")
expect("niemand sonst", CooldownTimeCore.ClassOwner("MAGE"), nil)

state.spellNames[324] = "Blitzschlagschild"
state.knownSpells = { [324] = true }
wow.login({ class = "SHAMAN" })
wow.advance(1)
wow.update(1)

expect("STF: Regeln", #shamanTime.AuraRules.ForPlayer() > 0, true)
expect("CT: keine Regeln", #cooldownTime.AuraRules.ForPlayer(), 0)
expect("CT: keine Abklingzeit-Zauber", #cooldownTime.ClassSets.ForPlayer("cooldowns"), 0)
expect("CT: keine Aura-Leiste", #cooldownTime.ClassSets.ForPlayer("auraBar", "buffs"), 0)
expect("CT: keine Stapel-Auren", #cooldownTime.ClassSets.ForPlayer("stackAuras"), 0)
expect("CT: Klasse bei STF", cooldownTime.ClassSets.ClaimedBy(), "Shaman Time Forever")
expect("STF: nicht beansprucht", shamanTime.ClassSets.ClaimedBy(), nil)
expect("CT: Schmuck-Einstellung bleibt an", cooldownTime.db.cdTrinkets, true)

-- Schmuck: nur STF zeigt ihn
state.equippedIds = { [13] = 1234 }
local hasSlot = function(ns)
  for _, e in ipairs(ns.CooldownBar.BuildEntries()) do if e.kind == "slot" then return true end end
  return false
end
expect("CT zeigt keinen Schmuck", hasSlot(cooldownTime), false)

-- eigene Einträge bleiben
cooldownTime.db.cdSpells[#cooldownTime.db.cdSpells + 1] = 324
expectTrue("eigener Zauber bleibt bei CT", (function()
  for _, e in ipairs(cooldownTime.CooldownBar.BuildEntries()) do if e.id == 324 then return true end end
end)())

-- Kein Chat-Hinweis (der Hinweis steht nur in den Einstellungen)
local chat = 0
for _, line in ipairs(wow.printed) do
  if line:find("Shaman Time Forever", 1, true) and line:find("Cooldown Time", 1, true) then chat = chat + 1 end
end
expect("kein Chat-Hinweis", chat, 0)
SlashCmdList.COOLDOWNTIME("")
local function isNote(f)
  return f._text and f._text:find("Shaman Time Forever", 1, true) and f._text:find("Cooldown Time", 1, true)
end
local found = wow.findFrame(isNote)
expectTrue("Hinweis auf der Alarm-Seite", found ~= nil)

-- Ohne Level Time: die Seiten von STF stehen mit vollem Namen in der Seitenleiste von Cooldown Time, /stf öffnet sie
expectTrue("STF kennt den Gastgeber Cooldown Time", shamanTime.hostApi ~= nil and shamanTime.hostApi ~= cooldownTime)
local window = cooldownTime.OptionsWindow
local stfPages = {}
for _, entry in ipairs(window.PageKeys()) do
  if entry.sub and entry.sub:find("_SHAMANTIMEFOREVER$") then
    stfPages[#stfPages + 1] = entry.sub
    expect("Seite unter Cooldown Time: " .. entry.sub, entry.tab, "OPTIONS_TAB_COOLDOWNTIME")
  end
end
expectTrue("Seiten von STF in der Seitenleiste", #stfPages >= 4)
expect("Titel mit vollem Namen", cooldownTime.L[stfPages[1]], "Shaman Time Forever: " .. cooldownTime.L.CT_PAGE_ALERTS)
window.panel:Hide()
SlashCmdList.SHAMANTIMEFOREVER("")
expectTrue("/stf öffnet das Fenster von Cooldown Time", window.panel:IsShown())
local _, sub = window.CurrentPage()
expect("... auf der ersten Seite von STF", sub, stfPages[1])
SlashCmdList.SHAMANTIMEFOREVER("")
expectTrue("/stf schließt es wieder", not window.panel:IsShown())

expect("keine Fehler", #wow.errors, 0)
expect("Schamane: nicht ausgeschaltet", #wow.disabledAddOns, 0)

-- Vorbereitungszeile und Erinnerung nur einmal: Cooldown Time schweigt, wo das Klassen-Addon zeigt
state.instance = { name = "Dungeon", type = "party" }
wow.fire("PLAYER_ENTERING_WORLD")
wow.runTimers()
wow.update(1)
expect("STF: Vorbereitungszeile", shamanTime.PrepBar.State().shown, true)
expect("CT: keine zweite Zeile", cooldownTime.PrepBar.State().shown, false)
expectTrue("STF: Erinnerung", shamanTime.PrepBar.State().toast and shamanTime.PrepBar.State().toast:IsShown())
expectTrue("CT: keine zweite Erinnerung", cooldownTime.PrepBar.State().toast == nil)

-- Gleichnamige eingeklappte Abschnitte beider Addons starten beide eingeklappt
window.panel:Show()
for _, entry in ipairs(window.PageKeys()) do
  if entry.sub then window.ShowPage(entry.sub) end
end
window.Refresh(cooldownTime.db)
local title, headers = cooldownTime.L.CT_SECTION_WHEN_COOLDOWNS, {}
wow.findFrame(function(frame)
  local label = rawget(frame, "label")
  local text = label and label._text
  if type(text) == "string" and text:sub(1, #title) == title and rawget(frame, "toggle") then
    headers[#headers + 1] = frame.toggle:GetTexture()
  end
  return false
end)
expect("zwei gleichnamige Abschnitte", #headers, 2)
expect("beide gleich eingeklappt", headers[2], headers[1])
