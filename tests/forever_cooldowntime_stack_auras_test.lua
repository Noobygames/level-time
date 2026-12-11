-- Cooldown Time in WoW Forever: Stapel-Auren (Bild-Kranz um den Charakter). Ohne Sperre schaltet Lua die Schichten nach
-- den Stapeln, im Kampf baut und schaltet nur Blizzards Container.
local stackAuras = cooldownTime.StackAuras
local state = wow.state

wow.login({ class = "SHAMAN" })
wow.advance(1)

local function layers() local s = stackAuras.State().auras[1]; return s.luaLayers, s.luaMax, s.luaTextures end
local function setStacks(count)
  state.buffs = count > 0 and { { name = "Waffe des Mahlstroms", spellId = 408505, icon = 1, applications = count } } or {}
  wow.fire("UNIT_AURA", "player")
  wow.update(1)
end

local built = stackAuras.State()
expect("ein Kranz", #built.auras, 1)
expect("Maelstrom: Ring", built.auras[1].layout, "Ring")
expect("Container gebaut", built.built, true)
expect("je Stufe ein Knopf", built.auras[1].slots[3], 1)
expect("Max-Stufe", built.auras[1].slots.Max, 1)
expect("ohne Sperre Halter durchsichtig", built.holderAlpha, 0)
expectTrue("Edit-Modus-Registrierung", cooldownTime.Frames.Get("stackAuras") ~= nil)

for count = 0, 5 do
  setStacks(count)
  local shown, max, textures = layers()
  expect("Schichten bei " .. count .. " Stapeln", shown, count)
  expect("Ring: zwei Motive je Stufe bei " .. count, textures, 2 * count)
  expect("Max-Kranz bei " .. count .. " Stapeln", max, count == 5)
end

-- Kampf: Lua zeigt nichts, nur Blizzards Halter wird sichtbar; eigene Knöpfe bleiben unberührt
state.combatLockdown, state.aurasSecret = true, true
wow.fire("PLAYER_REGEN_DISABLED")
wow.update(1)
expect("im Kampf keine Lua-Schichten", (layers()), 0)
expect("im Kampf Halter sichtbar", stackAuras.State().holderAlpha, 1)
expect("keine abgewiesenen Zugriffe", state.auraButtonDenied, nil)

state.combatLockdown, state.aurasSecret = false, false
wow.fire("PLAYER_REGEN_ENABLED")
wow.update(1)
setStacks(2)
expect("nach dem Kampf wieder Lua", (layers()), 2)
expect("Halter wieder durchsichtig", stackAuras.State().holderAlpha, 0)

cooldownTime.db.saEnabled = false
cooldownTime.ApplySettings()
expect("abgeschaltet: keine Schichten", (layers()), 0)

-- Layouts: Motive je Stufe (Ring 2, Top 1, Sides 2), Kranz-Texturen (Ring 1, Top 1, Sides 2), Proc 6 Motive
local sprites = cooldownTime.AuraSprites
local expected = { Ring = { 2, 1 }, Top = { 1, 1 }, Sides = { 2, 2 } }
local parent = CreateFrame("Frame")
for name, want in pairs(expected) do
  for step = 1, 5 do
    expect(name .. " Stufe " .. step, #sprites.Compose(parent, "Fire", name, step), want[1])
  end
  expect(name .. " Kranz", #sprites.Compose(parent, "Fire", name, "Max"), want[2])
end
expect("Proc", #sprites.Compose(parent, "Fire", "Ring", "Proc"), 6)
