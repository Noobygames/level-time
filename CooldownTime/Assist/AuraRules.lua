-- Aura-Regeln: { id, nameKey, class, spellIDs, condition = "present" | "stacks" | "missing", stacks (bei "stacks"),
-- effects = { icon, glow, edge, sound }, color, imbue (Waffen-Verzauberung statt Buff), soundOff (Ton standardmäßig aus),
-- defaults = { Standard je Einstellung des Editors } }. Mitgelieferte Voreinstellungen; Schalter in db.disabled[id],
-- Abweichungen je Regel im Editor (Assist/RuleConfig.lua).
-- Rang-IDs: Eine Regel zählt über ihre Spell-IDs UND über den Namen (Client-Sprache) jeder dieser IDs. Wird ohne
-- Sperre ein Buff mit passendem Namen, aber fremder ID gesehen, merkt sich die Regel die ID (db.learned): der
-- Aura-Container filtert im Kampf nur nach IDs (AuraAlerts.lua). Darum zusätzlich: alle Ränge des Zauberbuchs mit
-- passendem Namen werden beim Login und bei SPELLS_CHANGED gelernt (Rules.LearnFromSpellBook), ohne dass die Aura je
-- gesehen wurde.
-- Lesen geht nur ohne Sperre (Forever/Retail verbergen Auren im Kampf); Scan() liefert dann nil.
local _, ns = ...
if ns.INERT then return end

local Rules = {}
ns.AuraRules = Rules

local MAX_AURAS = 40

-- requiresSpell: Regel nur, wenn der Spieler einen dieser Zauber kennt (Talente, Fraktionszauber, Erweiterung); sonst
-- gibt es sie weder im Editor noch als Alarm (Rules.Available)
-- ungeprüft (Spell-IDs): 408505 (Forever/Season of Discovery) und 53817 (Wrath) für Waffe des Mahlstroms, 16246/12536/
-- 16870 für Freizaubern (Schamane/Magier/Druide). Prüfung LT663.auras.alertSecrecy; gelernte Namen fangen Abweichungen auf.
local PRESETS = {
  -- Blitzschlag-/Wasserschild fehlt (IDs wie CollapsedBuffs.SHIELD_IDS ohne Erdschild)
  -- shortcut: Erdschild (974) fehlt in der Liste, sein Ende soll nicht piepen; ein Wechsel Blitzschlag- auf Wasserschild
  --   piept deshalb einmal, bis es einen Ton je Aura-Gruppe gibt
  { id = "shamanShield", nameKey = "CT_RULE_SHIELD", class = "SHAMAN", condition = "missing",
    -- Blitzschlagschild Rang 1-7 (Classic), Wasserschild (Forever); 24398/52127 kennt Forever nicht. Ohne Erdschild (974):
    -- wird von anderen gewirkt
    spellIDs = { 324, 325, 905, 945, 8134, 10431, 10432, 408510 },
    effects = { icon = true, edge = true, sound = true }, color = { 0.3, 0.55, 1 } },
  { id = "maelstrom", nameKey = "CT_RULE_MAELSTROM", class = "SHAMAN", condition = "stacks", stacks = 5,
    spellIDs = { 408505, 53817 },
    effects = { icon = true, glow = true, edge = true, sound = true }, color = { 1, 0.85, 0.2 } },
  { id = "clearcasting", nameKey = "CT_RULE_CLEARCASTING", condition = "present",
    spellIDs = { 16246, 12536, 16870 },
    effects = { icon = true, glow = true, edge = true, sound = true }, color = { 0.7, 0.35, 1 } },
  -- Waffen-Verzauberung der Haupthand fehlt (Felsbeißer, Windzorn, Flammenzunge, Frostbrand; Rang-IDs aus Classic Era,
  -- ungeprüft in Forever): kein Buff, gelesen über Assist/WeaponImbue.lua
  { id = "shamanImbue", nameKey = "CT_RULE_IMBUE", class = "SHAMAN", condition = "missing", imbue = true, requiresSpell = true,
    spellIDs = { 8017, 8018, 8019, 10399, 16314, 16315, 16316,  -- Felsbeißer
      8232, 8235, 10486, 16362,                                 -- Windzorn
      8024, 8027, 8030, 16339, 16341, 16342,                    -- Flammenzunge
      8033, 8038, 10456, 16355, 16356 },                        -- Frostbrand
    effects = { icon = true, sound = true }, color = { 1, 0.6, 0.2 } },
  -- Schamanen-Fähigkeiten mit Wirkdauer: Symbol mit Restzeit, Ton aus (ungeprüfte Spell-IDs aus Classic Era/TBC;
  -- Namen der IDs fangen Abweichungen in Forever auf)
  { id = "elementalMastery", nameKey = "CT_RULE_ELEMENTAL_MASTERY", class = "SHAMAN", condition = "present",
    spellIDs = { 16166 }, effects = { icon = true, glow = true, sound = true }, color = { 0.3, 0.55, 1 },
    soundOff = true, requiresSpell = true, defaults = { text = "time" } },
  { id = "naturesSwiftness", nameKey = "CT_RULE_NATURES_SWIFTNESS", class = "SHAMAN", condition = "present",
    spellIDs = { 16188 }, effects = { icon = true, glow = true, sound = true }, color = { 0.3, 0.9, 0.4 },
    soundOff = true, requiresSpell = true, defaults = { text = "time" } },
  { id = "shamanisticRage", nameKey = "CT_RULE_SHAMANISTIC_RAGE", class = "SHAMAN", condition = "present",
    -- 425336: Zorn des Scharfsehers (Forever-Rune, gleiche Wirkung)
    spellIDs = { 30823, 425336 }, effects = { icon = true, glow = true, sound = true }, color = { 1, 0.85, 0.2 },
    soundOff = true, requiresSpell = true, defaults = { text = "time" } },
  { id = "bloodlust", nameKey = "CT_RULE_BLOODLUST", class = "SHAMAN", condition = "present",
    spellIDs = { 2825, 32182 }, effects = { icon = true, glow = true, sound = true }, color = { 1, 0.3, 0.3 },
    soundOff = true, requiresSpell = true, defaults = { text = "time" } },
}

