-- Alarm bei Angriff auf ein eigenes Ziel (LT-602, Einstellung bgAlarm, Standard an; Ton bgAlarmSound): meldet im
-- Alteractal, Arathibecken und Darkspear Islands, wenn der Feind eine Basis, einen Turm oder einen Friedhof angreift, den
-- die eigene Seite hält. Quellen wie beim Eroberungs-Timer (BattlegroundStatus.OnAssault): die Ansage des Schlachtfel-
-- ds (BattlegroundAnnounce, kommt zuerst) und das neue umkämpfte Kartensymbol; kein weiterer Chatwortlaut wird erraten.
-- "Eigen" = der Punkt gleichen Namens wurde zuletzt von der eigenen Fraktion gehalten (BattlegroundStatus.Holder, Abfrage
-- im Sekundentakt); der Angreifer muss die andere Fraktion sein. Beide Quellen melden denselben Angriff: je Ziel
-- höchstens ein Alarm in DEDUPE_SECONDS, insgesamt höchstens einer je THROTTLE_SECONDS (Ton).
-- Die Karte (UI/BattlegroundMap.lua) lässt das Symbol des Ziels blinken (Alarm.Flashing).
-- Fojji hat keinen Alarm; es markiert nur umkämpfte Ziele mit pulsierendem Ring (FojjiCore_Battlegrounds/Chart.lua:329-343),
-- Ansagewörter in Init.lua:595. Ton und Chatzeile sind hier neu.
local _, ns = ...
if ns.INERT then return end
ns.RegisterDefaults({ settings = { bgAlarm = true, bgAlarmSound = true } })

local Status = ns.BattlegroundStatus
local BattlegroundAlarm = {}
ns.BattlegroundAlarm = BattlegroundAlarm

local OBSERVE_SECONDS = 1
local DEDUPE_SECONDS = 15  -- derselbe Angriff aus Ansage und Kartensymbol
local THROTTLE_SECONDS = 3  -- Abstand zweier Töne
local FLASH_SECONDS = 10  -- so lange blinkt das Symbol
local ALARM_SOUND = SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959  -- wie die Bereit-Meldung (UI/BattlegroundDisplay.lua)
local OTHER = { Alliance = "Horde", Horde = "Alliance" }

local owned = {}  -- [Name klein] = true: zuletzt von der eigenen Fraktion gehalten
local alarmed = {}  -- [Name klein] = GetTime() des letzten Alarms
local lastSoundAt = -THROTTLE_SECONDS
local displayNames = {}  -- [Name klein] = Anzeigename beim letzten Abfragen

local function ownFaction()
  local faction = UnitFactionGroup and UnitFactionGroup("player")
  if ns.IsSecret(faction) then return nil end
  return OTHER[faction] and faction or nil
end

local function observe()
  local own = ownFaction()
  if not (own and Status.IsInBattleground()) then return end
  for _, point in ipairs(Status.Points()) do
    local lname = point.name:lower()
    displayNames[lname] = point.name
    local holder = Status.Holder(point)
    if holder then owned[lname] = holder == own end
  end
end

-- Angriff auf lname durch attacker (nil = unbekannt); true, wenn ein Alarm ausgelöst wurde
function BattlegroundAlarm.Assault(lname, attacker)
  local own = ownFaction()
  if not (ns.db and ns.db.bgAlarm and own and Status.IsInBattleground()) then return false end
  if not owned[lname] or attacker == own then return false end
  local now = GetTime()
  if alarmed[lname] and now - alarmed[lname] < DEDUPE_SECONDS then return false end
  alarmed[lname] = now
  ns.Print(string.format(ns.L.BG_ALARM_MESSAGE, displayNames[lname] or lname))
  if ns.db.bgAlarmSound and PlaySound and now - lastSoundAt >= THROTTLE_SECONDS then
    lastSoundAt = now
    PlaySound(ALARM_SOUND)
  end
  ns.Debug("bgalarm", "alarm for %s, attacker %s", lname, attacker or "unknown")
  return true
end

-- Blinkt das Ziel gerade (Alarm vor weniger als FLASH_SECONDS)?
function BattlegroundAlarm.Flashing(name)
  local at = alarmed[name:lower()]
  return at ~= nil and GetTime() - at < FLASH_SECONDS
end

-- Zustand für die Prüfung LT602.bg.alarm: wem welcher Punkt zuletzt gehörte und wann zuletzt alarmiert wurde
function BattlegroundAlarm.Dump()
  local now = GetTime()
  local lines = {}
  for lname, mine in pairs(owned) do
    lines[#lines + 1] = { name = lname, owned = mine, alarmedAgo = alarmed[lname] and now - alarmed[lname] or nil }
  end
  table.sort(lines, function(a, b) return a.name < b.name end)
  return { faction = ownFaction(), points = lines }
end

Status.OnAssault(BattlegroundAlarm.Assault)
ns.Every(OBSERVE_SECONDS, observe, function() return ns.db ~= nil and ns.db.bgAlarm == true end)
ns.RegisterEvent("PLAYER_ENTERING_WORLD", function()
  owned, alarmed, displayNames = {}, {}, {}
end)
