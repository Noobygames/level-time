-- LT-771: Boss-Zähler über alle Läufe, Tooltip-Zeile, Aliase und zweiter Charakter
local Bosses, Kills = addon.InstanceBosses, addon.BossKills
local postCalls = {}
Enum = Enum or {}
Enum.TooltipDataType = { Unit = 2 }
TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn) postCalls[kind] = fn end }
function GameTooltip:GetUnit() return "Name", "mouseover" end
local tooltipLines = {}
function GameTooltip:AddLine(text) table.insert(tooltipLines, text) end
local function count(word)
  local n = 0
  for _, line in ipairs(tooltipLines) do if line:find(word, 1, true) then n = n + 1 end end
  return n
end
local function showTooltip()
  tooltipLines = {}
  postCalls[Enum.TooltipDataType.Unit](GameTooltip)
end

local DEADMINES = { name = "Die Todesminen", type = "party", difficulty = 1, mapID = 36, maxPlayers = 5 }
local OTHER = { name = "Die Tiefschwarze Grotte", type = "party", difficulty = 1, mapID = 33, maxPlayers = 5 }
local boss = Bosses.List(36, 1)[1]

local function runWithKill(seconds)
  wow.state.instance = OTHER
  wow.fire("PLAYER_ENTERING_WORLD")
  wow.advance(31 * 60)
  wow.state.instance = DEADMINES
  wow.fire("PLAYER_ENTERING_WORLD")
  wow.fire("PLAYER_REGEN_DISABLED")
  wow.advance(seconds)
  wow.fire("ENCOUNTER_END", boss, "Boss", 1, 5, 1)
end

wow.login({ level = 60, xp = 0, xpMax = 100000 })
addon.Set("tooltipKillCount", true)
runWithKill(400)
expect("offener Lauf zählt", Kills.Count(boss), 1)
runWithKill(300)
expect("zwei Läufe", Kills.Count(boss), 2)
expect("schnellster Kill", Kills.Fastest(boss), 300)
expect("Alias zählt zum selben Boss", Kills.Count(162), Kills.Count(2742))
expect("unbekannter Boss", Kills.Fastest(999999), nil)

local npc = Bosses.NpcID(boss)
wow.state.units.mouseover = { name = "Boss", level = 20, hostile = true, guid = "Creature-0-1-36-1-" .. npc .. "-00001" }
showTooltip()
expect("Tooltip-Zeile", tooltipLines[1], "2-mal besiegt · schnellster Kill " .. addon.Format.Duration(300))
expect("nur die Boss-Zeile, keine Kill-Zähler-Zeile", count("getötet") + count("besiegt"), 1)

-- zweiter Charakter
LevelTimerStatsDB.characters["Zweit-Realm"] = { instanceLog = { { time = 1, mapID = 36, difficultyID = 1, bosses = tostring(boss),
  splits = "100", seconds = 200 } } }
expect("zweiter Charakter einzeln", Kills.Count(boss, "Zweit-Realm"), 1)
expect("alle Charaktere", Kills.CountAll(boss), 3)
showTooltip()
expect("Tooltip mit allen Charakteren", tooltipLines[1]:find("(alle Charaktere: 3)", 1, true) ~= nil, true)

wow.state.units.mouseover.guid = wow.SECRET
showTooltip()
expect("geheime GUID: keine Boss-Zeile", count("besiegt"), 0)

wow.state.units.mouseover.guid = "Creature-0-1-36-1-" .. npc .. "-00001"
addon.Set("tooltipBossKills", false)
showTooltip()
expect("Einstellung aus: keine Zeile", count("besiegt"), 0)
