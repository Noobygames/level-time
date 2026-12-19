-- Wo stoßen unsere Addons auf geheime Werte (LT-808: statt einzelner Fragen je API alles auf einmal)? Umhüllt IsSecret der
-- Namensräume von Level Time, Battle Time und Cooldown Time: jeder Treffer (true) zählt je Lage (Instanzart, Kampf) und
-- Aufrufstelle ("Datei.lua:Zeile" des ersten Aufrufers außerhalb von Lifecycle.lua, wo IsSecret/Readable liegen).
-- debugstack kostet: höchstens STACKS_PER_SECOND Stellen je Sekunde, der Rest zählt nur je Lage (site "?").
-- Ins Debug-Log (area "secret") beim Verlassen einer Lage (Ladebildschirm), alle FLUSH_SECONDS und beim Logout, je
-- Lage die MAX_SITES häufigsten Stellen. Stellen, die IsSecret in einer lokalen Variable halten, sieht die Sonde nicht.
local _, X = ...
local ns = X.LT
if not ns then return end
local DebugLog = X.DebugLog

local STACKS_PER_SECOND = 20
local FLUSH_SECONDS = 600
local MAX_SITES = 40
local STACK_DEPTH = 4

local counts = {}  -- [Lage] = { total, sites = { [Stelle] = Zahl } }
local stackBudget, budgetSecond = STACKS_PER_SECOND, -1

local function situation()
  local inInstance, instanceType = IsInInstance()
  local where = inInstance and instanceType or "world"
  return (InCombatLockdown() and "combat:" or "idle:") .. tostring(where)
end

-- Erste Stapelzeile außerhalb von Lifecycle.lua und dieser Datei, gekürzt auf "Datei.lua:Zeile"
local function callSite()
  local now = math.floor(GetTime())
  if now ~= budgetSecond then budgetSecond, stackBudget = now, STACKS_PER_SECOND end
  if stackBudget <= 0 then return "?" end
  stackBudget = stackBudget - 1
  local stack = debugstack(3, STACK_DEPTH, 0) or ""
  for line in stack:gmatch("[^\n]+") do
    -- Aufrufzeile zuerst; im Client steht sie als [string "@Pfad/Datei.lua"]:Zeile, dahinter <Datei.lua:Definitionszeile>
    local file, number = line:match('([%w_]+%.lua)"?%]?:(%d+)')
    local site = file and file .. ":" .. number
    if site and not site:find("^Lifecycle%.lua") and not site:find("^SecretProbe%.lua") then return site end
  end
  return "?"
end

local function note()
  local key = situation()
  local bucket = counts[key]
  if not bucket then
    bucket = { total = 0, sites = {} }
    counts[key] = bucket
  end
  bucket.total = bucket.total + 1
  local site = callSite()
  bucket.sites[site] = (bucket.sites[site] or 0) + 1
end

local function wrap(namespace)
  if type(namespace) ~= "table" or type(namespace.IsSecret) ~= "function" or namespace.secretProbeWrapped then return end
  local original = namespace.IsSecret
  namespace.secretProbeWrapped = true
  namespace.IsSecret = function(value)
    local secret = original(value)
    if secret and DebugLog.IsEnabled() then pcall(note) end
    return secret
  end
end

-- Zähler ins Log schreiben und leeren
local function flush(reason)
  if not DebugLog.IsEnabled() or next(counts) == nil then return end
  for key, bucket in pairs(counts) do
    local list = {}
    for site, count in pairs(bucket.sites) do list[#list + 1] = { site = site, count = count } end
    table.sort(list, function(a, b) return a.count > b.count end)
    for index = MAX_SITES + 1, #list do list[index] = nil end
    DebugLog.Write({ area = "secret", event = "secret.counts", extra = { situation = key, total = bucket.total,
      reason = reason, sites = list } })
  end
  counts = {}
end
X.FlushSecretProbe = flush

wrap(ns)
wrap(BattleTimeAPI)
ns.OnLogin(function()
  wrap(BattleTimeAPI)
  wrap(_G.CooldownTimeAPI)
end)
X.On("PLAYER_LEAVING_WORLD", function() flush("loading") end)
ns.OnLogout(function() flush("logout") end)
ns.Every(FLUSH_SECONDS, function() flush("timer") end)
