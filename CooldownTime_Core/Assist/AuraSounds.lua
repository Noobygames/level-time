-- Aura-Töne: je Aura der Aura-Leiste (Voreinstellung der Klasse) und je eigener Aura ein Ton bei "bekommen", "verloren"
-- und ab N Stapeln (Einstellungen asSounds/asCustom/asMute/asChannel, Seite "Töne").
-- Wege (nur Ton, nie Anzeige):
--   gained/faded  C_UnitAuras.AddAuraSound (Trigger Added/Removed): der Client spielt den Ton selbst, auch im Kampf, wenn
--                 Auren geheim sind. Angelegt wird nur ohne Kampf/Sperre und nur bei geänderten Werten (Signatur); im
--                 Kampf bleibt der letzte Stand. Ohne AddAuraSound (Classic Era) oder bei abgelehnter Registrierung spielt
--                 Lua den Ton beim Wechsel (UNIT_AURA, nur lesbarer Pfad).
--   stacks        nur Lua, nur ohne Sperre, exakt beim Erreichen von N. AddAuraSound kennt nur ApplicationsIncreased
--                 (jede Erhöhung, keine Schwelle) und würde auch ohne Kampf doppelt spielen: im Kampf kein Stapelton.
--   faded im Kampf: Removed ist dokumentiert; ob der Client ihn für eigene Buffs im Kampf wirklich spielt, klärt LT668.sounds.*
-- Beim Zielwechsel und nach jeder Sperre wird der Stand neu aufgenommen (kein Ton für den ersten Stand).
-- shortcut: Debuff-Töne gelten für das aktuelle Ziel (eigene Debuffs "HARMFUL|PLAYER"), eigene Auren nur als Buff auf
--   dem Spieler; Aufwertung, wenn Debuffs auf anderen Einheiten gebraucht werden.
CooldownTimeCore.Define("Assist/AuraSounds", function(_, ns)

local Rules, Effects = ns.AuraRules, ns.AlertEffects

local AuraSounds = {}
ns.AuraSounds = AuraSounds

local THROTTLE_SECONDS = 1
local MAX_SCAN = 40
AuraSounds.OFF = 0
AuraSounds.CHANNELS = { "Master", "SFX" }
AuraSounds.STACKS_MIN, AuraSounds.STACKS_MAX, AuraSounds.STACKS_DEFAULT = 2, 20, 2

local last = {}  -- [Schlüssel] = { present, count }; fehlt = noch kein Stand (kein Ton)
local registered = {}  -- Ton-IDs von AddAuraSound
local covered = {}  -- ["<Schlüssel>|added"/"removed"] = true: der Client spielt den Ton
local signature

-- Alle Auren mit Tönen: Voreinstellungen der Leiste und eigene
function AuraSounds.Targets()
  local list = {}
  for _, target in ipairs(ns.AuraBar.SoundTargets()) do list[#list + 1] = target end
  for _, id in ipairs(ns.db.asCustom) do
    list[#list + 1] = { key = "c" .. id, ids = { id }, unit = "player", icon = id, custom = true }
  end
  return list
end

function AuraSounds.Config(key)
  return ns.db.asSounds[key] or {}
end

-- field: gained, faded, stack, stacks; value nil/OFF = aus. Leere Einträge verschwinden.
function AuraSounds.Set(key, field, value)
  local config = ns.db.asSounds[key] or {}
  if value == AuraSounds.OFF then value = nil end
  config[field] = value
  ns.db.asSounds[key] = (config.gained or config.faded or config.stack or config.stacks) and config or nil
  ns.ApplySettings()
end

function AuraSounds.AddCustom(text)
  text = tostring(text):match("^%s*(.-)%s*$")
  local id = tonumber(text)
  if not id and C_Spell.GetSpellInfo then
    local info = C_Spell.GetSpellInfo(text)
    id = info and info.spellID
  end
  if not id or id <= 0 or id % 1 ~= 0 or not C_Spell.GetSpellName(id) then return false end
  for _, existing in ipairs(ns.db.asCustom) do
    if existing == id then return true end
  end
  ns.db.asCustom[#ns.db.asCustom + 1] = id
  ns.ApplySettings()
  return true
end

function AuraSounds.RemoveCustom(id)
  for index, existing in ipairs(ns.db.asCustom) do
    if existing == id then
      table.remove(ns.db.asCustom, index)
      ns.db.asSounds["c" .. id] = nil
      ns.ApplySettings()
      return
    end
  end
end

local function play(file)
  if not ns.db.asMute then Effects.PlayFile(file, ns.db.asChannel) end
end

---------------------------------------------------------------------------
-- AddAuraSound (läuft im Kampf weiter)
---------------------------------------------------------------------------
local function apiAvailable()
  return Enum and Enum.UnitAuraSoundTrigger and C_UnitAuras and C_UnitAuras.AddAuraSound
end

-- Gewünschte Registrierungen: { trigger, unit, spellId, file, tag }
local function wanted()
  local list = {}
  if ns.db.asMute or not apiAvailable() then return list end
  local triggers = Enum.UnitAuraSoundTrigger
  for _, target in ipairs(AuraSounds.Targets()) do
    local config = AuraSounds.Config(target.key)
    for _, entry in ipairs({ { "gained", triggers.Added, "added" }, { "faded", triggers.Removed, "removed" } }) do
      if config[entry[1]] then
        for _, spellId in ipairs(target.ids) do
          list[#list + 1] = { trigger = entry[2], unit = target.unit, spellId = spellId, file = config[entry[1]],
            tag = target.key .. "|" .. entry[3] }
        end
      end
    end
  end
  return list
end

-- Nur ohne Kampf und Sperre: alte Töne entfernen, neue anlegen (nur bei geänderter Signatur)
function AuraSounds.Sync()
  if not ns.db or InCombatLockdown() or Rules.Restricted() then return end
  local list = wanted()
  local parts = { ns.db.asChannel }
  for _, item in ipairs(list) do parts[#parts + 1] = item.tag .. item.spellId .. ":" .. item.file end
  local current = table.concat(parts, ",")
  if current == signature then return end
  signature = current
  if C_UnitAuras and C_UnitAuras.RemoveAuraSound then
    for _, soundId in ipairs(registered) do pcall(C_UnitAuras.RemoveAuraSound, soundId) end
  end
  registered, covered = {}, {}
  for _, item in ipairs(list) do
    local ok, soundId = pcall(C_UnitAuras.AddAuraSound, item.trigger, Effects.AuraSoundInfo({ unitToken = item.unit,
      spellID = item.spellId, outputChannel = ns.db.asChannel, throttleSeconds = THROTTLE_SECONDS }, item.file))
    if ok and soundId then
      registered[#registered + 1] = soundId
      covered[item.tag] = true
    else
      ns.Debug("auraSounds", "aura sound for %s failed: %s", item.spellId, soundId)
    end
  end
end

---------------------------------------------------------------------------
-- Lesbarer Pfad
---------------------------------------------------------------------------
-- Aura des Spielers zu den Rang-IDs; nil, false = nicht lesbar
local function readPlayer(ids)
  for _, id in ipairs(ids) do
    local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, id)
    if not ok or (aura and ns.IsSecret(aura.spellId)) then return nil, false end
    if aura then return aura, true end
  end
  return nil, true
end

-- Eigene Debuffs des Ziels als { [Spell-ID] = Aura } oder nil, wenn nicht lesbar
local function scanTarget()
  local found = {}
  if not UnitExists("target") then return found end
  for index = 1, MAX_SCAN do
    local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "target", index, "HARMFUL|PLAYER")
    if not ok or (aura and ns.IsSecret(aura.spellId)) then return nil end
    if not aura then break end
    found[aura.spellId] = found[aura.spellId] or aura
  end
  return found
end

local function stackCount(aura)
  local count = aura and aura.applications
  if not count or ns.IsSecret(count) then return 0 end
  return count
end

local function fire(target, config, previous, present, count)
  if previous.present ~= present then
    local field, tag = present and "gained" or "faded", target.key .. (present and "|added" or "|removed")
    if config[field] and not covered[tag] then play(config[field]) end
  end
  local threshold = config.stacks or AuraSounds.STACKS_DEFAULT
  if config.stack and present and previous.count < threshold and count >= threshold then play(config.stack) end
end

-- Auren lesen und bei Wechsel den Ton spielen; mit Sperre: Stand verwerfen (danach kein Ton für den ersten Stand)
function AuraSounds.Scan()
  if not ns.db then return end
  if InCombatLockdown() or Rules.Restricted() then
    last = {}
    return
  end
  local targetAuras, targetRead
  for _, target in ipairs(AuraSounds.Targets()) do
    local config = AuraSounds.Config(target.key)
    if config.gained or config.faded or config.stack then
      local aura, readable
      if target.unit == "target" then
        if not targetRead then targetAuras, targetRead = scanTarget(), true end
        readable = targetAuras ~= nil
        for _, id in ipairs(target.ids) do
          aura = aura or (targetAuras and targetAuras[id])
        end
      else
        aura, readable = readPlayer(target.ids)
      end
      if readable then
        local present, count = aura ~= nil, stackCount(aura)
        local previous = last[target.key]
        if previous then fire(target, config, previous, present, count) end
        last[target.key] = { present = present, count = count }
      end
    else
      last[target.key] = nil
    end
  end
end

-- Zielwechsel: Debuff-Stand neu aufnehmen, ohne Ton
local function onTargetChanged()
  for _, target in ipairs(AuraSounds.Targets()) do
    if target.unit == "target" then last[target.key] = nil end
  end
  AuraSounds.Scan()
end

-- Zustand für Tests und Prüfungen
function AuraSounds.State()
  return { registered = #registered, covered = covered, last = last, signature = signature }
end

local function refresh()
  AuraSounds.Sync()
  AuraSounds.Scan()
end

ns.OnLogin(refresh)
ns.RegisterApply(refresh)
ns.RegisterEvent("SPELLS_CHANGED", refresh)
ns.RegisterEvent("PLAYER_REGEN_ENABLED", refresh)
ns.RegisterEvent("PLAYER_REGEN_DISABLED", AuraSounds.Scan)
ns.RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED", refresh)
ns.RegisterEvent("PLAYER_TARGET_CHANGED", onTargetChanged)
ns.RegisterUnitEvent("UNIT_AURA", { "player", "target" }, AuraSounds.Scan)
end)
