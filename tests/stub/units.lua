-- Teil der nachgebauten WoW-API (tests/wow_stub.lua):
-- Einheiten: Stufe, Klasse, Kampf, Auren, Gruppe, Bedrohung, Profiler-Uhr, Fehler-Handler, gesendete Chat-Nachrichten.
-- Gemeinsame Helfer kommen über stub (Spielzustand, Frames).
local stub = ...
local state = stub.state

-- Andere Einheiten: units[unit].level, sonst die Stufe des Spielers
function UnitLevel(unit)
  local other = unit and unit ~= "player" and state.units[unit]
  if other and other.level then return other.level end
  return state.level
end
function UnitXP() return state.xp end
function UnitXPMax() return state.xpMax end
function GetMaxPlayerLevel() return state.maxLevel end
function GetXPExhaustion() return state.rested > 0 and state.rested or nil end
function GetMoney() return state.money end
function GetTime() return state.now end
-- Profiler-Uhr in Millisekunden: läuft mit GetTime; wow.profileMs schiebt sie zusätzlich vor (teurer Handler)
wow.profileMs = 0
function debugprofilestop() return state.now * 1000 + wow.profileMs end
-- Aufrufstapel wie im Client ("Datei.lua:Zeile: in function ...", ab dem Aufrufer), aus gopher-luas traceback
function debugstack()
  local trace = debug and debug.traceback and debug.traceback() or ""
  -- Zeilenweise mit find(..., true) statt gsub: läuft ~800-mal je Szenario, Muster kosteten hier über die Hälfte der Testzeit
  local kept, number, from = {}, 0, 1
  while from <= #trace do
    local stop = trace:find("\n", from, true) or #trace + 1
    local line = trace:sub(from, stop - 1)
    number = number + 1
    -- Kopfzeile und traceback selbst (1, 2) fallen weg, ebenso debugstack: steht im Client auch nicht darin
    if number > 2 and not line:find("stub/units.lua", 1, true) then kept[#kept + 1] = line end
    from = stop + 1
  end
  return table.concat(kept, "\n")
end
-- Geheime Werte (Retail/Forever): Tests setzen wow.SECRET als Rückgabe einer API
-- Wie im Client: Rechnen, Vergleichen, Verketten und Formatieren eines geheimen Werts wirft einen Fehler (nur ==
-- mit demselben Wert und issecretvalue gehen); so fallen unerlaubte Zugriffe der Addons im Test auf
local function secretError() error("attempt to use a secret value", 2) end
wow.SECRET = setmetatable({}, {
  __tostring = secretError, __concat = secretError, __lt = secretError, __le = secretError,
  __add = secretError, __sub = secretError, __mul = secretError, __div = secretError, __mod = secretError,
  __pow = secretError, __unm = secretError, __len = secretError,
})
function issecretvalue(value) return value == wow.SECRET end
-- xpcall wie im WoW-Client (reicht Argumente durch) für Szenarien native_xpcall_*; sonst Lua 5.1 wie gopher-lua
if (SCENARIO or ""):match("^native_xpcall") then
  local luaXpcall = xpcall
  function xpcall(fn, handler, ...)
    local count, args = select("#", ...), { ... }
    return luaXpcall(function() return fn(unpack(args, 1, count)) end, handler)
  end
end
-- Fehler-Handler des Clients: merkt sich Fehler, statt sie anzuzeigen
wow.errors = {}
local function defaultErrorHandler(message) table.insert(wow.errors, message) end
local errorHandler = defaultErrorHandler
function geterrorhandler() return errorHandler end
function seterrorhandler(handler) errorHandler = handler or defaultErrorHandler end
function GetCursorPosition() return state.cursorX, state.cursorY end
function UnitGUID(unit)
  if state.units[unit] and state.units[unit].guid then return state.units[unit].guid end
  return state.guid
end
function GetZoneText() return state.zone end
function GetSubZoneText() return state.subZone or "" end
-- Einheit zur GUID aus state.units (Ziel, Namensplaketten ...), sonst nil
function UnitTokenFromGUID(guid)
  for unit, info in pairs(state.units) do
    if info.guid == guid then return unit end
  end
end
-- Angriffstempo: state.attackSpeed = { Haupthand, Nebenhand }, state.rangedSpeed = Sekunden
function GetServerTime() return state.clock end
function UnitAttackSpeed() local speed = state.attackSpeed or { 2 } return speed[1], speed[2] end
function UnitRangedDamage() return state.rangedSpeed or 0, 0, 0, 0, 0, 100 end
-- Nur die C_CombatLog-Variante: das globale CombatLogGetCurrentEventInfo ist im Client ein
-- Kompatibilitäts-Alias, der ohne CVar loadDeprecationFallbacks fehlt. WoW Forever 1.60.1 hat kein
-- GetCurrentEventInfo (forever CombatLogDocumentation.lua), dafür C_SwingTimer mit dem Event PLAYER_SWING.
C_CombatLog = { IsCombatLogRestricted = function() return state.combatLogRestricted == true end }
if state.interface == 16001 then
  C_SwingTimer = {}
else
  C_CombatLog.GetCurrentEventInfo = function() return unpack(state.combatLog) end
end
function time(dateTable)
  if dateTable then return os.time(dateTable) end
  return state.clock
end
function UnitName(unit)
  -- surname: Nachname wie in WoW Forever (zweiter Rückgabewert)
  if unit == nil or unit == "player" then return state.name, state.surname end
  if not state.units[unit] then return nil end
  return state.units[unit].name, state.units[unit].surname
end
function UnitExists(unit) return unit == "player" or state.units[unit] ~= nil end
function UnitIsPlayer(unit) return unit == "player" or (state.units[unit] and state.units[unit].isPlayer) or false end
function UnitIsEnemy(_, unit) return state.units[unit] ~= nil and state.units[unit].isEnemy == true end
function UnitClassification(unit) return state.units[unit] and state.units[unit].classification or "normal" end
function GetRaidTargetIndex(unit) return state.units[unit] and state.units[unit].mark end
function GetRealmName() return state.realm end
-- Wie der Client: Realm ohne Leerzeichen und Bindestriche ("Azjol-Nerub" -> "AzjolNerub")
-- Ambiguate(name, "none"): Realm weg, wenn es der eigene ist, sonst bleibt "Name-Realm"
function Ambiguate(name)
  local short, realm = name:match("^([^-]+)-(.+)$")
  if short and realm == (state.realm and (state.realm:gsub("[%s%-]", ""))) then return short end
  return name
end
function GetNormalizedRealmName() return state.realm and (state.realm:gsub("[%s%-]", "")) end
-- classID (3. Rückgabe) wie im Client
CLASS_IDS = { WARRIOR = 1, PALADIN = 2, HUNTER = 3, ROGUE = 4, PRIEST = 5, DEATHKNIGHT = 6, SHAMAN = 7, MAGE = 8,
  WARLOCK = 9, MONK = 10, DRUID = 11 }
-- Andere Einheiten: units[unit].class, sonst die Klasse des Spielers
function UnitClass(unit)
  local other = unit and unit ~= "player" and state.units[unit]
  local class = other and other.class or state.class
  return class, class, CLASS_IDS[class]
end
function UnitIsUnit(a, b) return a == b or (state.units[a] ~= nil and state.units[a] == state.units[b]) end
-- Reaktionsfarbe (UnitSelectionColor): units[unit].selection oder gelb
function UnitSelectionColor(unit)
  local color = state.units[unit] and state.units[unit].selection or { 1, 1, 0 }
  return color[1], color[2], color[3]
end
RAID_CLASS_COLORS = { WARRIOR = { r = 0.78, g = 0.61, b = 0.43 }, MAGE = { r = 0.25, g = 0.78, b = 0.92 } }
function UnitRace() return state.race[1], state.race[2], state.race[3] end
-- Spieler: state.dead/health; andere Einheiten: units[unit].dead/health (sonst wie der Spieler)
local function otherUnit(unit)
  return unit and unit ~= "player" and state.units[unit] or nil
end
function UnitIsDeadOrGhost(unit)
  local other = otherUnit(unit)
  if other then return other.dead == true end
  return state.dead
end
function UnitHealth(unit)
  local other = otherUnit(unit)
  return other and other.health or state.health
end
-- Forever: Kurven (C_CurveUtil, Stufe = Wert des letzten Punkts <= x) und UnitHealthPercent(unit, predicted, curve);
-- im Client ist das Ergebnis geheim, der Stub rechnet es aus, damit Tests die gesetzte Alpha prüfen können
if state.interface == 16001 then
  Enum = Enum or {}
  Enum.LuaCurveType = { Linear = 0, Step = 1, Cosine = 2, Cubic = 3 }
  C_CurveUtil = {
    CreateCurve = function()
      local curve = { points = {} }
      function curve:SetType(curveType) self.curveType = curveType end
      function curve:AddPoint(x, y) self.points[#self.points + 1] = { x, y } end
      function curve:Evaluate(x)
        local value = self.points[1] and self.points[1][2]
        for _, point in ipairs(self.points) do
          if point[1] <= x then value = point[2] end
        end
        return value
      end
      return curve
    end,
  }
  function UnitHealthPercent(unit, _, curve)
    local fraction = UnitHealth(unit) / UnitHealthMax(unit)
    return curve and curve:Evaluate(fraction) or fraction
  end
end
-- Reichweite / Interaktionsdistanz (1 = ~28 yd / Untersuchen, 2 = ~11 yd / Handeln, 3 = ~10 yd / Duell, 4 = Folgen)
function CheckInteractDistance(unit, distIndex)
  if unit and unit ~= "player" and not UnitExists(unit) then return false end
  if state.targetInteractDistance == wow.SECRET then return wow.SECRET end
  if type(state.targetInteractDistance) == "table" then
    return state.targetInteractDistance[distIndex]
  end
  if state.interactDistance == wow.SECRET then return wow.SECRET end
  if type(state.interactDistance) == "table" then
    return state.interactDistance[distIndex]
  end
  if type(state.targetInteractDistance) == "number" then
    return distIndex <= state.targetInteractDistance
  end
  return false
end
function IsInGuild() return state.inGuild end
function GetBuildInfo() return "12.1.5", "1", "2026-01-01", state.interface end
-- Spieler: state.inCombat; andere Einheiten: state.units[unit].combat
function UnitAffectingCombat(unit)
  if unit == nil or unit == "player" then return state.inCombat end
  return state.units[unit] ~= nil and state.units[unit].combat == true
end
function UnitIsGhost() return state.ghost == true end
function UnitOnTaxi() return state.onTaxi end
-- Kampfsperre für geschützte Frames (InCombatLockdown); unabhängig von inCombat, damit ältere Szenarien gleich bleiben
function InCombatLockdown() return state.combatLockdown == true end
-- Bewegung: state.moving; Tasten für Springen und Sitzen/Aufstehen (Bindings) tun nichts
function IsPlayerMoving() return state.moving == true end
function JumpOrAscendStart() end
function SitStandOrDescendStart() end
-- Bekannte Zauber (IsPlayerSpell): state.knownSpells[spellId] = true
function IsPlayerSpell(spellId) return (state.knownSpells or {})[spellId] == true end
function UnitIsDead(unit) return state.units[unit] ~= nil and state.units[unit].dead == true end
-- Temporäre Waffen-Verzauberung der Haupthand: state.mainHandEnchant = true, Restzeit state.mainHandMs (ms)
function GetWeaponEnchantInfo() return state.mainHandEnchant == true, state.mainHandMs end
-- Forever: das globale liegt in Blizzard_Deprecated (Ersatz C_Item.GetWeaponEnchantInfo in social.lua)
if state.interface == 16001 then
  GetWeaponEnchantInfo = nil
end
-- Ausrüstung je Platz: state.equippedIds[slot] = itemID; ohne die Tabelle trägt die Haupthand (16) eine Waffe
function GetInventoryItemID(_, slot)
  if state.equippedIds then return state.equippedIds[slot] end
  return slot == 16 and 25 or nil
end
-- Abklingzeit eines Ausrüstungsplatzes: state.slotCooldowns[slot] = { start, duration } (fehlt = frei)
function GetInventoryItemCooldown(_, slot)
  local cd = (state.slotCooldowns or {})[slot] or { 0, 0 }
  return cd[1], cd[2], 1
end
function GetInventoryItemCount(_, slot) return state.inventoryCounts[slot] or 0 end
function GetInventoryItemTexture(_, slot) return (state.inventoryCounts[slot] or 0) > 0 and "tex" or nil end
function GetInventoryItemDurability(slot)
  local entry = state.durability[slot]
  if not entry then return nil end
  return entry[1], entry[2]
end
function UnitIsAFK() return state.afk end
function IsResting() return state.resting end
function GetBindLocation() return state.bindLocation or "Orgrimmar" end
C_Spell = {
  GetSpellName = function(spellID) return state.spellNames[spellID] end,
  -- Nur Zauber mit Reichweite (per ID): state.spellRanges[spellID] = maxRange, state.spellMinRanges[spellID] = minRange (0)
  GetSpellInfo = function(spell)
    -- Name -> ID: state.spellByName[name] = spellID
    local byName = (state.spellByName or {})[spell]
    if byName then return { spellID = byName, name = spell } end
    local range = (state.spellRanges or {})[spell]
    if range then
      return { spellID = spell, name = state.spellNames[spell], minRange = (state.spellMinRanges or {})[spell] or 0,
        maxRange = range }
    end
  end,
  GetSpellTexture = function(spellID) return "Interface\\Icons\\Spell_" .. spellID end,
  -- Hilfreiche Zauber: state.helpfulSpells[spellID] = true
  IsSpellHelpful = function(spellID) return (state.helpfulSpells or {})[spellID] == true end,
}
-- Beschränkte Auren (Retail/Forever, z.B. Bosskampf): wie im Client bricht die Abfrage mit Fehler ab
-- Einzelne Auren per Spell-ID: state.secretSpellAuras[id] = true sperrt sie; aktiv ist eine Spell-ID, wenn ein Buff
-- in state.buffs sie trägt
-- Reichweite je Aktionsplatz: state.actionInRange[slot] (true/false/nil); eingeschaltete Prüfungen in state.rangeChecks
C_ActionBar = C_ActionBar or {}
C_ActionBar.EnableActionRangeCheck = function(slot, enable)
  state.rangeChecks = state.rangeChecks or {}
  state.rangeChecks[slot] = enable
end
C_ActionBar.IsActionInRange = function(slot) return (state.actionInRange or {})[slot] end
Enum = Enum or {}
Enum.AddOnRestrictionState = { Inactive = 0, Activating = 1, Active = 2 }
C_Secrets = {
  ShouldAurasBeSecret = function() return state.aurasSecret == true end,
  ShouldSpellAuraBeSecret = function(spellId) return (state.secretSpellAuras or {})[spellId] == true end,
}
C_UnitAuras = {
  GetPlayerAuraBySpellID = function(spellId)
    for _, buff in ipairs(state.buffs) do
      if type(buff) == "table" and buff.spellId == spellId then return buff end
    end
    return nil
  end,
  GetAuraDataByIndex = function(_, index)
    if state.aurasSecret then
      error("GetAuraDataByIndex(): Auras cannot be accessed when secret while tainted by 'LevelTimer'")
    end
    local buff = state.buffs[index]
    if type(buff) == "string" then return { name = buff } end
    return buff
  end,
}
-- Debuffs des Ziels (Aura-Leiste): state.targetDebuffs = { { spellId, duration, expirationTime, applications, icon }, ... };
-- GetAuraDataByIndex("target", i, filter) liefert sie, alle anderen Einheiten gehen an die vorige Fassung
local playerAuraByIndex = C_UnitAuras.GetAuraDataByIndex
C_UnitAuras.GetAuraDataByIndex = function(unit, index, filter)
  if unit ~= "target" then return playerAuraByIndex(unit, index, filter) end
  if state.aurasSecret then error("GetAuraDataByIndex(): Auras cannot be accessed when secret while tainted by 'LevelTimer'") end
  return (state.targetDebuffs or {})[index]
end
-- Aura-Töne im Kampf (Cooldown Time): state.auraSounds[id] = { trigger, info }
Enum.UnitAuraSoundTrigger = { Added = 0, ApplicationsIncreased = 1, Removed = 2 }
state.auraSounds, state.nextAuraSoundId = {}, 1
C_UnitAuras.AddAuraSound = function(trigger, info)
  local id = state.nextAuraSoundId
  state.nextAuraSoundId = id + 1
  state.auraSounds[id] = { trigger = trigger, info = info }
  return id
end
C_UnitAuras.RemoveAuraSound = function(id) state.auraSounds[id] = nil end
-- abgespielte Dateien (PlaySoundFile) in state.soundFiles
state.soundFiles = {}
function PlaySoundFile(file) table.insert(state.soundFiles, file) end
function IsInGroup() return state.inGroup end
-- Gruppengröße samt Spieler (state.groupSize), Schlachtzug (state.inRaid)
function GetNumGroupMembers() return state.groupSize or (state.inGroup and 2 or 0) end
function IsInRaid() return state.inRaid == true end
-- Bedrohung des Spielers (UnitThreatSituation): state.threat = 0..3 oder nil (oder units[otherUnit].threatStatus); Rolle: state.role
function UnitThreatSituation(unit, mobUnit)
  if unit == "player" then
    if mobUnit and state.units[mobUnit] and state.units[mobUnit].threatStatus ~= nil then
      return state.units[mobUnit].threatStatus
    end
    return state.threat
  end
end
-- Andere Einheiten: units[unit].role, sonst die Rolle des Spielers
function UnitGroupRolesAssigned(unit)
  local other = unit and unit ~= "player" and state.units[unit]
  return other and other.role or state.role or "NONE"
end
-- Gegner: units[unit].hostile (UnitCanAttack), units[unit].tanking (1. Wert von UnitDetailedThreatSituation),
-- Ziel des Gegners als units[unit .. "target"]
function UnitCanAttack(_, unit) return state.units[unit] ~= nil and state.units[unit].hostile == true end
-- Von Spielern gesteuert (Begleiter): units[unit].playerControlled, Spieler selbst immer
function UnitPlayerControlled(unit)
  if unit == "player" then return true end
  local other = state.units[unit]
  return other ~= nil and (other.playerControlled == true or other.isPlayer == true)
end
-- Unterstützbar (befreundet): units[unit].friendly
function UnitCanAssist(_, unit) return unit == "player" or (state.units[unit] ~= nil and state.units[unit].friendly == true) end
function UnitDetailedThreatSituation(_, unit)
  local enemy = state.units[unit]
  if enemy == nil then return nil end
  return enemy.tanking, enemy.threatStatus, enemy.threatPercent, enemy.threatRawPercent, enemy.threatValue
end
-- Gesendete Chat-Nachrichten landen in wow.sentChat als { message, chatType }
wow.sentChat = {}
-- Cooldowns: state.spellCooldowns[spellID] / state.itemCooldowns[itemID] = { start, duration } (fehlt = frei);
-- C_SpellBook.IsSpellKnown wie IsPlayerSpell (state.knownSpells)
C_Spell.GetSpellCooldown = function(spellID)
  local cd = (state.spellCooldowns or {})[spellID] or { 0, 0 }
  return { startTime = cd[1], duration = cd[2], isEnabled = true, modRate = 1 }
end
C_SpellBook = C_SpellBook or {}
C_SpellBook.IsSpellKnown = function(spellID) return (state.knownSpells or {})[spellID] == true end
-- Abstand in Yards: units[unit].distance (Zahl, wow.SECRET oder nil = nicht prüfbar); Rückgabe ist das Quadrat
function UnitDistanceSquared(unit)
  local distance = state.units[unit] and state.units[unit].distance
  if distance == wow.SECRET then return wow.SECRET, wow.SECRET end
  if type(distance) ~= "number" then return 0, false end
  return distance * distance, true
end