local playerRules
-- Regeln der Klasse des Spielers (erst nach dem Login; Klasse ändert sich nie)
function Rules.ForPlayer()
  if not playerRules then
    local class = select(2, UnitClass("player"))
    playerRules = {}
    for _, rule in ipairs(PRESETS) do
      if rule.class == nil or rule.class == class then playerRules[#playerRules + 1] = rule end
    end
  end
  return playerRules
end

function Rules.IsEnabled(rule)
  return not (ns.db and ns.db.disabled[rule.id])
end

-- Ton und Leuchten: die Regel bietet sie an (effects), der Spieler kann sie je Regel abschalten
function Rules.SoundOn(rule)
  return rule.effects.sound and not (ns.db and ns.db.noSound[rule.id]) and true or false
end

-- Leuchten am Symbol: Schalter der Seite Alarme UND Leuchtart des Editors (Assist/RuleConfig.lua)
function Rules.GlowOn(rule)
  return rule.effects.glow and not (ns.db and ns.db.noGlow[rule.id]) and ns.RuleConfig.PulseOn(rule) and true or false
end

-- Leuchtrand am Bildschirmrand: nur die Leuchtart des Editors
function Rules.EdgeOn(rule)
  return rule.effects.edge and ns.RuleConfig.EdgeOn(rule) and true or false
end

---------------------------------------------------------------------------
-- IDs und Namen einer Regel
---------------------------------------------------------------------------
local revision = 0  -- steigt, wenn eine ID dazukommt; der Container gleicht seinen Filter damit ab
function Rules.Revision() return revision end

local function spellName(spellId)
  if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(spellId) end
  return GetSpellInfo and (GetSpellInfo(spellId)) or nil
end

local resolved = {}  -- Regel -> { revision, ids, names, named }
local function resolve(rule)
  local cached = resolved[rule]
  -- shortcut: ohne Namen (Zauberdaten noch nicht geladen) bleibt die Regel bis zur nächsten ID-Änderung ohne Namen
  if cached and cached.revision == revision then return cached end
  cached = { revision = revision, ids = {}, names = {}, named = false }
  for _, spellId in ipairs(rule.spellIDs) do
    cached.ids[spellId] = true
    local name = spellName(spellId)
    if name and name ~= "" then
      cached.names[name:lower()] = true
      cached.named = true
    end
  end
  for spellId in pairs(ns.db and ns.db.learned[rule.id] or {}) do cached.ids[spellId] = true end
  resolved[rule] = cached
  return cached
end

-- Map Spell-ID -> true: eingebaute plus gelernte IDs (nicht verändern)
function Rules.Ids(rule)
  return resolve(rule).ids
end

local function learn(rule, spellId)
  if not ns.db or type(spellId) ~= "number" then return end
  ns.db.learned[rule.id] = ns.db.learned[rule.id] or {}
  if ns.db.learned[rule.id][spellId] then return end
  ns.db.learned[rule.id][spellId] = true
  revision = revision + 1
  ns.Debug("auraRules", "learned %s for %s", spellId, rule.id)
end

-- Alle Ränge des Zauberbuchs, deren Name zu einer Regel passt, als ID lernen (Rang nach dem Training, Login im Kampf)
function Rules.LearnFromSpellBook()
  if not ns.db then return end
  local rules = Rules.ForPlayer()
  ns.CooldownSpells.ForEachSpellBookSpell(function(spellId)
    local name = spellName(spellId)
    name = name and name ~= "" and name:lower()
    if not name then return end
    for _, rule in ipairs(rules) do
      local known = resolve(rule)
      if known.names[name] and not known.ids[spellId] then learn(rule, spellId) end
    end
  end)
end

-- lowerName (optional): bereits kleingeschriebener Name, damit ein Scan ihn nur einmal bildet
function Rules.Matches(rule, aura, lowerName)
  local known = resolve(rule)
  if known.ids[aura.spellId] then return true end
  local name = lowerName or (type(aura.name) == "string" and aura.name:lower())
  if name and known.names[name] then
    learn(rule, aura.spellId)
    return true
  end
  return false
end

---------------------------------------------------------------------------
-- Auswerten (nur ohne Sperre)
---------------------------------------------------------------------------
-- shortcut: eigene schlanke Kopie des Buff-Lesens aus Level Times Lib/Auras.lua (ohne Schnappschuss-Cache, Abfrage alle
-- 0,25 s); wenn mehr Module Auren lesen, Auras in LevelTimer_Core verschieben und beide Addons darauf umstellen
function Rules.Restricted()
  return C_Secrets ~= nil and C_Secrets.ShouldAurasBeSecret ~= nil and C_Secrets.ShouldAurasBeSecret()
end

-- visit(aura) für jeden Buff; true = gelesen, nil = gesperrt oder nicht lesbar
local function forEachBuff(visit)
  if Rules.Restricted() or not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return nil end
  for index = 1, MAX_AURAS do
    local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", index, "HELPFUL")
    if not ok then return nil end
    if not aura then return true end
    if ns.IsSecret(aura.name) or ns.IsSecret(aura.spellId) then return nil end
    visit(aura)
  end
  return true
end

local results = {}  -- Regel-Id -> { present, stacks, icon, timeLeft } (wiederverwendet)

-- Stand je Regel-Id oder nil, wenn der Client Auren verbirgt (nicht gleichbedeutend mit "fehlt")
function Rules.Scan()
  local rules = Rules.ForPlayer()
  for _, rule in ipairs(rules) do
    local result = results[rule.id] or {}
    result.present, result.stacks, result.icon, result.timeLeft = false, 0, nil, nil
    results[rule.id] = result
  end
  local readable = forEachBuff(function(aura)
    local lowerName = type(aura.name) == "string" and aura.name:lower()
    for _, rule in ipairs(rules) do
      if Rules.Matches(rule, aura, lowerName) then
        local result = results[rule.id]
        result.present, result.icon = true, aura.icon
        local count = aura.applications
        if type(count) == "number" and not ns.IsSecret(count) and count > result.stacks then result.stacks = count end
        local expires = aura.expirationTime
        if type(expires) == "number" and not ns.IsSecret(expires) and expires > 0 then
          local left = expires - GetTime()
          if not result.timeLeft or left > result.timeLeft then result.timeLeft = left end
        end
      end
    end
  end)
  if not readable then return nil end
  for _, rule in ipairs(rules) do
    if rule.imbue then results[rule.id] = Rules.ImbueResult(rule, results[rule.id]) end
  end
  return results
end

-- Stand der Waffen-Verzauberung (Regeln mit imbue); lesbar auch im Kampf, solange der Client sie nicht verbirgt.
-- Nicht lesbar zählt als "vorhanden" (keine Warnung auf Verdacht).
function Rules.ImbueResult(rule, result)
  result = result or results[rule.id] or {}
  result.present, result.stacks, result.icon, result.timeLeft = ns.WeaponImbue.MainHand() ~= false, 0, nil, nil
  results[rule.id] = result
  return result
end

local function knowsAnySpell(rule)
  if not IsPlayerSpell then return true end
  for spellId in pairs(Rules.Ids(rule)) do
    if IsPlayerSpell(spellId) == true then return true end
  end
  return false
end

-- Bekannter Zauber der Regel in Listen-Reihenfolge (nil ohne Zauberbuch-Treffer)
local function knownSpell(rule)
  if not IsPlayerSpell then return nil end
  for _, spellId in ipairs(rule.spellIDs) do
    if IsPlayerSpell(spellId) == true then return spellId end
  end
  return nil
end

-- Zauber für Symbol und Namen: der bekannte, sonst der erste, den der Client kennt (Forever ersetzt Classic-IDs,
-- z.B. Schamanistische Wut 30823 durch Zorn des Scharfsehers 425336; ohne das stünde ein Fragezeichen da)
function Rules.DisplaySpell(rule)
  local known = knownSpell(rule)
  if known then return known end
  for _, spellId in ipairs(rule.spellIDs) do
    if C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellId) then return spellId end
  end
  return rule.spellIDs[1]
