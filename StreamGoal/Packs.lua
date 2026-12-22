-- Vorlagen und Pakete (Roadmap 301): mehrere Ziele mit einem Klick anlegen. Fertige Pakete (Packs.BUILTIN, Ziele
-- relativ zum aktuellen Level) und eigene: die laufenden Ziele als Paket speichern (StreamGoalDB.packs[Name]),
-- als Text teilen ("LT1:goals:..." über den Serializer von Level Time, ohne loadstring) und wieder einlesen.
-- Paket = { goals = { { kind, params, target, extras }, ... } }; params/extras sind die Eingaben vor prepare
-- (goal.source), flach (nur Text, Zahl, Wahrheitswert). Beim Einlesen prüft Goals.Create jede Eingabe wie bei Hand.
local _, ns = ...
local LT = ns.LT
local Goals = ns.Goals
local L = ns.L

local Packs = {}
ns.Packs = Packs

Packs.SERIAL_KIND = "goals"
Packs.MAX_NAME_LENGTH = 30
local MAX_PACK_GOALS = Goals.MAX_ACTIVE
Packs.MAX_GOALS = MAX_PACK_GOALS
Packs.MAX_PACKS = 50  -- eigene Pakete; Importe sollen die gespeicherten Daten nicht unbegrenzt füllen

-- Fertige Pakete; target(level) = Ziel abhängig vom aktuellen Level
Packs.BUILTIN = {
  {
    key = "hardcore", label = "SG_PACK_HARDCORE",
    goals = {
      { kind = "rule", params = { rule = "nodeath" }, target = function(level) return level + 10 end },
      { kind = "level", target = function(level) return level + 5 end },
      { kind = "kills", params = { source = "pve" }, target = function() return 250 end },
    },
  },
  {
    key = "selffound", label = "SG_PACK_SELFFOUND",
    goals = {
      { kind = "rule", params = { rule = "nohelp" }, target = function(level) return level + 10 end },
      { kind = "gold", params = { mode = "earn" }, target = function() return 10 end },
      { kind = "quest", params = { mode = "count" }, target = function() return 25 end },
    },
  },
  {
    key = "dungeons", label = "SG_PACK_DUNGEONS",
    goals = {
      { kind = "dungeon", params = {}, target = function() return 10 end },
      { kind = "quest", params = { mode = "count" }, target = function() return 10 end },
      { kind = "rule", params = { rule = "nodeath" }, target = function(level) return level + 3 end },
    },
  },
  {
    key = "explorer", label = "SG_PACK_EXPLORER",
    goals = {
      { kind = "explore", params = { mode = "count" }, target = function() return 10 end },
      { kind = "quest", params = { mode = "count" }, target = function() return 15 end },
      { kind = "rule", params = { rule = "notaxi" }, target = function(level) return level + 3 end },
    },
  },
}

local function builtin(key)
  for _, pack in ipairs(Packs.BUILTIN) do
    if pack.key == key then return pack end
  end
end

-- Ziele eines fertigen Pakets für das aktuelle Level als Eingaben
local function resolveBuiltin(pack)
  local goals = {}
  for _, entry in ipairs(pack.goals) do
    local target = entry.target(LT.level)
    local cap = (entry.kind == "level" or entry.kind == "rule") and LT.Experience.MaxLevel()
    if cap then target = math.min(target, cap) end
    table.insert(goals, { kind = entry.kind, params = Goals.CopyFlat(entry.params), target = target })
  end
  return goals
end

-- Name eines Pakets für die Anzeige: fertige übersetzt, eigene wie gespeichert
function Packs.Label(key)
  local pack = builtin(key)
  if pack then return L[pack.label] end
  return key
end

-- Alle Pakete: erst die fertigen, dann die eigenen alphabetisch. { { key, builtin } }
function Packs.List()
  local list = {}
  for _, pack in ipairs(Packs.BUILTIN) do table.insert(list, { key = pack.key, builtin = true }) end
  local own = {}
  for name in pairs(ns.db.packs) do table.insert(own, name) end
  table.sort(own)
  for _, name in ipairs(own) do table.insert(list, { key = name, builtin = false }) end
  return list
