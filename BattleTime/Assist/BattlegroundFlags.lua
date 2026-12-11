-- Flaggen in der Kriegshymnenschlucht und auf den Darkspear Islands:
-- 1. Flaggenträger beider Teams (LT-670, Einstellung bgDisplayCarriers je Schlachtfeld): in Forever-Schlachtfeldern
--    stehen die Träger in den Einheiten arena1/arena2 (Technik von WSGForever; Blizzards Kartenflaggen
--    aktualisieren sich ebenfalls auf ARENA_OPPONENT_UPDATE, BattlefieldFlagDataProvider.lua). Name, Klasse und Leben
--    können geheim sein: nichts davon wird gelesen oder verglichen, nur an SetText/StatusBar gereicht (beides erlaubt
--    geheime Werte, SimpleFontStringAPI/SimpleStatusBarAPI). Unter 50 % Leben liefert UnitHealthPercent mit einer
--    Stufenkurve 1, sonst 0 (geheim); der Balken legt damit eine Warnfläche über den gegnerischen Träger (UI/BossBar.lua).
--    Einträge haben dieselbe Form wie Assist/BattlegroundBosses.lua, damit Fenster und Karte sie gleich zeichnen.
-- 2. Fallen gelassene Flagge ohne Chat (LT-671, Einstellung bgBarFlagReturn): die Punktestand-Widgets "n/3" zeigen das
--    blinkende Flaggen-Symbol, solange getragen wird (BattlegroundStatus.TeamScores().carrying, Technik von Forever BG).
--    Endet das Tragen, ohne dass sich ein Punktestand ändert, liegt die Flagge am Boden: Balken bis zur Rückkehr
--    (RETURN_SECONDS, Quelle Forever BG, sources.md). Neues Tragen oder eine Eroberung beendet ihn. Die Seite steht nicht
--    im Text, weil ungeprüft ist, ob das Symbol am eigenen oder am gegnerischen Stand blinkt (Prüfung LT671.bg.flagState).
--    Ein Zurückbringen per Klick ist vom Rückkehren nicht zu unterscheiden; der erste Stand nach dem Betreten zählt nicht.
local _, ns = ...
if ns.INERT then return end
local L = ns.L
local Status = ns.BattlegroundStatus

ns.RegisterDefaults({ settings = { bgDisplayCarriers = true, bgBarFlagReturn = true } })

local BattlegroundFlags = {}
ns.BattlegroundFlags = BattlegroundFlags

local FLAG_BATTLEGROUNDS = { wsg = true, ds = true }
local CARRIER_UNITS = { "arena1", "arena2" }
local SCAN_SECONDS = 0.5
local RETURN_SECONDS = 10
BattlegroundFlags.RETURN_SECONDS = RETURN_SECONDS
local LOW_HEALTH = 0.5  -- Anteil, ab dem der gegnerische Träger als angeschlagen gilt
local TEAMS = { "Alliance", "Horde" }
local OTHER = { Alliance = "Horde", Horde = "Alliance" }
local MAX_LOG = 20  -- gemerkte Flaggen-Wechsel für die Prüfung

local carriers = {}
local PREVIEW_CARRIERS = {
  { boss = { key = "arena1", name = "Thrall", faction = "Horde" }, live = true, hp = 35, max = 100, pct = 35, havePct = true,
    class = "SHAMAN", low = 1, haveLow = true },
  { boss = { key = "arena2", name = "Varian", faction = "Alliance" }, live = true, hp = 80, max = 100, pct = 80, havePct = true,
    class = "WARRIOR" },
}

-- Stufenkurve: Lebensanteil unter LOW_HEALTH -> 1, sonst 0 (Step rastet auf dem Punkt darunter ein,
-- Blizzard_AuraContainerShared.lua); nil ohne Kurven-API (Era, ältere Clients)
local lowCurve
local function lowHealthCurve()
  if lowCurve == nil and C_CurveUtil and C_CurveUtil.CreateCurve and Enum and Enum.LuaCurveType then
    lowCurve = C_CurveUtil.CreateCurve()
    lowCurve:SetType(Enum.LuaCurveType.Step)
    lowCurve:AddPoint(0, 1)
    lowCurve:AddPoint(LOW_HEALTH, 0)
    lowCurve:AddPoint(1, 0)
  end
  return lowCurve
end

local function readable(value, kind)
  if ns.IsSecret(value) or type(value) ~= kind then return nil end
  return value
end

-- Eintrag eines Trägers oder nil (Einheit fehlt); faction nil, wenn unlesbar
local function carrier(unit)
  local okExists, exists = pcall(UnitExists, unit)
  if not okExists or ns.IsSecret(exists) or not exists then return nil end
  local okName, name = pcall(UnitName, unit)
  local okClass, _, class = pcall(UnitClass, unit)
  local okFaction, faction = pcall(UnitFactionGroup, unit)
  local readableName = okName and readable(name, "string")
  local entry = { boss = { key = unit, name = readableName or L.BG_FLAG_CARRIER,
      faction = okFaction and OTHER[readable(faction, "string") or ""] and faction or nil },
    class = okClass and readable(class, "string") or nil, live = true }
  if okName then entry.label = name end  -- ohne Test: der Name darf geheim sein
  ns.BattlegroundBosses.Remember(entry, unit)
  local curve = lowHealthCurve()
  if curve and UnitHealthPercent then
    local ok, low = pcall(UnitHealthPercent, unit, true, curve)
    if ok then entry.lowValue, entry.haveLowValue = low, true end
  end
  return entry
