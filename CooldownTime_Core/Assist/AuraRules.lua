-- Aura-Regeln: { id, nameKey, class, spellIDs, condition = "present" | "stacks" | "missing" | "item", stacks (bei "stacks"),
-- itemID, count (bei "item": Warnung bei höchstens count Stück in den Taschen; spellIDs = Zauber, der den Gegenstand
-- braucht), tipKey (Tooltip-Zeile des Symbols mit %d = Anzahl),
-- effects = { icon, glow, edge, sound }, color, imbue (Waffen-Verzauberung statt Buff), soundOff (Ton standardmäßig aus),
-- startsOff (Regel standardmäßig aus), combatOnly (standardmäßig nur im Kampf),
-- defaults = { Standard je Einstellung des Editors }, icon (Symbol-Datei, falls der Client keinen der Zauber kennt)
-- }. Mitgelieferte Voreinstellungen; Schalter in db.disabled[id],
-- Abweichungen je Regel im Editor (Assist/RuleConfig.lua).
-- Rang-IDs: Eine Regel zählt über ihre Spell-IDs UND über den Namen (Client-Sprache) jeder dieser IDs. Wird ohne
-- Sperre ein Buff mit passendem Namen, aber fremder ID gesehen, merkt sich die Regel die ID (db.learned): der
-- Aura-Container filtert im Kampf nur nach IDs (AuraAlerts.lua). Darum zusätzlich: alle Ränge des Zauberbuchs mit
-- passendem Namen werden beim Login und bei SPELLS_CHANGED gelernt (Rules.LearnFromSpellBook), ohne dass die Aura je
-- gesehen wurde.
-- Lesen geht nur ohne Sperre (Forever/Retail verbergen Auren im Kampf); Scan() liefert dann nil.
CooldownTimeCore.Define("Assist/AuraRules", function(_, ns)

local Rules = {}
ns.AuraRules = Rules

local MAX_AURAS = 40

-- Regel mit dieser id, wenn sie zur Klasse des Spielers gehört; geht schon beim Laden (Sets: Core/ClassSets.lua)
function Rules.FindForPlayer(id)
  for _, rule in ipairs(ns.ClassSets.ForPlayer("rules")) do
    if rule.id == id then return rule end
  end
end

-- Regeln der Klasse des Spielers (Zwischenspeicher der Sets, nicht ändern)
function Rules.ForPlayer()
  return ns.ClassSets.ForPlayer("rules")
end

function Rules.IsEnabled(rule)
  return not (ns.db and ns.db.disabled[rule.id])
end

-- Soll der Alarm gezeigt werden: an und Anzeigebedingung (Core/Conditions.lua) erfüllt
function Rules.Shown(rule)
  return Rules.IsEnabled(rule) and ns.Conditions.Met("alert:" .. rule.id)
end

-- Ton und Leuchten: die Regel bietet sie an (effects), der Spieler wählt sie je Regel im Alarm-Editor
function Rules.SoundOn(rule)
  return rule.effects.sound and not (ns.db and ns.db.noSound[rule.id]) and true or false
end

-- Leuchten am Symbol: Leuchtart des Editors (Assist/RuleConfig.lua)
function Rules.GlowOn(rule)
  return rule.effects.glow and ns.RuleConfig.PulseOn(rule) and true or false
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
function Rules.ForEachBuff(visit)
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

-- Alarme, Aktionsleisten-Leuchten und Stapel-Aura fragen im selben Takt: die Buffs nur einmal je Frame lesen
local scannedAt, scannedRevision
ns.RegisterUnitEvent("UNIT_AURA", "player", function() scannedAt = nil end)

local function scanBuffs(rules)
  if scannedAt == GetTime() and scannedRevision == revision then return true end
  scannedAt = nil
  for _, rule in ipairs(rules) do
    local result = results[rule.id] or {}
    result.present, result.stacks, result.icon, result.timeLeft = false, 0, nil, nil
    results[rule.id] = result
  end
  local readable = Rules.ForEachBuff(function(aura)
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
  if not readable then return false end
  scannedAt, scannedRevision = GetTime(), revision
  return true
end

-- Stand je Regel-Id oder nil, wenn der Client Auren verbirgt (nicht gleichbedeutend mit "fehlt")
function Rules.Scan()
  local rules = Rules.ForPlayer()
  if Rules.Restricted() or not scanBuffs(rules) then return nil end
  for _, rule in ipairs(rules) do
    results[rule.id] = Rules.OwnResult(rule) or results[rule.id]
  end
  return results
end

-- Taschenbestand je Gegenstands-ID (Regeln mit itemID); neu bei BAG_UPDATE_DELAYED und Login.
-- Forever: C_Item.GetItemCount; Era ohne C_Item: das globale GetItemCount. Bestand ist nicht geheim, trotzdem geprüft.
local itemCounts = {}
local function refreshItemCounts()
  local getCount = (C_Item and C_Item.GetItemCount) or GetItemCount
  for _, rule in ipairs(Rules.ForPlayer()) do
    if rule.itemID and getCount then
      local count = getCount(rule.itemID)
      itemCounts[rule.itemID] = type(count) == "number" and not ns.IsSecret(count) and count or nil
    end
  end
end

-- Stand einer Gegenstands-Regel: stacks = Anzahl in den Taschen (unlesbar = kein Alarm)
function Rules.ItemResult(rule)
  local result = results[rule.id] or {}
  local count = itemCounts[rule.itemID]
  result.present, result.stacks, result.icon, result.timeLeft = count ~= nil, count or 0, nil, nil
  results[rule.id] = result
  return result
end

-- Stand der Regeln, die keinen Buff lesen (Waffen-Verzauberung, Gegenstand); auch im Kampf lesbar. nil = Buff-Regel
function Rules.OwnResult(rule)
  if rule.imbue then return Rules.ImbueResult(rule) end
  if rule.itemID then return Rules.ItemResult(rule) end
  return nil
end

-- Warn-Aussehen (rötliches Symbol): "fehlt" und Gegenstand knapp
function Rules.Warns(rule)
  return rule.condition == "missing" or rule.condition == "item"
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
  for spellId in pairs(Rules.Ids(rule)) do
    if ns.Client.KnowsSpell(spellId) then return true end
  end
  return false
end

-- Bekannter Zauber der Regel in Listen-Reihenfolge (nil ohne Zauberbuch-Treffer)
local function knownSpell(rule)
  for _, spellId in ipairs(rule.spellIDs) do
    if ns.Client.KnowsSpell(spellId) then return spellId end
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

-- Symbol der Regel: das des Anzeige-Zaubers, sonst das erste Symbol eines ihrer Zauber, sonst rule.icon (feste Datei
-- für Regeln, deren IDs der Client womöglich gar nicht kennt); nil = kein Symbol (Aufrufer zeigt das Fragezeichen)
function Rules.Icon(rule)
  if rule.itemID then return rule.icon end  -- Gegenstand, nicht der Zauber, der ihn braucht
  local getTexture = C_Spell and C_Spell.GetSpellTexture or GetSpellTexture
  local texture = getTexture and getTexture(Rules.DisplaySpell(rule))
  for _, spellId in ipairs(rule.spellIDs) do
    if texture or not getTexture then break end
    texture = getTexture(spellId)
  end
  return texture or rule.icon
end

-- Anzeigename: bei Fähigkeiten (requiresSpell) der Name des bekannten Zaubers aus dem Client, sonst der Regelname
function Rules.DisplayName(rule)
  local known = rule.requiresSpell and not rule.imbue and not rule.itemID and knownSpell(rule)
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
  if rule.condition == "item" then
    return result.present and Rules.Available(rule) and result.stacks <= ns.RuleConfig.Get(rule, "count")
  end
  local active = result.present and Rules.Available(rule)
  if rule.condition == "stacks" then active = active and result.stacks >= ns.RuleConfig.Get(rule, "stacks") end
  -- Restzeit unter N Sekunden (nur lesbar; ohne bekannte Restzeit kein Alarm)
  local remaining = ns.RuleConfig.Get(rule, "remaining")
  if active and remaining > 0 then active = result.timeLeft ~= nil and result.timeLeft <= remaining end
  return active
end

ns.OnLogin(Rules.LearnFromSpellBook)
ns.OnLogin(refreshItemCounts)
ns.RegisterEvent("BAG_UPDATE_DELAYED", refreshItemCounts)
ns.RegisterEvent("SPELLS_CHANGED", Rules.LearnFromSpellBook)
end)
