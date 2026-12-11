-- Cooldown Time in WoW Forever: Aura-Töne (Assist/AuraSounds.lua). gained/faded laufen über AddAuraSound (der Client spielt,
-- Lua schweigt), Stapelton nur über Lua, Registrierungen nur ohne Kampf, Stumm und Kanal, eigene Auren, Zielwechsel.
local sounds = cooldownTime.AuraSounds
local state = wow.state

local LIGHTNING_SHIELD, FLAME_SHOCK = 10432, 10448
state.knownSpells = { [LIGHTNING_SHIELD] = true, [FLAME_SHOCK] = true, [8050] = true }
wow.login({ class = "SHAMAN" })
wow.advance(1)
wow.update(1)

local RAID, READY = 567397, 567409
local KEY = "324"  -- erste Rang-ID des Blitzschlagschilds

local function registrations()
  local list = {}
  -- nur die Töne dieses Moduls (sie setzen den Kanal; die Alarm-Töne der Regeln nicht)
  for _, entry in pairs(state.auraSounds) do
    if entry.info.outputChannel then list[#list + 1] = entry end
  end
  return list
end
local function played() return #state.soundFiles end

local targets = sounds.Targets()
expect("Voreinstellungen: Schild und Flammenschock", #targets, 2)
expect("Schlüssel ist die erste Rang-ID", targets[1].key, KEY)

-- gained/faded: AddAuraSound für alle Ränge, Lua spielt nicht
sounds.Set(KEY, "gained", RAID)
sounds.Set(KEY, "faded", READY)
expect("Registrierungen je Rang und Trigger", #registrations(), 14)
local first = registrations()[1]
expect("Einheit", first.info.unitToken, "player")
expect("Kanal", first.info.outputChannel, "Master")
expectTrue("Gained gedeckt", sounds.State().covered[KEY .. "|added"])
state.buffs = {}
wow.fire("UNIT_AURA", "player")
state.buffs = { { name = "Schild", spellId = LIGHTNING_SHIELD, icon = 136048, applications = 1,
  duration = 600, expirationTime = GetTime() + 300 } }
wow.fire("UNIT_AURA", "player")
expect("Client spielt: Lua schweigt bei gained", played(), 0)

-- gleiche Werte: keine neuen Registrierungen
local ids = {}
for id, entry in pairs(state.auraSounds) do
  if entry.info.outputChannel then ids[id] = true end
end
cooldownTime.ApplySettings()
for id in pairs(ids) do expectTrue("Registrierung bleibt", state.auraSounds[id] ~= nil) end

-- Kampf: nichts wird neu gebaut, Änderung wartet bis nach dem Kampf
state.combatLockdown, state.aurasSecret = true, true
wow.fire("PLAYER_REGEN_DISABLED")
local before = #registrations()
sounds.Set(KEY, "gained", READY)
expect("im Kampf keine Neuregistrierung", #registrations(), before)
expect("im Kampf keine Lua-Töne", played(), 0)
state.combatLockdown, state.aurasSecret = false, false
wow.fire("PLAYER_REGEN_ENABLED")
expectTrue("nach dem Kampf mit neuem Ton", registrations()[1].info.soundFileID ~= nil)
local gained = 0
for _, entry in ipairs(registrations()) do
  if entry.trigger == Enum.UnitAuraSoundTrigger.Added and entry.info.soundFileID == READY then gained = gained + 1 end
end
expect("gained neu registriert", gained, 7)

-- Stapelton: Lua, exakt ab N, nur bei Überschreiten; erster Stand und Sperre ohne Ton
sounds.Set(KEY, "stack", RAID)
sounds.Set(KEY, "stacks", 3)
state.buffs = { { name = "Schild", spellId = LIGHTNING_SHIELD, icon = 136048, applications = 2,
  duration = 600, expirationTime = GetTime() + 300 } }
wow.fire("UNIT_AURA", "player")
expect("2 Stapel: noch kein Ton", played(), 0)
state.buffs[1].applications = 3
wow.fire("UNIT_AURA", "player")
expect("3 Stapel: Stapelton", played(), 1)
expect("Stapelton aus Einstellung", state.soundFiles[1], RAID)
state.buffs[1].applications = 4
wow.fire("UNIT_AURA", "player")
expect("4 Stapel: kein zweiter Ton", played(), 1)
state.combatLockdown, state.aurasSecret = true, true
wow.fire("PLAYER_REGEN_DISABLED")
state.buffs[1].applications = 1
wow.fire("UNIT_AURA", "player")
state.buffs[1].applications = 3
wow.fire("UNIT_AURA", "player")
expect("im Kampf kein Lua-Ton", played(), 1)
state.combatLockdown, state.aurasSecret = false, false
wow.fire("PLAYER_REGEN_ENABLED")
wow.fire("UNIT_AURA", "player")
expect("nach dem Kampf: erster Stand ohne Ton", played(), 1)

-- Stumm und Kanal: stumm entfernt die Registrierungen und den Lua-Ton, SFX geht in die Registrierung
cooldownTime.db.asMute = true
cooldownTime.ApplySettings()
expect("stumm: keine Registrierungen", #registrations(), 0)
state.buffs[1].applications = 1
wow.fire("UNIT_AURA", "player")
state.buffs[1].applications = 3
wow.fire("UNIT_AURA", "player")
expect("stumm: kein Stapelton", played(), 1)
cooldownTime.db.asMute = false
cooldownTime.db.asChannel = "SFX"
cooldownTime.ApplySettings()
expect("Kanal in der Registrierung", registrations()[1].info.outputChannel, "SFX")
cooldownTime.db.asChannel = "Master"
cooldownTime.ApplySettings()

-- eigene Aura: Eingabe per ID, Stapelton kommt vom Spieler
expect("unbekannter Zauber abgelehnt", sounds.AddCustom("999999999"), false)
state.spellNames[12345] = "Eigener Buff"
expect("ID angenommen", sounds.AddCustom("12345"), true)
expect("eigene Aura in der Liste", #sounds.Targets(), 3)
sounds.Set("c12345", "gained", RAID)
local found
for _, entry in ipairs(registrations()) do
  if entry.info.spellID == 12345 then found = entry end
end
expectTrue("eigene Aura registriert", found ~= nil)
sounds.RemoveCustom(12345)
expect("entfernt samt Einstellung", cooldownTime.db.asSounds.c12345, nil)

-- Debuff am Ziel: Zielwechsel nimmt den Stand ohne Ton neu auf
sounds.Set("8050", "stack", READY)
sounds.Set("8050", "stacks", 2)
state.units.target = { name = "Wolf" }
state.targetDebuffs = { { spellId = FLAME_SHOCK, duration = 12, expirationTime = GetTime() + 8, applications = 5 } }
wow.fire("PLAYER_TARGET_CHANGED")
expect("Zielwechsel: erster Stand ohne Ton", played(), 1)
state.targetDebuffs = {}
wow.fire("UNIT_AURA", "target")
state.targetDebuffs = { { spellId = FLAME_SHOCK, duration = 12, expirationTime = GetTime() + 8, applications = 2 } }
wow.fire("UNIT_AURA", "target")
expect("Debuff mit 2 Stapeln: Ton", played(), 2)
expect("Ton des Debuffs", state.soundFiles[2], READY)

-- Seite Töne
cooldownTime.ShowOptionsPage()
expectTrue("Seite Töne vorhanden", cooldownTime.OptionsWindow ~= nil)
expect("keine Lua-Fehler", #wow.errors, 0)
