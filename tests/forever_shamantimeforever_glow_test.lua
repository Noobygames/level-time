-- Shaman Time Forever: Leuchten auf der Aktionsleiste (LT-754). Mahlstrom ab 5 Stapeln lässt Blitzschlag leuchten,
-- Freizaubern Feuernova; außer Kampf schaltet Lua, im Kampf ein Halter mit Blizzards Aura-Container über dem Knopf.
-- Blizzards Proc-Leuchten unterdrückt unseres; Leisten-Wechsel ordnet neu zu; der Editor wählt den Zauber.
local glow, editor = shamanTime.ActionGlow, shamanTime.AlertEditor
local state = wow.state
-- Feuernova in Forever = Rune 408345 (eine ID, kein Rang); NOVA1/NOVA3 bleiben gleichnamig für den Rangvergleich
local BOLT1, BOLT4, NOVA1, NOVA3, FROST = 403, 529, 408345, 408345, 8042

C_Texture = { GetAtlasInfo = function() return { width = 1, height = 1 } end }  -- Flipbook-Atlas vorhanden
state.spellNames[408505], state.spellNames[16246] = "Waffe des Mahlstroms", "Freizaubern"
state.spellNames[BOLT1], state.spellNames[BOLT4] = "Blitzschlag", "Blitzschlag"
state.spellNames[NOVA1], state.spellNames[NOVA3], state.spellNames[FROST] = "Feuernova", "Feuernova", "Erdschock"
state.spellBook = { { BOLT1 }, { BOLT4 }, { NOVA3 }, { FROST } }
-- Blizzards Hauptleiste: Platz 1 Blitzschlag Rang 4, Platz 2 Feuernova Rang 3
for index = 1, 12 do
  local button = CreateFrame("CheckButton", "ActionButton" .. index, UIParent)
  button.action = index
  button:SetSize(45, 45)
end
-- Feuernova als Makro wie im Spiel (2026-12-13)
state.actions = { [1] = { "spell", BOLT4 }, [2] = { "macro", NOVA3, "spell" }, [3] = { "spell", FROST } }

wow.login({ class = "SHAMAN" })
local function tick() wow.advance(1) wow.update(1) end
tick()

local function rule(id)
  for _, entry in ipairs(glow.State().rules) do
    if entry.id == id then return entry end
  end
