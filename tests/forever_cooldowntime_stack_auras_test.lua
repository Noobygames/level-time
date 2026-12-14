-- Cooldown Time in WoW Forever: Stapel-Auren (Bild-Kranz um den Charakter). Ohne Sperre schaltet Lua die Schichten nach
-- den Stapeln, im Kampf baut und schaltet nur Blizzards Container.
local stackAuras = cooldownTime.StackAuras
local state = wow.state

-- Level Time baut den Reiter "Cooldown Time" schon beim Laden: die Stapel-Auren der Klasse sind vor dem Login bekannt
state.class = "SHAMAN"
expect("Einstellungen vor dem Login: Waffe des Mahlstroms", stackAuras.Rules()[1] and stackAuras.Rules()[1].id, "maelstrom")
expect("Thema vor dem Login", stackAuras.Theme(stackAuras.Rules()[1]), "Lightning")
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
expect("Standardgröße um den Charakter", cooldownTime.Frames.GetScale("stackAuras"), 1.6)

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

-- Formen (LT-727): je Stufe und Max ein Bild, bei zwei Armen (Ring, Capsule, Sides) ein gespiegeltes Paar
local sprites = cooldownTime.AuraSprites
local expected = { Ring = 2, Capsule = 2, Top = 1, Sides = 2,
  RingLayers = 2, CapsuleLayers = 2, TopLayers = 1, SideLayers = 2 }