end

local function scanCarriers()
  local list = {}
  for _, unit in ipairs(CARRIER_UNITS) do
    local entry = carrier(unit)
    if entry then table.insert(list, entry) end
  end
  -- Gegenteil-Regel: ist nur eine Seite lesbar, trägt der andere für das andere Team
  if #list == 2 then
    local a, b = list[1].boss, list[2].boss
    a.faction = a.faction or OTHER[b.faction or ""]
    b.faction = b.faction or OTHER[a.faction or ""]
  end
  local okOwn, own = pcall(UnitFactionGroup, "player")
  own = okOwn and readable(own, "string") or nil
  -- Warnfläche nur, wenn sicher der Gegner trägt
  for _, entry in ipairs(list) do
    if own and entry.boss.faction and entry.boss.faction ~= own and entry.haveLowValue then
      entry.low, entry.haveLow = entry.lowValue, true
    end
    entry.lowValue, entry.haveLowValue = nil, nil
  end
  carriers = list
end

-- Sichtbare Träger: { boss = { key, name (lesbar oder Ersatz), faction }, label (Name, darf geheim sein), class, live,
-- hp, max, pct, havePct, low (0/1, geheim) und haveLow (nur beim gegnerischen Träger) }; Vorschau WSG/DS: zwei Beispiele
function BattlegroundFlags.Carriers()
  local preview = Status.PreviewKey()
  if preview then return FLAG_BATTLEGROUNDS[preview] and PREVIEW_CARRIERS or {} end
  if not FLAG_BATTLEGROUNDS[Status.SettingsKey() or ""] then return {} end
  return carriers
end

---------------------------------------------------------------------------
-- Fallen gelassene Flagge
---------------------------------------------------------------------------
local lastCarrying, lastScores  -- letzter Stand der Widgets; nil bis zur ersten Beobachtung
local returnsAt = {}  -- [Team] = GetTime() der Rückkehr
local log = {}  -- { { at, team, kind = "pickup"|"drop"|"capture", Alliance, Horde } } für LT671.bg.flagState

local function inFlagBattleground()
  return ns.db ~= nil and FLAG_BATTLEGROUNDS[Status.SettingsKey() or ""] == true and not Status.PreviewKey()
end

local function note(team, kind, scores)
  table.insert(log, { at = GetTime(), team = team, kind = kind, Alliance = scores.Alliance, Horde = scores.Horde })
  if #log > MAX_LOG then table.remove(log, 1) end
  ns.Debug("bg", "flag %s %s", team, kind)
end

local function observeFlags()
  if not inFlagBattleground() then return end
  local scores = Status.TeamScores()
  if not (scores and scores.carrying) then return end
  if lastCarrying then
    local scored = scores.Alliance ~= lastScores.Alliance or scores.Horde ~= lastScores.Horde
    if scored then returnsAt = {} end
    for _, team in ipairs(TEAMS) do
      local was, now = lastCarrying[team], scores.carrying[team]
      if now and not was then
        returnsAt[team] = nil
        note(team, "pickup", scores)
      elseif was and not now then
        if not scored then returnsAt[team] = GetTime() + RETURN_SECONDS end
        note(team, scored and "capture" or "drop", scores)
      end
    end
  end
  lastCarrying, lastScores = scores.carrying, { Alliance = scores.Alliance, Horde = scores.Horde }
end

-- Laufende Rückkehr-Balken (Form wie die Countdowns der Warteschlangen): { { name, seconds, total, flag = true } }
function BattlegroundFlags.Returns()
  local list = {}
  local now = GetTime()
  for _, team in ipairs(TEAMS) do
    local at = returnsAt[team]
    if at and at > now then table.insert(list, { name = L.BG_FLAG_RETURN, seconds = math.ceil(at - now), total = RETURN_SECONDS,
      flag = true }) end
  end
  return list
end

-- Zustand für die Prüfungen LT670.bg.carriers / LT671.bg.flagState
function BattlegroundFlags.Dump()
  local shown = {}
  for _, entry in ipairs(carriers) do
    table.insert(shown, { unit = entry.boss.key, faction = entry.boss.faction, class = entry.class,
      nameSecret = ns.IsSecret(entry.label), hpSecret = ns.IsSecret(entry.hp), lowSet = entry.haveLow == true })
  end
  return { carriers = shown, carrying = lastCarrying, log = log, returns = BattlegroundFlags.Returns() }
end

local function carriersWanted()
  return inFlagBattleground() and (ns.db.bgDisplay == true or ns.BattlegroundSettings.Get("bgDisplayMap") == true)
    and ns.BattlegroundSettings.Get("bgDisplayCarriers") == true
end

-- nur in Flaggen-Schlachtfeldern (BattlegroundStatus wendet beim Betreten und Verlassen neu an)
local function returnsWanted()
  return inFlagBattleground() and ns.db.bgDisplay == true and ns.db.bgBarFlagReturn == true
end

local events = ns.NewEventGroup()
events.Add("UPDATE_UI_WIDGET", nil, observeFlags)
ns.RegisterEvent("PLAYER_ENTERING_WORLD", function()
  carriers, lastCarrying, lastScores, returnsAt, log = {}, nil, nil, {}, {}
end)

ns.RegisterApply(function() events.SetActive(returnsWanted()) end)
ns.Every(SCAN_SECONDS, scanCarriers, carriersWanted)
