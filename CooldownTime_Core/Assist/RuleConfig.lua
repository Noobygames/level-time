-- Einstellungen je Alarm-Regel (Editor, UI/AlertEditorPage.lua). Gespeichert wird nur die Abweichung vom Standard der
-- Regel in db.ruleCfg[Regel-Id]; Aktiv steht in db.disabled (auch Seite Alarme), Ton aus in db.noSound. Das alte
-- db.noGlow (Schalter "Leuchten" der Seite Alarme, entfernt) wird beim Login in die Leuchtart übernommen.
-- Werte: stacks (Schwelle bei "stacks"), count (höchstens so viele Stück bei "item"),
-- remaining (Sekunden, 0 = aus), cond (any/combat/nocombat/target/group),
-- glow (pulse/edge/both/none), color (Name aus COLORS), sound (Datei-ID, sonst der globale Ton), text (none/time/stacks/both),
-- glowSpell (Spell-ID eines Rangs, der auf der Aktionsleiste leuchtet, oder GLOW_SPELL_NONE; Assist/ActionGlow.lua).
-- Standard je Regel aus rule.defaults, sonst aus den Wirkungen der Regel.
CooldownTimeCore.Define("Assist/RuleConfig", function(_, ns)

local Config = {}
ns.RuleConfig = Config

Config.COLORS = {
  gold = { 1, 0.85, 0.2 }, blue = { 0.3, 0.55, 1 }, green = { 0.3, 0.9, 0.4 },
  red = { 1, 0.3, 0.3 }, purple = { 0.7, 0.35, 1 }, white = { 1, 1, 1 },
}
Config.COLOR_ORDER = { "gold", "blue", "green", "red", "purple", "white" }
Config.GLOW_TYPES = { "pulse", "edge", "both", "none" }
Config.CONDITIONS = { "any", "combat", "nocombat", "target", "group" }
Config.TEXTS = { "none", "time", "stacks", "both" }
Config.STACKS_MIN, Config.STACKS_MAX = 1, 20
Config.REMAINING_MAX, Config.REMAINING_STEP = 120, 5
Config.COUNT_MAX = 10
-- Eigener Wert für "kein Leuchten": nil fiele auf den Standard der Regel zurück (z.B. Mahlstrom -> Blitzschlag)
Config.GLOW_SPELL_NONE = "none"

function Config.Default(rule, key)
  local defaults = rule.defaults
  if defaults and defaults[key] ~= nil then return defaults[key] end
  if key == "stacks" then return rule.stacks or Config.STACKS_MIN end
  if key == "remaining" then return 0 end
  if key == "count" then return rule.count or 0 end
  if key == "cond" then return "any" end
  if key == "glow" then
    local effects = rule.effects
    if effects.glow and effects.edge then return "both" end
    return (effects.glow and "pulse") or (effects.edge and "edge") or "none"
  end
  if key == "text" then return rule.condition == "stacks" and "stacks" or "none" end
  if key == "glowSpell" then return Config.GLOW_SPELL_NONE end
  return nil  -- color und sound: Standard der Regel bzw. globaler Ton
end

function Config.Get(rule, key)
  local cfg = ns.db and ns.db.ruleCfg[rule.id]
  if cfg and cfg[key] ~= nil then return cfg[key] end
  return Config.Default(rule, key)
end

-- Wert speichern (gleich dem Standard = Eintrag entfernen); true = geändert
local function store(rule, key, value)
  local all = ns.db.ruleCfg
  local cfg = all[rule.id] or {}
  if value == Config.Default(rule, key) then value = nil end
  if cfg[key] == value then return false end
  cfg[key] = value
  all[rule.id] = next(cfg) and cfg or nil
  return true
end

-- Wert setzen und anwenden; deferred: für Regler, der Apply läuft erst, wenn die Änderungen ruhen
function Config.Set(rule, key, value, deferred)
  if not store(rule, key, value) then return end
  if deferred then ns.SetDeferred("ruleCfg", ns.db.ruleCfg) else ns.ApplySettings() end
end

-- Farbe der Regel: gewählter Name oder die eigene Farbe der Regel
function Config.Color(rule)
  return Config.COLORS[Config.Get(rule, "color")] or rule.color
end

-- Ton der Regel: gewählte Datei oder der globale Alarmton (UI/AlertEffects.lua)
function Config.SoundFile(rule)
  return Config.Get(rule, "sound") or ns.AlertEffects.SoundFile()
end

function Config.PulseOn(rule)
  local glow = Config.Get(rule, "glow")
  return glow == "pulse" or glow == "both"
end

function Config.EdgeOn(rule)
  local glow = Config.Get(rule, "glow")
  return glow == "edge" or glow == "both"
end

-- Voreinstellung der Regel, die nicht im Standard der Datenbank steckt (Ton aus, Regel aus, nur im Kampf), einmal setzen
local function seed(rule)
  local db = ns.db
  if db.seeded[rule.id] or not (rule.soundOff or rule.startsOff or rule.combatOnly) then return end
  if rule.soundOff then db.noSound[rule.id] = true end
  if rule.startsOff then db.disabled[rule.id] = true end
  if rule.combatOnly then db.showWhen["alert:" .. rule.id] = { combat = true } end
  db.seeded[rule.id] = true
end

-- Altes "Leuchten aus" (db.noGlow) in die Leuchtart übernehmen: ohne Leuchten am Symbol bleibt nur der Rand
local GLOW_WITHOUT_PULSE = { both = "edge", pulse = "none" }
local function migrateNoGlow(rule)
  if not ns.db.noGlow[rule.id] then return end
  ns.db.noGlow[rule.id] = nil
  local glow = Config.Get(rule, "glow")
  store(rule, "glow", GLOW_WITHOUT_PULSE[glow] or glow)
end

function Config.Reset(rule)
  local db = ns.db
  db.ruleCfg[rule.id], db.disabled[rule.id], db.noSound[rule.id] = nil, nil, nil
  db.seeded[rule.id] = nil
  db.showWhen["alert:" .. rule.id] = nil
  seed(rule)
  ns.ApplySettings()
end

function Config.ResetAll()
  for _, rule in ipairs(ns.AuraRules.ForPlayer()) do Config.Reset(rule) end
end

ns.OnLogin(function()
  for _, rule in ipairs(ns.AuraRules.ForPlayer()) do
    seed(rule)
    migrateNoGlow(rule)
  end
end)
end)
