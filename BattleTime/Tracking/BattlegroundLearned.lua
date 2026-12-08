-- Gelernte Schlachtfeld-Werte statt fester Konstanten (LT-621), accountweit in den Einstellungen (db.bgLearned, kein
-- Profilbestandteil: Profiles.lua metaKeys; mit Level Time in LevelTimerDB, allein in BattleTimeDB):
--   capture[key]        letzte Eroberungszeiten in Sekunden (nur aus genau beobachteten Angriffen, LT-618)
--   pace[key][gehalten] letzte Punkte-Raten (Punkte je Sekunde) bei dieser Anzahl gehaltener Basen
-- key wie BattlegroundStatus.SettingsKey ("av", "ab", "wsg", "ds"). Es zählen die letzten MAX_SAMPLES Proben; ein Wert
-- gilt erst ab MIN_SAMPLES Proben und ist deren Median (Ausreißer stören nicht). Proben außerhalb des Plausibilitätsfensters
-- werden verworfen. Ohne gelernten Wert gelten die Standardwerte in Assist/BattlegroundStatus.lua.
local _, ns = ...
if ns.INERT then return end

ns.RegisterDefaults({
  settings = {
    bgLearned = { capture = {}, pace = {} },
    bgAssaultStarts = {},  -- laufende Angriffe mit genauem Beginn, überlebt /reload (Assist/BattlegroundStatus.lua)
  },
})

local BattlegroundLearned = {}
ns.BattlegroundLearned = BattlegroundLearned

local MAX_SAMPLES = 7
local MIN_SAMPLES = 3
local CAPTURE_WINDOW_MIN, CAPTURE_WINDOW_MAX = 0.7, 1.4  -- Anteil der erwarteten Eroberungszeit
local ASSUMED_CAPTURE_MIN, ASSUMED_CAPTURE_MAX = 5, 600  -- Sekunden, wenn die erwartete Zeit selbst nur geraten ist
local RATE_MIN, RATE_MAX = 0.05, 80  -- Punkte je Sekunde
local DECIMALS = 10  -- Capture auf Zehntelsekunden, Raten auf Tausendstel gerundet
local RATE_DECIMALS = 1000

-- Tabelle in den Einstellungen (legt fehlende Teile an); nil vor dem Login
local function store()
  local db = ns.db
  if not db then return nil end
  if type(db.bgLearned) ~= "table" then db.bgLearned = {} end
  local learned = db.bgLearned
  if type(learned.capture) ~= "table" then learned.capture = {} end
  if type(learned.pace) ~= "table" then learned.pace = {} end
  return learned
end

-- Median der Zahlen in list, nil bei weniger als MIN_SAMPLES (kaputte Einträge zählen nicht)
local function median(list)
  if type(list) ~= "table" then return nil end
  local values = {}
  for _, value in ipairs(list) do
    if type(value) == "number" and value == value then table.insert(values, value) end
  end
  if #values < MIN_SAMPLES then return nil end
  table.sort(values)
  local count = #values
  if count % 2 == 1 then return values[(count + 1) / 2] end
  return (values[count / 2] + values[count / 2 + 1]) / 2
end

local function round(value, factor)
  return math.floor(value * factor + 0.5) / factor
end

-- Probe anhängen, nur die letzten MAX_SAMPLES behalten
local function addSample(owner, key, value)
  if type(owner[key]) ~= "table" then owner[key] = {} end
  local list = owner[key]
  table.insert(list, value)
  while #list > MAX_SAMPLES do table.remove(list, 1) end
end

-- Gelernte Eroberungszeit in Sekunden, nil ohne genug Proben
function BattlegroundLearned.CaptureSeconds(key)
  local learned = key and store()
  local value = learned and median(learned.capture[key])
  return value and round(value, DECIMALS) or nil
end

-- Eroberungszeit took (Sekunden, genau beobachtet) vormerken; expected = bisher geltende Zeit, nil = nur geraten (dann
-- weites Fenster). Gibt zurück, ob die Probe plausibel war und gespeichert wurde.
function BattlegroundLearned.RecordCapture(key, took, expected)
  local learned = key and store()
  if not learned or type(took) ~= "number" then return false end
  local low, high = ASSUMED_CAPTURE_MIN, ASSUMED_CAPTURE_MAX
  if expected then low, high = expected * CAPTURE_WINDOW_MIN, expected * CAPTURE_WINDOW_MAX end
  if took < low or took > high then return false end
  addSample(learned.capture, key, round(took, DECIMALS))
  return true
end

-- Gelernte Punkte-Rate (Punkte je Sekunde) bei held gehaltenen Basen, nil ohne genug Proben
function BattlegroundLearned.Rate(key, held)
  local learned = key and store()
  local byHeld = learned and learned.pace[key]
  local value = type(byHeld) == "table" and median(byHeld[held])
  return value and round(value, RATE_DECIMALS) or nil
end

function BattlegroundLearned.RecordRate(key, held, rate)
  local learned = key and store()
  if not learned or type(rate) ~= "number" or rate < RATE_MIN or rate > RATE_MAX then return false end
  if type(learned.pace[key]) ~= "table" then learned.pace[key] = {} end
  addSample(learned.pace[key], held, round(rate, RATE_DECIMALS))
  return true
end

-- Rohdaten für die Prüfung LT621.bg.learned (Debug-Log): Proben je Schlachtfeld
function BattlegroundLearned.Dump()
  local learned = store()
  return learned and { capture = learned.capture, pace = learned.pace } or nil
end