end

-- Anzeigename: bei Fähigkeiten (requiresSpell) der Name des bekannten Zaubers aus dem Client, sonst der Regelname
function Rules.DisplayName(rule)
  local known = rule.requiresSpell and not rule.imbue and knownSpell(rule)
  local name = known and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(known)
  return name or ns.L[rule.nameKey]
end

-- Gibt es die Regel für diesen Spieler? (requiresSpell: nur mit bekanntem Zauber)
function Rules.Available(rule)
  return not rule.requiresSpell or knowsAnySpell(rule)
end

-- Kann "fehlt" warnen? Nur wenn der Spieler den Zauber kennt (z.B. Schamane unter Stufe 8 nicht) und lebt
function Rules.CanWarn(rule)
  if rule.condition ~= "missing" then return true end
  if rule.imbue and ns.WeaponImbue.MainHand() == nil then return false end  -- keine Waffe in der Haupthand
  return knowsAnySpell(rule) and not UnitIsDeadOrGhost("player")
end

-- Soll die Regel jetzt warnen? result = Eintrag aus Scan()
function Rules.IsActive(rule, result)
  if rule.condition == "missing" then return not result.present and Rules.CanWarn(rule) end
  local active = result.present and Rules.Available(rule)
  if rule.condition == "stacks" then active = active and result.stacks >= ns.RuleConfig.Get(rule, "stacks") end
  -- Restzeit unter N Sekunden (nur lesbar; ohne bekannte Restzeit kein Alarm)
  local remaining = ns.RuleConfig.Get(rule, "remaining")
  if active and remaining > 0 then active = result.timeLeft ~= nil and result.timeLeft <= remaining end
  return active
end

ns.OnLogin(Rules.LearnFromSpellBook)
ns.RegisterEvent("SPELLS_CHANGED", Rules.LearnFromSpellBook)