end

local function goalsOf(key)
  local pack = builtin(key)
  if pack then return resolveBuiltin(pack) end
  local own = ns.db.packs[key]
  return own and own.goals or nil
end

-- Titel der Ziele eines Pakets, ohne sie anzulegen (Tooltip in der Sammlung); fertige für das aktuelle Level
function Packs.Titles(key)
  local titles = {}
  for _, entry in ipairs(goalsOf(key) or {}) do
    if Goals.GetKind(entry.kind) then table.insert(titles, ns.Pool.Title(entry)) end
  end
  return titles
end

-- Eingaben anlegen, so viele wie Platz ist; Rückgabe: Anzahl angelegt, erster Fehlertext
local function createAll(entries)
  if Goals.UsedSlots() + #entries > Goals.MAX_ACTIVE then
    return 0, string.format(L.SG_ERR_PACK_ROOM, #entries, Goals.MAX_ACTIVE - Goals.UsedSlots())
  end
  local created, firstError = 0, nil
  for _, entry in ipairs(entries) do
    local ok, goal, err = pcall(Goals.Create, entry.kind, Goals.CopyFlat(entry.params), entry.target,
      Goals.CopyFlat(entry.extras))
    if ok and goal then
      created = created + 1
    else
      firstError = firstError or (ok and err) or L.SG_ERR_IMPORT
    end
  end
  return created, firstError
end

-- Paket anlegen; Rückgabe: Anzahl angelegter Ziele, Fehlertext oder nil
function Packs.Apply(key)
  local entries = goalsOf(key)
  if not entries then return 0, string.format(L.SG_ERR_PACK_UNKNOWN, tostring(key)) end
  return createAll(entries)
end

-- Laufende Ziele (ohne Teilziele) als Eingaben
local function activeEntries()
  local entries = {}
  for _, goal in ipairs(Goals.Active()) do
    local source = goal.source
    if source and not ns.Checklist.IsNested(goal) and not goal.cell then
      table.insert(entries, { kind = goal.kind, params = Goals.CopyFlat(source.params), target = source.target,
        extras = Goals.CopyFlat(source.extras) })
    end
  end
  return entries
end

-- Fehlertext, wenn für ein neues eigenes Paket kein Platz mehr ist; sonst nil
local function fullError()
  local count = 0
  for _ in pairs(ns.db.packs) do count = count + 1 end
  if count >= Packs.MAX_PACKS then return string.format(L.SG_ERR_PACK_FULL, Packs.MAX_PACKS) end
end

-- Laufende Ziele als eigenes Paket speichern (überschreibt ein gleichnamiges); Rückgabe: Fehlertext oder nil
function Packs.Save(name)
  name = strtrim(name or "")
  if name == "" or ns.Kinds.TextLength(name) > Packs.MAX_NAME_LENGTH or builtin(name) then
    return L.SG_ERR_PACK_NAME
  end
  local entries = activeEntries()
  if #entries == 0 then return L.SG_ERR_PACK_EMPTY end
  if not ns.db.packs[name] and fullError() then return fullError() end
  ns.db.packs[name] = { goals = entries, savedAt = time() }
  return nil
end

-- Gibt es schon ein eigenes Paket dieses Namens (Speichern würde es überschreiben)?
function Packs.Exists(name)
  return ns.db.packs[strtrim(name or "")] ~= nil
end

function Packs.Delete(name)
  if not ns.db.packs[name] then return false end
  ns.db.packs[name] = nil
  return true
end

---------------------------------------------------------------------------
-- Teilen als Text
---------------------------------------------------------------------------
-- Eingaben { { kind, params, target, extras } } als Text "LT1:goals:..."; own = true kennzeichnet Vorlagen
-- (Library.lua), damit ein Import sie von Paketen unterscheidet (Sharing.lua)
function Packs.Encode(name, entries, own)
  return LT.Serializer.Encode(Packs.SERIAL_KIND, { name = name, goals = entries, own = own or nil })
end

function Packs.Export(key)
  local entries = goalsOf(key)
  if not entries then return nil end
  return Packs.Encode(Packs.Label(key), entries)
end

-- Fremder Text darf keine Formatcodes (|T Symbol, |c Farbe, |H Link) in Karten und Chat schmuggeln
local function noCodes(text)
  return (text:gsub("|", ""))
end

local function flatWithoutCodes(values)
  local copy = Goals.CopyFlat(type(values) == "table" and values)
  for key, value in pairs(copy) do
    if type(value) == "string" then copy[key] = noCodes(value) end
  end
  return copy
end

-- Fremde Eingaben einer Art säubern (Import und Gruppenziele). Quest-Links zuerst auf die ID reduzieren: ohne "|"
-- läse Quests.Parse auch Farbe, Level und die Zahlen im Namen als IDs.
function Packs.CleanParams(kind, params)
  local copy = Goals.CopyFlat(type(params) == "table" and params)
  if kind == "quest" and type(copy.input) == "string" then
    copy.input = table.concat((ns.QuestGoals.Parse(copy.input)), " ")
  end
  return flatWithoutCodes(copy)
end

-- Eingelesenes prüfen: nur bekannte Arten, flache Eingaben, Zahl oder nichts als Ziel, höchstens limit Einträge
local function sanitize(data, limit)
  if type(data) ~= "table" or type(data.goals) ~= "table" then return nil end
  local entries = {}
  for index = 1, limit do
    local entry = data.goals[index]
    if entry == nil then break end
    if type(entry) ~= "table" or type(entry.kind) ~= "string" or not Goals.GetKind(entry.kind) then return nil end
    local target = entry.target
    if target ~= nil and type(target) ~= "number" then return nil end
    -- endlich und über 0 (NaN ist sich selbst ungleich): sonst scheitern Titel und Fortschritt erst beim Anzeigen
    if target and (target ~= target or target == math.huge or target <= 0) then return nil end
    table.insert(entries, { kind = entry.kind, params = Packs.CleanParams(entry.kind, entry.params), target = entry.target,
      extras = flatWithoutCodes(entry.extras) })
  end
  if #entries == 0 then return nil end
  local name = type(data.name) == "string" and strtrim(noCodes(data.name)) or ""
  return entries, name, data.own == true
end

-- Text lesen und prüfen; limit = höchstens so viele Einträge (Standard: ein Paket). Rückgabe: Eingaben, Name und ob es
-- Vorlagen sind (own), oder nil
function Packs.Decode(text, limit)
  return sanitize(LT.Serializer.Decode(Packs.SERIAL_KIND, strtrim(text or "")), limit or MAX_PACK_GOALS)
end

-- Freier Name für ein eingelesenes Paket: ein vorhandenes wird nicht überschrieben ("Name 2", "Name 3", ...)
local function freeName(name)
  local free, number = name, 1
  while ns.db.packs[free] do
    number = number + 1
    free = name .. " " .. number
  end
  return free
end

-- Text einlesen und als eigenes Paket speichern (Name aus dem Text, sonst "Import"); Rückgabe: Name oder nil, Fehler.
-- Ein Paket mit zu vielen Zielen wird abgelehnt statt still gekürzt. entries, name: schon dekodiert (Sharing.Import),
-- sonst wird hier dekodiert.
function Packs.Import(text, entries, name)
  if not entries then entries, name = Packs.Decode(text, MAX_PACK_GOALS + 1) end
  if not entries then return nil, L.SG_ERR_IMPORT end
  if #entries > MAX_PACK_GOALS then return nil, string.format(L.SG_ERR_PACK_MANY, MAX_PACK_GOALS) end
  if fullError() then return nil, fullError() end
  if name == "" or builtin(name) or ns.Kinds.TextLength(name) > Packs.MAX_NAME_LENGTH then
    name = L.SG_PACK_IMPORTED
  end
  name = freeName(name)
  ns.db.packs[name] = { goals = entries, savedAt = time() }
  return name
end
