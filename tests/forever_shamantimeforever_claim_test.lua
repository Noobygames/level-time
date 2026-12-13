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

expect("keine Fehler", #wow.errors, 0)
