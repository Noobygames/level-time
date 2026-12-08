-- Übernahme beim Wechsel auf Level Time: Partien, die Battle Time allein in BattleTimeDB gespeichert hat, ziehen beim
-- ersten Login mit Level Time in den Verlauf des Charakters in LevelTimerStatsDB um (nach Zeit einsortiert, doppelte
-- Partien gleicher Zeit und Karte übersprungen) und werden aus BattleTimeDB entfernt. Einstellungen bleiben getrennt.
-- Die Gegenrichtung gibt es nicht: ohne Level Time sind dessen gespeicherte Daten nicht geladen.
local _, ns = ...
if not ns.HOSTED then return end

-- Einträge des eingeloggten Charakters in BattleTimeDB: alle mit seiner GUID (allein evtl. unter "Name-GUID" und
-- "Name-Realm" zugleich angelegt), dazu der Eintrag unter seinem Schlüssel, sofern er keinem anderen Charakter gehört
local function standaloneEntries(characters)
  local guid = UnitGUID("player")
  local entries = {}
  for key, data in pairs(characters) do
    if type(data) == "table" then
      local own = guid and data.guid == guid
      local sameKey = key == ns.characterKey and (data.guid == nil or not guid)
      if own or sameKey then table.insert(entries, data) end
    end
  end
  return entries
end

local function matchKey(match)
  return tostring(match.time) .. "|" .. tostring(match.map)
end

local function handOver()
  local characters = BattleTimeDB and BattleTimeDB.characters
  if type(characters) ~= "table" then return end
  local target = ns.character.battlegrounds
  local known, moved = {}, 0
  for _, match in ipairs(target) do known[matchKey(match)] = true end
  for _, source in ipairs(standaloneEntries(characters)) do
    local list = type(source.battlegrounds) == "table" and source.battlegrounds or {}  -- kaputte Daten überspringen
    for _, match in ipairs(list) do
      if type(match) == "table" and not known[matchKey(match)] then
        known[matchKey(match)] = true
        table.insert(target, match)
        moved = moved + 1
      end
    end
    source.battlegrounds = {}
  end
  if moved == 0 then return end
  table.sort(target, function(a, b) return (a.time or 0) < (b.time or 0) end)
  ns.Debug("battleground", "handover: %s matches from BattleTimeDB", moved)
end

ns.OnLogin(handOver)