local parent = CreateFrame("Frame")
for name, want in pairs(expected) do
  for _, step in ipairs({ 1, 2, 3, 4, 5, "Max" }) do
    expect(name .. " Stufe " .. step, #sprites.Compose(parent, "Fire", 3, name, step), want)
  end
end
-- Jeder Stil jeder Art hat Lagen für alle Formen und Stufen (sonst Fehler beim Gestalten)
local missing = 0
for _, theme in ipairs(sprites.THEMES) do
  for style = 1, sprites.STYLES do
    for _, shape in ipairs(sprites.SHAPES) do
      for step = 1, 6 do
        local piece = cooldownTime.AuraStyleData.pieces[theme.key][style][shape][step]
        if not piece or #piece ~= 4 then missing = missing + 1 end
      end
    end
  end
end
expect("Lagen vollständig", missing, 0)
local pair = sprites.Compose(parent, "Frost", 2, "Sides", 3)
local left1, left2 = select(4, pair[1]:GetPoint(1)), select(4, pair[2]:GetPoint(1))
expect("gespiegelter Arm: links + Breite + rechts = 256", left1 + pair[1]:GetWidth() + left2, 256)
expectTrue("Pfad mit Art, Stil, Form, Stufe", pair[1]:GetTexture():find("Frost\\2_Sides_3.tga", 1, true) ~= nil)
-- Schicht-Formen: eigene Stufen-Bilder, Max von der Grundform
expectTrue("Schicht-Stufe eigenes Bild", sprites.Path("Fire", 1, "SideLayers", 2):find("Fire\\1_SideLayers_2.tga", 1, true) ~= nil)
expectTrue("Schicht-Max von der Grundform", sprites.Path("Fire", 1, "SideLayers", "Max"):find("Fire\\1_Sides_Max.tga", 1, true) ~= nil)

-- Auswahl von Thema und Anordnung (LT-726): Lua-Schichten und die Texturen in Blizzards Containern folgen
cooldownTime.db.saEnabled = true
cooldownTime.ApplySettings()
local function current() return stackAuras.State().auras[1] end
local function pick(key, value)
  cooldownTime.SetBatch(function(db) db[key].maelstrom = value end)
  wow.update(1)
end
expectTrue("Vorgabe Blitz", current().luaPath:find("Lightning\\1_Ring", 1, true) ~= nil)

expect("Vorgabe Ring: Container zeigt 12 Texturen", current().slotTextures, 12)

setStacks(3)
pick("saTheme", "Fire")
expectTrue("Thema Feuer in der Lua-Schicht", current().luaPath:find("Fire\\", 1, true) ~= nil)
expectTrue("Thema Feuer im Container", current().slotPath:find("Fire\\", 1, true) ~= nil)
expect("gezeigte Schichten bleiben bei Themenwechsel", current().luaLayers, 3)
pick("saStyle", 4)
expectTrue("Stil 4 in der Lua-Schicht", current().luaPath:find("Fire\\4_", 1, true) ~= nil)
expectTrue("Stil 4 im Container", current().slotPath:find("Fire\\4_", 1, true) ~= nil)
pick("saStyle", 9)
expectTrue("ungültiger Stil: Vorgabe 1", current().luaPath:find("Fire\\1_", 1, true) ~= nil)
pick("saLayout", "Capsule")
expect("Kapsel: zwei Texturen je Stufe", current().luaTextures, 6)

pick("saLayout", "Top")
expect("Top: eine Textur je Stufe in Lua", current().luaTextures, 3)
expect("Top: Container 5 Stufen + Max", current().slotTextures, 6)
pick("saLayout", "Sides")
expect("Sides: zwei Texturen je Stufe", current().luaTextures, 6)
expect("Sides: Container 10 + 2 Max", current().slotTextures, 12)

-- Änderung im Kampf wirkt erst danach
wow.state.combatLockdown, wow.state.aurasSecret = true, true
wow.fire("PLAYER_REGEN_DISABLED")
pick("saTheme", "Frost")
pick("saLayout", "Ring")
expectTrue("im Kampf noch Feuer", current().slotPath:find("Fire\\", 1, true) ~= nil)
expect("im Kampf noch Sides", current().slotTextures, 12)
wow.state.combatLockdown, wow.state.aurasSecret = false, false
wow.fire("PLAYER_REGEN_ENABLED")
wow.update(1)
expectTrue("nach dem Kampf Frost", current().slotPath:find("Frost\\", 1, true) ~= nil)
pick("saLayout", "Top")
expect("nach dem Kampf Top", current().slotTextures, 6)

-- Wiederholtes Umstellen legt keine neuen Texturen an (Reserve höchstens 2 je Stufe)
for _, layout in ipairs({ "Sides", "Ring", "Top", "Sides" }) do pick("saLayout", layout) end
local baseline = current().allTextures  -- Reserve für die größte Anordnung ist angelegt
for i = 1, 20 do
  pick("saTheme", i % 2 == 0 and "Arcane" or "Holy")
  pick("saLayout", ({ "Ring", "Top", "Sides", "Capsule" })[i % 4 + 1])
end
expect("Texturen wachsen nicht", current().allTextures, baseline)
expect("kein neuer Container", stackAuras.State().auras[1].slots[3], 1)

-- Blizzard richtet denselben Knopf erneut ein (Forever: viele Male): keine zweite Leiste, alte Bilder ziehen beim
-- Umstellen mit (vorher blieben alte Formen am Knopf stehen und zeigten sich im Kampf übereinander)
local reinit
for _, candidate in ipairs(wow.state.auraContainers) do
  for key, group in pairs(candidate._groups) do
    if key == "stackAuramaelstrom3" then reinit = group end
  end
end
local before = current().allTextures
local barBefore = reinit.button._applicationBar
for _ = 1, 5 do reinit.options.initializeFrame(reinit.button) end
expect("erneut eingerichtet: gleiche Leiste", reinit.button._applicationBar, barBefore)
expect("erneut eingerichtet: keine neuen Texturen", current().allTextures, before)
pick("saLayout", "Capsule")
expectTrue("Knopf-Schicht zieht mit", current().slotPath:find("_Capsule_", 1, true) ~= nil)
pick("saTheme", "Unsinn")
expectTrue("ungültiges Thema: Vorgabe", current().luaPath:find("Lightning\\", 1, true) ~= nil)

-- Einstellungen: Auswahl, Anordnung, Vorschau
SlashCmdList.COOLDOWNTIME("")
expectTrue("Option Thema", #cooldownTime.OptionsWindow.Search(cooldownTime.L.CT_SA_THEME) > 0)
expectTrue("Option Anordnung", #cooldownTime.OptionsWindow.Search(cooldownTime.L.CT_SA_LAYOUT) > 0)
expectTrue("Option Stil", #cooldownTime.OptionsWindow.Search(cooldownTime.L.CT_SA_STYLE) > 0)

-- Vorschau-Feld der Seite "Auren": spielt die Stapel ab, zeigt die Auswahl sofort, auch wenn die Funktion aus ist
local preview = cooldownTime.StackAuraPreview
cooldownTime.OptionsWindow.ShowPage("CT_PAGE_AURAS")
wow.update(0.5)
local seen, sawMax, sawEmpty = {}, false, false
for _ = 1, 10 do
  local box = preview.State()[1]
  seen[box.stacks] = true
  expect("gezeigte Stufen = Stapel", box.shownSteps, box.stacks)
  expect("Max nur bei vollen Stapeln", box.max, box.stacks == 5)
  sawMax = sawMax or box.max
  sawEmpty = sawEmpty or box.stacks == 0
  wow.update(0.5)
end
expectTrue("Vorschau sichtbar", preview.State()[1].visible)
expectTrue("Stapel 1..5 durchgespielt", seen[1] and seen[3] and seen[5])
expectTrue("volle Stufe gezeigt", sawMax)
expectTrue("leer gezeigt", sawEmpty)
pick("saTheme", "Fire")
pick("saStyle", 3)
pick("saLayout", "Capsule")
preview.Refresh()
expectTrue("Vorschau: Auswahl übernommen", preview.State()[1].path:find("Fire\\3_Capsule_1.tga", 1, true) ~= nil)
cooldownTime.Set("saEnabled", false)
preview.Refresh()
expectTrue("aus: blass, aber da", preview.State()[1].alpha < 1)
cooldownTime.Set("saEnabled", true)
cooldownTime.OptionsWindow.ShowPage("CT_PAGE_SOUNDS")
local frozen = preview.State()[1].stacks
wow.update(2)
expect("andere Seite: kein Takt", preview.State()[1].stacks, frozen)

-- Leiste oben im Feld der Seite "Auren" (LT-729): Zeile Buffs mit fehlendem Buff, darunter Zeile Debuffs
local auraView = cooldownTime.BarPreview.Instance(cooldownTime.BarPreview.AURAS)
cooldownTime.OptionsWindow.ShowPage("CT_PAGE_AURAS")
cooldownTime.db.abShowBuffs, cooldownTime.db.abShowDebuffs, cooldownTime.db.abShowMissing = true, true, true
cooldownTime.db.abIconSize, cooldownTime.db.abSpacing, cooldownTime.db.abGrow = 32, 4, "right"
cooldownTime.ApplySettings()
local strip = cooldownTime.BarPreview.State(auraView)
expect("Aura-Vorschau: drei Buffs und zwei Debuffs", #strip.buttons, 5)
expect("Aura-Vorschau: Debuff-Zeile darunter", strip.buttons[4].y, -36)
expectTrue("Aura-Vorschau: fehlender Buff abgedunkelt", strip.buttons[3].alpha < 1)
cooldownTime.Set("abShowMissing", false)
expect("Aura-Vorschau: ohne fehlenden Buff vier", #cooldownTime.BarPreview.State(auraView).buttons, 4)
cooldownTime.db.abGrow = "down"
cooldownTime.ApplySettings()
expect("Aura-Vorschau abwärts: Debuff-Spalte daneben", cooldownTime.BarPreview.State(auraView).buttons[3].x, 36)
