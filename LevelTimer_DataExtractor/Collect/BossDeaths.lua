-- Bosskampf-Mitschnitt (LT-708), Tode in der Gruppe ohne Kampflog (WoW Forever; mit Kampflog schreibt BossCombatLog.lua
-- samt letzten Treffern): Takt 1 s im Kampfversuch, Übergang lebendig -> tot von player, party1-4, raid1-40 wird eine Zeile
-- "death" (unit, name, alive = Lebende der Gruppe danach, size). Die Todesursache fehlt: Forever hat keinen
-- Kampflog, daher keine letzten Treffer. Geheimes zählt als
-- secrets.dead. Ende des Kampfs zeigt die Wipe-Tiefe: letzte death-Zeilen vor ENCOUNTER_END success = 0.
local _, X = ...
local BossLog = X.BossLog
if not BossLog or X.GET_COMBAT_EVENT then return end

local MAX_RAID = 40
local deadUnits, attempt = {}, nil

local function units()
  local raid = IsInRaid and IsInRaid()
  local list = raid and {} or { "player" }  -- im Schlachtzug ist man selbst auch eine raidN-Einheit
  local size = GetNumGroupMembers and GetNumGroupMembers() or 0
  if raid then
    for i = 1, math.min(size, MAX_RAID) do list[#list + 1] = "raid" .. i end
  else
    for i = 1, math.min(size - 1, 4) do list[#list + 1] = "party" .. i end
  end
  return list
end

X.LT.Every(1, function()
  local fight = BossLog.Fight()
  if not fight then return end
  if fight ~= attempt then attempt, deadUnits = fight, {} end
  local list = units()
  local dead = {}
  local newlyDead = {}
  for _, unit in ipairs(list) do
    if UnitExists(unit) then
      local isDead = BossLog.Read("dead", UnitIsDeadOrGhost(unit))
      if isDead == true then
        dead[unit] = true
        if not deadUnits[unit] then newlyDead[#newlyDead + 1] = unit end
      end
    end
  end
  deadUnits = dead
  local alive = #list
  for _ in pairs(dead) do alive = alive - 1 end
  for _, unit in ipairs(newlyDead) do
    BossLog.Add("death", { unit = unit, name = X.Readable((UnitName(unit))), alive = alive, size = #list })
  end
end)

-- Eigener Tod im Versuch: Blizzards Todesübersicht (C_DeathRecap, bis zu 10 Treffer) ist danach lesbar, obwohl Auren
-- und Kampflog geheim sind; je Treffer eine Zeile "recap" mit allen lesbaren Feldern (spellName, sourceName, amount,
-- overkill, currentHP, timestamp, ...). Verzögert, weil der Recap beim PLAYER_DEAD noch nicht aufgebaut ist.
local RECAP_DELAY = 1  -- Sekunden
X.On("PLAYER_DEAD", function()
  if not BossLog.Fight() or not (C_DeathRecap and C_DeathRecap.GetRecapEvents) then return end
  C_Timer.After(RECAP_DELAY, function()
    local ok, events = pcall(C_DeathRecap.GetRecapEvents)
    if not ok or type(events) ~= "table" then
      BossLog.Add("recap", { error = tostring(events) })
      return
    end
    for index, event in ipairs(events) do
      local fields = { index = index }
      if type(event) == "table" then
        for key, value in pairs(event) do
          local plain = BossLog.Read("recap", value)
          if type(plain) ~= "table" then fields[key] = plain end
        end
      end
      BossLog.Add("recap", fields)
    end
  end)
end)