end
local function stacks(count, extra)
  local buffs = {}
  if count > 0 then buffs[1] = { name = "Waffe des Mahlstroms", spellId = 408505, icon = 1, applications = count } end
  if extra then buffs[#buffs + 1] = extra end
  state.buffs = buffs
  tick()
end

local bolt = rule("maelstrom")
expect("Mahlstrom: Blitzschlag gewählt", bolt.spell, BOLT1)
expect("Ränge im Zauberbuch", table.concat(bolt.ranks, ","), BOLT1 .. "," .. BOLT4)
expect("Knopf mit Rang 4 gefunden", #bolt.slots, 1)
expect("Knopf ActionButton1", bolt.slots[1].button, "ActionButton1")
expect("Freizaubern: Feuernova auf ActionButton2", rule("clearcasting").slots[1].button, "ActionButton2")
expect("Schild (fehlt) ohne Leuchten", rule("shamanShield"), nil)

stacks(4)
expect("4 Stapel: kein Leuchten", rule("maelstrom").slots[1].glowShown, false)
stacks(5)
expect("5 Stapel: Leuchten", rule("maelstrom").slots[1].glowShown, true)
expect("Freizaubern fehlt: Feuernova dunkel", rule("clearcasting").slots[1].glowShown, false)
stacks(0, { name = "Freizaubern", spellId = 16246, icon = 1, applications = 0 })
expect("Freizaubern: Feuernova leuchtet", rule("clearcasting").slots[1].glowShown, true)
expect("Mahlstrom weg: Blitzschlag dunkel", rule("maelstrom").slots[1].glowShown, false)

-- Hauptschalter aus: nichts leuchtet, an: wieder da
shamanTime.Set("actionGlow", false)
tick()
expect("Schalter aus: Feuernova dunkel", rule("clearcasting").slots[1] and rule("clearcasting").slots[1].glowShown or false, false)
shamanTime.Set("actionGlow", true)
tick()
expect("Schalter an: Feuernova leuchtet", rule("clearcasting").slots[1].glowShown, true)

-- Kampf: Container-Halter über dem Knopf, Lua-Leuchten aus; Container-Knopf fängt keine Klicks
local slot = rule("maelstrom").slots[1]
expect("Container gebaut", slot.container, true)
expect("außer Kampf Halter durchsichtig", slot.holderAlpha, 0)
local container
for _, candidate in ipairs(state.auraContainers) do
  if candidate._groups.actionGlowmaelstrom1 then container = candidate end
end
local auraButton = container._groups.actionGlowmaelstrom1.button
expect("Container-Knopf ohne Maus", auraButton._mouse, false)
expect("Schwelle 5 an der Leiste", auraButton._applicationBarOptions.minApplications, 5)
local holder = container._parent
expect("Halter 1,4-fach über dem Knopf", holder:GetWidth(), 45 * 1.4)
local point = holder._points[#holder._points]
expect("Halter an ActionButton1", point[2], ActionButton1)
state.combatLockdown, state.aurasSecret = true, true
wow.fire("PLAYER_REGEN_DISABLED")
tick()
expect("Kampf: Halter sichtbar", rule("maelstrom").slots[1].holderAlpha, 1)
expect("Kampf: Lua-Leuchten aus", rule("maelstrom").slots[1].glowShown, false)
expect("keine abgewiesenen Zugriffe", state.auraButtonDenied, nil)

-- Leiste im Kampf wechseln: Halter wandert auf den neuen Knopf
state.actions[1], state.actions[5] = nil, { "spell", BOLT1 }
wow.fire("ACTIONBAR_SLOT_CHANGED", 1)
tick()
expect("Kampf: Halter auf ActionButton5", rule("maelstrom").slots[1].button, "ActionButton5")
expect("Versetzen gezählt", glow.State().reanchorAttempts, 1)
state.combatLockdown, state.aurasSecret = false, false
wow.fire("PLAYER_REGEN_ENABLED")
tick()
expect("nach dem Kampf Halter durchsichtig", rule("maelstrom").slots[1].holderAlpha, 0)

-- Blizzards Proc-Leuchten auf Blitzschlag: unseres bleibt aus
stacks(5)
expect("5 Stapel nach dem Kampf: Leuchten", rule("maelstrom").slots[1].glowShown, true)
wow.fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", BOLT1)
tick()
expect("Blizzard leuchtet: unseres aus", rule("maelstrom").slots[1].glowShown, false)
wow.fire("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", BOLT1)
tick()
expect("Blizzard aus: unseres wieder an", rule("maelstrom").slots[1].glowShown, true)

-- Blitzschlag als Makro (Forever: Makro mit Zauber liefert "macro", Spell-ID, "spell"); leeres Makro zählt nicht
state.actions[5], state.actions[6] = { "macro", BOLT4, "spell" }, { "macro", 7, nil }
wow.fire("ACTIONBAR_SLOT_CHANGED", 5)
tick()
expect("Makro mit Blitzschlag gefunden", rule("maelstrom").slots[1].button, "ActionButton5")
expect("Makro leuchtet bei 5 Stapeln", rule("maelstrom").slots[1].glowShown, true)
expect("Makro ohne Zauber: kein Knopf", #rule("maelstrom").slots, 1)
state.actions[5], state.actions[6] = { "spell", BOLT1 }, nil
wow.fire("ACTIONBAR_SLOT_CHANGED", 5)
tick()

-- Editor: "keiner" bleibt aus (überschreibt die Voreinstellung Blitzschlag), dann Erdschock wählen
SlashCmdList.SHAMANTIMEFOREVER("")
local window = shamanTime.OptionsWindow
editor.Select("maelstrom")
window.ShowPage("CT_PAGE_EDITOR")
shamanTime.ApplySettings()
local dropdown = shamanTime.Dropdown or addon.Dropdown
local realOpen, shown = dropdown.Open, nil
dropdown.Open = function(_, options) shown = options end
local function pick(key)
  shown = nil
  local found
  for _, candidate in ipairs(window.Search(shamanTime.L.CT_EDITOR_ACTIONGLOW)) do
    if candidate.tipKey == "CT_EDITOR_ACTIONGLOW_TIP" then found = candidate end  -- im eingeklappten Abschnitt "Aussehen"
  end
  expectTrue("Eintrag Aktionsleiste", found ~= nil)
  found.right._scripts.OnClick(found.right, "LeftButton")
  expectTrue("Liste geöffnet", shown ~= nil)
  shown.onPick(key)
  tick()
end
pick("none")
expect("keiner gespeichert", shamanTime.db.ruleCfg.maelstrom.glowSpell, "none")
expect("keiner: kein Knopf leuchtet", rule("maelstrom").slots[1].glowShown, false)
expect("keiner: kein Knopf zugeordnet", rule("maelstrom").slots[1].button, nil)
pick(FROST)
expect("Erdschock gewählt", rule("maelstrom").slots[1].button, "ActionButton3")
expect("Erdschock leuchtet", rule("maelstrom").slots[1].glowShown, true)
pick(BOLT4)
expect("Blitzschlag aus der Liste (höchster Rang)", rule("maelstrom").slots[1].glowShown, true)
local keys = {}
for _, choice in ipairs(shown.entries) do keys[#keys + 1] = tostring(choice.key) end
expect("Liste: keiner + Zauberbuch, Ränge als ein Eintrag", table.concat(keys, ","), "none,529,408345,8042")
shamanTime.RuleConfig.Reset(shamanTime.AuraRules.FindForPlayer("maelstrom"))
pick(FROST)
expect("Voreinstellung Rang 1 zeigt auf die Zeile Blitzschlag", shown.current, BOLT4)
shamanTime.RuleConfig.Reset(shamanTime.AuraRules.FindForPlayer("maelstrom"))
tick()

-- Sperre ohne Kampf: neue Knöpfe bauen keinen Container
local containers = #state.auraContainers
state.aurasSecret = true
state.actions[7] = { "spell", BOLT1 }
wow.fire("ACTIONBAR_SLOT_CHANGED", 7)
tick()
expect("gesperrt: kein neuer Container", #state.auraContainers, containers)
state.aurasSecret = false
wow.fire("ADDON_RESTRICTION_STATE_CHANGED")
tick()
expect("Sperre vorbei: zweiter Knopf zugeordnet", #rule("maelstrom").slots, 2)
expectTrue("Sperre vorbei: Container gebaut", #state.auraContainers > containers)
dropdown.Open = realOpen
expect("keine Lua-Fehler", #wow.errors, 0)
