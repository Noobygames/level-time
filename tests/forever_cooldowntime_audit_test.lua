-- LT-813: Befunde des Audits zu Cooldown Time (WoW Forever ohne IsPlayerSpell): Bedingungen im Kampf, "bekannt"-Prüfung,
-- geschützte Zugriffe, Restzeit, Hauptschalter Leuchten, geteilter Buff-Scan, Zurücksetzen, Stapel-Ton, neue Zauber.
local state = wow.state
local alerts, Rules = cooldownTime.AuraAlerts, cooldownTime.AuraRules

IsPlayerSpell = nil  -- Forever ohne loadDeprecationFallbacks
local SHIELD, STORMSTRIKE, MAELSTROM = 10432, 17364, 408505
state.spellNames[SHIELD], state.spellNames[STORMSTRIKE] = "Blitzschlagschild", "Sturmschlag"
state.spellNames[MAELSTROM], state.spellNames[403] = "Waffe des Mahlstroms", "Blitzschlag"
state.spellBook = { { 403 } }
state.knownSpells = { [403] = true }
for index = 1, 12 do
  local button = CreateFrame("CheckButton", "ActionButton" .. index, UIParent)
  button.action = index
  button:SetSize(45, 45)
end
state.actions = { [1] = { "spell", 403 } }

wow.login({ class = "SHAMAN" })
local function tick() wow.advance(1) wow.update(1) end
tick()

local function rule(id)
  for _, entry in ipairs(alerts.State().rules) do
    if entry.id == id then return entry end
  end
end
local shieldRule = Rules.FindForPlayer("shamanShield")
local function fight(on)
  state.combatLockdown, state.aurasSecret, state.inCombat = on, on, on
  wow.fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
  tick()
end

-- 3: ohne IsPlayerSpell zählt nur, was der Spieler wirklich kennt
expect("Schild nicht gelernt: keine Warnung", rule("shamanShield").viewIconShown, false)
expect("Sturmschlag nicht gelernt", cooldownTime.CooldownSpells.IsKnown(STORMSTRIKE), false)
state.knownSpells[SHIELD] = true
tick()
expect("Schild gelernt: Warnung", rule("shamanShield").viewIconShown, true)

-- 1: "nur im Kampf" und der Ausschalter wirken auch im Kampf
cooldownTime.Conditions.Set("alert:shamanShield", "combat", true)
tick()
expect("nur im Kampf: draußen still", rule("shamanShield").viewIconShown, false)
fight(true)
expect("nur im Kampf: im Kampf", rule("shamanShield").viewIconShown, true)
cooldownTime.db.disabled.shamanShield = true
tick()
expect("im Kampf abgeschaltet", rule("shamanShield").viewIconShown, false)
cooldownTime.db.disabled.shamanShield = nil
tick()
expect("im Kampf wieder an", rule("shamanShield").viewIconShown, true)
wow.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", SHIELD)
tick()
expect("Neuzaubern: bleibt weg", rule("shamanShield").viewIconShown, false)
fight(false)
cooldownTime.Conditions.Set("alert:shamanShield", "combat", false)
cooldownTime.db.ruleCfg.shamanShield = { cond = "nocombat" }
tick()
expect("nur außerhalb: Warnung", rule("shamanShield").viewIconShown, true)
fight(true)
expect("nur außerhalb: im Kampf weg", rule("shamanShield").viewIconShown, false)
fight(false)
cooldownTime.db.ruleCfg.shamanShield = nil

-- 4: /ct list im Kampf, obwohl Blizzards Stapel-Leiste den Zugriff verweigert
for _, container in ipairs(state.auraContainers) do
  local group = container._groups.maelstrom
  if group then group.button._applicationBar.IsShown = function() error("Attempt to access forbidden object") end end
end
local ok, result = pcall(alerts.State)
expect("Zustand trotz gesperrter Leiste", ok, true)
expectTrue("Leiste als gesperrt gemeldet", ok and result.rules ~= nil)

-- 11: nach einer Aura-Änderung im Kampf bauen alle Container einmal neu auf
local function rebuilds(key)
  for _, container in ipairs(state.auraContainers) do
    if container._groups[key] then return rawget(container, "_rebuilds") or 0 end
  end
