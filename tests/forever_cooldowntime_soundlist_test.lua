-- Cooldown Time: Alarmton-Liste (UI/SoundList.lua), Migration falscher Datei-IDs und optionale LibSharedMedia-Töne.
-- Gespeicherte Werte der alten Version (567481 = Knopfklick, 567478 = Stufenaufstieg) werden beim Login umgeschrieben.
CooldownTimeDB = { settings = { soundFile = 567481,
  asSounds = { ["324"] = { gained = 567481, faded = 567478, stack = 567399, stacks = 3 }, c9 = { gained = 567478 } } } }
wow.login({ class = "SHAMAN" })
wow.advance(1)
wow.update(1)

local Effects = cooldownTime.AlertEffects
local L = cooldownTime.L

expect("Migration: Standardton", cooldownTime.db.soundFile, 567397)
expect("Migration: gained", cooldownTime.db.asSounds["324"].gained, 567397)
expect("Migration: faded", cooldownTime.db.asSounds["324"].faded, 567409)
expect("Migration: richtige ID bleibt", cooldownTime.db.asSounds["324"].stack, 567399)
expect("Migration: Schwelle bleibt", cooldownTime.db.asSounds["324"].stacks, 3)
expect("Migration: eigene Aura", cooldownTime.db.asSounds.c9.gained, 567409)
expect("Schema-Version", cooldownTime.db.schemaVersion, 2)

-- Liste: 40 Töne, Gruppen in fester Reihenfolge, eindeutige IDs, alle Texte übersetzt
local sounds = Effects.SOUNDS
expect("40 Töne", #sounds, 40)
local seen, groups = {}, {}
for _, sound in ipairs(sounds) do
  expectTrue("ID neu " .. sound.file, not seen[sound.file])
  seen[sound.file] = true
  expectTrue("Name übersetzt " .. sound.nameKey, L[sound.nameKey] ~= sound.nameKey)
  expectTrue("Gruppe übersetzt " .. sound.groupKey, L[sound.groupKey] ~= sound.groupKey)
  if groups[#groups] ~= sound.groupKey then groups[#groups + 1] = sound.groupKey end
end
expect("Gruppen zusammenhängend und geordnet", table.concat(groups, ","),
  "CT_SOUND_CAT_WARN,CT_SOUND_CAT_READY,CT_SOUND_CAT_SIGNAL,CT_SOUND_CAT_VOICE")
expect("Schlachtzugswarnung", sounds[1].file, 567397)
expect("Bereitschaftscheck", Effects.SOUNDS[14].file, 567409)

-- ohne LibSharedMedia bleibt die Liste, mit LibSharedMedia kommen Pfad-Töne dazu (idempotent)
Effects.AddSharedMedia()
expect("ohne LSM unverändert", #Effects.SOUNDS, 40)
local oldLibStub = LibStub
local packs = { None = "Interface\\Quiet.ogg", Horn = "Interface\\AddOns\\Pack\\horn.ogg", Gong = 12345 }
LibStub = function(name)
  if name ~= "LibSharedMedia-3.0" then return nil end
  return { List = function() return { "Gong", "Horn", "None" } end, Fetch = function(_, _, key) return packs[key] end }
end
Effects.AddSharedMedia()
Effects.AddSharedMedia()
LibStub = oldLibStub
expect("mit LSM: Pfad- und ID-Töne ohne None", #Effects.SOUNDS, 42)
expect("LSM-Name", Effects.SOUNDS[41].nameKey, "Gong")
expect("LSM-Pfad", Effects.SOUNDS[42].file, "Interface\\AddOns\\Pack\\horn.ogg")
expect("LSM-Gruppe", Effects.SOUNDS[42].groupKey, "CT_SOUND_CAT_LSM")
expect("Pfad als soundFileName", Effects.AuraSoundInfo({}, "a\\b.ogg").soundFileName, "a\\b.ogg")
expect("ID als soundFileID", Effects.AuraSoundInfo({}, 567397).soundFileID, 567397)
