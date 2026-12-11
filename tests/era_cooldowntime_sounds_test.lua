-- Cooldown Time in Classic Era: Aura-Töne nur über den lesbaren Pfad (AddAuraSound fehlt, Lua spielt bei UNIT_AURA).
local sounds = cooldownTime.AuraSounds
local state = wow.state

state.knownSpells = { [10432] = true, [10448] = true }
C_UnitAuras.AddAuraSound, C_UnitAuras.RemoveAuraSound = nil, nil
wow.login({ class = "SHAMAN" })
wow.advance(1)
wow.update(1)

local RAID, READY = 567397, 567409
sounds.Set("324", "gained", RAID)
sounds.Set("324", "faded", READY)
expect("keine Registrierungen ohne AddAuraSound", sounds.State().registered, 0)

state.buffs = {}
wow.fire("UNIT_AURA", "player")
expect("erster Stand ohne Ton", #state.soundFiles, 0)
state.buffs = { { name = "Blitzschlagschild", spellId = 10432, icon = 136048, applications = 1,
  duration = 600, expirationTime = GetTime() + 300 } }
wow.fire("UNIT_AURA", "player")
expect("gained: Lua spielt", state.soundFiles[1], RAID)
state.buffs = {}
wow.fire("UNIT_AURA", "player")
expect("faded: Lua spielt", state.soundFiles[2], READY)

cooldownTime.db.asMute = true
state.buffs = { { name = "Blitzschlagschild", spellId = 10432, icon = 136048, applications = 1,
  duration = 600, expirationTime = GetTime() + 300 } }
wow.fire("UNIT_AURA", "player")
expect("stumm: kein Ton", #state.soundFiles, 2)
expect("keine Lua-Fehler", #wow.errors, 0)