end
fight(true)
local before = rebuilds("maelstrom")
wow.fire("UNIT_AURA", "player")
wow.fire("UNIT_AURA", "player")
wow.runTimers()
expect("Alarm-Container: ein Neuaufbau", rebuilds("maelstrom") - before, 1)
fight(false)

-- 7: ein Buff-Scan je Takt, auch mit Alarmen, Leuchten und Stapel-Aura zugleich
local reads, getAura = 0, C_UnitAuras.GetAuraDataByIndex
C_UnitAuras.GetAuraDataByIndex = function(unit, index, filter)
  if unit == "player" and index == 1 then reads = reads + 1 end
  return getAura(unit, index, filter)
end
cooldownTime.db.cdPrepShow = false
cooldownTime.ApplySettings()
tick()
reads = 0
for _ = 1, 4 do
  wow.advance(0.25)
  wow.update(0.25)
end
expectTrue("höchstens ein Scan je Takt: " .. reads, reads > 0 and reads <= 4)
C_UnitAuras.GetAuraDataByIndex = getAura

-- 6: Hauptschalter Leuchten aus bleibt auch nach einem Leisten-Wechsel im Kampf aus
cooldownTime.db.ruleCfg.maelstrom = { glowSpell = 403 }
cooldownTime.ApplySettings()
tick()
local function glowSlot()
  for _, entry in ipairs(cooldownTime.ActionGlow.State().rules) do
    if entry.id == "maelstrom" then return entry.slots[1] end
  end
end
expect("Leuchten am Knopf", glowSlot().button, "ActionButton1")
cooldownTime.Set("actionGlow", false)
tick()
fight(true)
wow.fire("ACTIONBAR_PAGE_CHANGED")
tick()
expect("aus: kein Knopf im Kampf", glowSlot().button, nil)
expect("aus: Halter durchsichtig", glowSlot().holderAlpha, 0)
fight(false)

-- 8: "Zurücksetzen" nimmt auch die Anzeigebedingung mit
cooldownTime.Conditions.Set("alert:shamanShield", "raid", true)
cooldownTime.RuleConfig.Reset(shieldRule)
expect("Bedingung weg", cooldownTime.db.showWhen["alert:shamanShield"], nil)

-- 9: Stapel-Schwelle bleibt, auch ohne gewählten Ton
local sounds = cooldownTime.AuraSounds
sounds.Set("c324", "stacks", 5)
expect("Schwelle vor dem Ton", sounds.Config("c324").stacks, 5)
sounds.Set("c324", "stack", 567)
sounds.Set("c324", "stack", sounds.OFF)
expect("Schwelle nach Aus", sounds.Config("c324").stacks, 5)

-- 5: Restzeit erscheint unter 60 s ohne weiteres Aura-Ereignis
state.buffs = { { name = "Blitzschlagschild", spellId = SHIELD, icon = 136048, applications = 3,
  duration = 600, expirationTime = GetTime() + 90 } }
wow.fire("UNIT_AURA", "player")
local button = cooldownTime.AuraBar.State().rows.buffs.buttons[1]
expect("90 s: Zahl unsichtbar", button.time:GetAlpha(), 0)
for _ = 1, 45 do tick() end
expect("unter 60 s: Zahl sichtbar", button.time:GetAlpha(), 1)

-- 10 und 12: nach dem Bau der Einstellungen gelernter Zauber bekommt seinen Schalter; eingeklappt wird der eigene Abschnitt
SlashCmdList.COOLDOWNTIME("")
local window = cooldownTime.OptionsWindow
window.ShowPage("CT_PAGE_BARS")
local function switchShown()
  local found = wow.findFrame(function(frame)
    return type(frame._text) == "string" and frame._text:find("|t Sturmschlag", 1, true)
  end)
  return found ~= nil and found:IsVisible()
end
expect("ungelernt: kein Schalter", switchShown(), false)
state.knownSpells[STORMSTRIKE] = true
wow.fire("SPELLS_CHANGED")
window.Refresh(cooldownTime.db)
wow.update(1)
expect("gelernt: Schalter da", switchShown(), true)
