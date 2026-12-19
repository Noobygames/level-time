-- Teil der nachgebauten WoW-API (tests/wow_stub.lua):
-- Spieler: Klassenlehrer, Mana, Spiegel-Leisten, Kontrollverlust, Werte, Aktionsplätze, CVars.
-- Gemeinsame Helfer kommen über stub (Spielzustand, Frames).
local stub = ...
local state = stub.state

-- Klassenlehrer: state.trainer.services = { { name, serviceType, texture, reqLevel, subText } }
-- Forever liefert name, serviceType, texture, reqLevel, subText; Era/TBC name, subText, serviceType und Level/Symbol einzeln
function GetNumTrainerServices() return #state.trainer.services end
function GetTrainerServiceInfo(index)
  local service = state.trainer.services[index]
  if state.interface == 16001 then
    return service.name, service.serviceType, service.texture, service.reqLevel, service.subText
  end
  return service.name, service.subText, service.serviceType, false
end
function GetTrainerServiceLevelReq(index) return state.trainer.services[index].reqLevel end
function GetTrainerServiceIcon(index) return state.trainer.services[index].texture end
function IsTradeskillTrainer() return state.trainer.tradeskill or false end
-- Art des Lehrers (Forever: state.trainer.type) und Tierfähigkeit je Zeile (Era: service.petSpell)
Enum = Enum or {}
Enum.TrainerType = { General = 0, TalentsObsolete = 1, Tradeskills = 2, Pet = 3 }
C_Trainer = { GetTrainerType = function() return state.trainer.type or Enum.TrainerType.General end }
function IsTrainerServiceLearnSpell(index) return true, state.trainer.services[index].petSpell == true end
-- Kosten je Zeile (service.cost); gekaufte Zeilen in wow.trained (Nummer)
wow.trained = {}
function GetTrainerServiceCost(index) return state.trainer.services[index].cost or 0 end
function BuyTrainerService(index) table.insert(wow.trained, index) end
-- Andere Einheiten: units[unit].healthMax (sonst wie der Spieler)
function UnitHealthMax(unit)
  local other = unit and unit ~= "player" and state.units[unit]
  return other and other.healthMax or state.healthMax
end
-- Fallen und Schwimmen: state.falling, state.swimming (IsFalling, IsSwimming)
function IsFalling() return state.falling == true end
function IsSwimming() return state.swimming == true end
ResetInstances = function() stub.state.instancesResetCount = (stub.state.instancesResetCount or 0) + 1 end
function UnitIsFeignDeath() return state.feignDeath == true end
function UnitPowerMax() return state.powerMax end
-- Mana: state.power (aktuell), state.powerMax
function UnitPower() return state.power or 0 end
-- Spiegel-Leisten (Atem, Erschöpfung): state.mirrorProgress[timer] = Rest in ms; Blinken zählt wow.flashes
function GetMirrorTimerProgress(timer) return (state.mirrorProgress or {})[timer] end
wow.flashes = 0
function FlashClientIcon() wow.flashes = wow.flashes + 1 end
ERR_OUT_OF_MANA = "Nicht genug Mana"
-- Kontrollverlust: state.lossOfControl = { { locType, displayText, timeRemaining, displayType }, ... }
C_LossOfControl = {
  GetActiveLossOfControlDataCount = function() return #(state.lossOfControl or {}) end,
  GetActiveLossOfControlData = function(index) return (state.lossOfControl or {})[index] end,
}

-- UnitStat: Basiswert, Gesamtwert, positive und negative Buffs
function UnitStat(_, index)
  local value = state.stats[index] or 0
  local buff = state.statBuffs[index] or 0
  return value, value + buff, math.max(buff, 0), math.min(buff, 0)
end
function GetPVPSessionStats() return state.honorableKills end
function IsShiftKeyDown() return state.shiftDown end
function IsControlKeyDown() return state.controlDown == true end
function IsMetaKeyDown() return state.metaDown == true end
function IsAltKeyDown() return state.altDown == true end
-- Aktionsplätze: state.actions[platz] = { "item"/"spell"/"macro", id, subType } (GetActionInfo; Makro mit Zauber:
-- { "macro", Spell-ID, "spell" })
function GetActionInfo(slot)
  local action = (state.actions or {})[slot]
  if action then return action[1], action[2], action[3] end
end
-- Zauber auf den Mauszeiger und auf einen Platz legen; wie im Client wandert der alte Inhalt auf den Mauszeiger.
-- Nur C_Spell.PickupSpell: das globale PickupSpell fehlt in WoW Forever (Lua-Fehler beim Upgrade, LT-409)
function PlaceAction(slot)
  if not state.cursorSpell then return end
  state.actions = state.actions or {}
  local old = state.actions[slot]
  state.actions[slot] = { "spell", state.cursorSpell }
  state.cursorSpell = old and old[1] == "spell" and old[2] or nil
end
-- Zauberbuch: state.spellBook = { { id, lowRank } } (Name aus state.spellNames, Rang aus state.spellSubtexts).
-- Classic Era/TBC: alte Globals mit einem Reiter; WoW Forever: C_SpellBook mit IsSpellBookItemLowRank (nur dort).
function GetNumSpellTabs() return 1 end
function GetSpellTabInfo() return "Allgemein", nil, 0, #(state.spellBook or {}) end
function GetSpellBookItemName(slot)
  local entry = (state.spellBook or {})[slot]
  if entry then return state.spellNames[entry[1]], state.spellSubtexts[entry[1]] or "", entry[1] end
end
C_Spell.GetSpellSubtext = function(spellID) return state.spellSubtexts[spellID] end
C_Spell.GetSpellName = function(spellID) return state.spellNames[spellID] end
C_Spell.PickupSpell = function(spellID) state.cursorSpell = spellID end
if state.interface == 16001 then
  Enum = Enum or {}
  Enum.SpellBookSpellBank = { Player = 0, Pet = 1 }
  C_SpellBook = C_SpellBook or {}
  C_SpellBook.GetNumSpellBookSkillLines = function() return 1 end
  C_SpellBook.GetSpellBookSkillLineInfo = function()
    return { itemIndexOffset = 0, numSpellBookItems = #(state.spellBook or {}) }
  end
  C_SpellBook.GetSpellBookItemInfo = function(slot)
    local entry = (state.spellBook or {})[slot]
    return entry and { spellID = entry[1] } or nil
  end
  C_SpellBook.IsSpellBookItemLowRank = function(slot)
    local entry = (state.spellBook or {})[slot]
    return entry ~= nil and entry[2] == true
  end
end
function IsModifiedClick() return state.modifiedClick == true end
-- CVars: state.cvars[name] (Text); GetCVarBool wie im Client "1" = true
function GetCVar(name) return (state.cvars or {})[name] end
function SetCVar(name, value) state.cvars = state.cvars or {}; state.cvars[name] = tostring(value) end
function GetCVarBool(name) return GetCVar(name) == "1" end

-- Blizzards PixelUtil: Mindestgroesse 1 Pixel, sonst unveraendert (Skalierung 1)
PixelUtil = {
  SetWidth = function(region, width, minPixels) region:SetWidth(math.max(width, minPixels or 0)) end,
  SetHeight = function(region, height, minPixels) region:SetHeight(math.max(height, minPixels or 0)) end,
}
