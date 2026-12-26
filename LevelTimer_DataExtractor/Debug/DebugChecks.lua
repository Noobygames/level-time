-- Prüfungen und Ereignis-Proben für offene Vikunja-Tickets (Label „Im Spiel prüfen“): was sonst ein Mensch im Spiel
-- ablesen müsste (Werte, Zustände, Einstellungen, Entscheidungen der Module), steht nach /lt debug check bzw. mit
-- laufendem /lt debug log im Debug-Log. Die Entscheidungen selbst schreiben die Module mit ns.Debug, Chatzeilen
-- (ns.Print) stehen als Bereich "print" darin. Lädt nach allen Modulen; die Prüfungen lesen nur, ändern nichts und
-- rufen keine geschützten Funktionen.
-- Namen: "<Roadmap>.<Bereich>.<Was>" (Nummer = Roadmap-Punkt), allgemeine ohne Nummer. Das Ticket nennt die Namen,
-- die es beantworten.
local _, X = ...
local ns = X.LT  -- Namespace von Level Time (LevelTimerAPI); ohne Level Time gibt es keinen Debug-Teil
local BT = BattleTimeAPI  -- Namespace von Battle Time (Schlachtfeld-Module); fehlt ohne Battle Time
-- Namespace der Aura-Alarme für die eigene Klasse: das Klassen-Addon, wenn es sie beansprucht (ClaimClass), sonst
-- Cooldown Time; fehlt ohne beide
local function auraNamespace()
  local class = select(2, UnitClass("player"))
  local owner = CooldownTimeCore and CooldownTimeCore.ClassOwner and CooldownTimeCore.ClassOwner(class)
  for _, api in pairs({ stf = ShamanTimeForeverAPI, ptf = PaladinTimeForeverAPI }) do
    if owner and not rawget(api, "INERT") and owner == api.DISPLAY_NAME then return api end
  end
  return CooldownTimeAPI or ShamanTimeForeverAPI or PaladinTimeForeverAPI
end
local CT = auraNamespace()
if not ns then return end
local DebugLog = X.DebugLog
local Probe = DebugLog.Probe
local call, callValues, safe, api = Probe.call, Probe.callValues, Probe.safe, Probe.api
local write, packCount = DebugLog.Write, DebugLog.PackCount
local Stats = ns.Stats

local MAX_ITEMS = DebugLog.MAX_TABLE_ITEMS  -- mehr Einträge je Liste schreibt das Log nicht; längere werden geteilt
local RECENT_ENTRIES = 3                     -- letzte Journal-Einträge je Prüfung
local NAMEPLATES = 40
local SAMPLE_DURATION = 2 * 86400 + 3 * 3600 + 4 * 60 + 5  -- 2 Tage 3 h 4 min 5 s (Einheiten je Sprache, 194)
local LONG_DURATION = 123 * 86400 + 4 * 3600                -- über 100 Tage (139)
local SAMPLE_COPPER = 23005                                  -- 2 Gold 30 Silber 5 Kupfer (194)

---------------------------------------------------------------------------
-- Helfer
---------------------------------------------------------------------------
-- Liste in Stücke zu MAX_ITEMS (das Log kürzt längere Listen)
local function chunked(list)
  local chunks = {}
  for index, item in ipairs(list) do
    if (index - 1) % MAX_ITEMS == 0 then chunks[#chunks + 1] = {} end
    table.insert(chunks[#chunks], item)
  end
  return chunks
end

-- Wert als kurzer Text (Tabellen als JSON)
local function plain(value)
  if ns.IsSecret(value) then return "<secret>" end
  if type(value) == "table" then return DebugLog.Encode(value) end
  return tostring(value)
end

-- object:name(...) geschützt; nil, wenn es die Methode nicht gibt
local function method(object, name, ...)
  if type(object) ~= "table" or type(object[name]) ~= "function" then return nil end
  return safe(object[name], object, ...)
end

local function frameName(frame)
  return type(frame) == "table" and ns.Overrides.NameOf(frame) or frame
end

-- Erster Ankerpunkt mit dem Namen des Bezugsrahmens
local function pointOf(frame)
  if type(frame) ~= "table" or type(frame.GetPoint) ~= "function" then return nil end
  local ok, point, relativeTo, relativePoint, x, y = pcall(frame.GetPoint, frame, 1)
  if not ok then return "error: " .. tostring(point) end
  return { point, frameName(relativeTo), relativePoint, x, y }
end

local function frameState(frame)
  if type(frame) ~= "table" then return false end
  return {
    shown = method(frame, "IsShown"), visible = method(frame, "IsVisible"), alpha = method(frame, "GetAlpha"),
    scale = method(frame, "GetScale"), width = method(frame, "GetWidth"), height = method(frame, "GetHeight"),
    point = pointOf(frame),
  }
end

local function framesByName(names)
  local result = {}
  for _, name in ipairs(names) do
    local frame = _G[name]
    if frame ~= nil then result[name] = frameState(frame) end
  end
  return result
end

-- Letzte count Einträge eines Journal-Eingangs (character.<log>, neueste zuletzt), neueste zuerst. Liest nur den
-- Eingang, damit die Prüfung das nachladbare Archiv nicht lädt.
local function recentEntries(logName, count)
  local inbox = ns.character and ns.character[logName] or {}
  local entries = {}
  for index = #inbox, math.max(1, #inbox - (count or RECENT_ENTRIES) + 1), -1 do
    entries[#entries + 1] = inbox[index]
  end
  return entries
end

-- Wie TimerWindow: XP-Balken nur mit Einstellung und solange der Charakter levelt
local function xpBarShown()
  return ns.db.showXpBar and ns.Experience.IsLeveling() or false
end

---------------------------------------------------------------------------
-- Ereignis-Proben, die DebugProbes.lua noch nicht hat (Taint, CVars, Fenster schließen, eigene Gruppen-Nachrichten)
---------------------------------------------------------------------------
local function durability()
  return ns.GearWarnings.GetOverallDurability()
end

local function afkState()
  return { afk = call("UnitIsAFK", "player"), dnd = call("UnitIsDND", "player") }
end

local function battlegroundWinner()
  return { winner = call("GetBattlefieldWinner"), activeMatchWinner = call("C_PvP.GetActiveMatchWinner"),
    faction = (callValues("UnitFactionGroup", "player")), instance = call("GetInstanceInfo") }
end

-- Eigene Nachricht im Gruppen-/Gildenchat (kam die Ansage beim Server an?); sender ist "Name" oder "Name-Realm"
local function isOwnMessage(_, sender)
  if type(sender) ~= "string" or ns.IsSecret(sender) then return false end
  local own = UnitName("player")
  return not ns.IsSecret(own) and (sender == own or sender:match("^([^-]+)") == own)
end

local function forPlayer(unit)
  return unit == "player"
end

-- CVar-Änderungen fremder Hand (Roadmap 397): eigene stehen schon als ns.Debug("comfort", "cvar ...") im Log,
-- dieselbe CVar mit demselben Wert innerhalb von CVAR_REPEAT_SECONDS nur einmal
local CVAR_REPEAT_SECONDS = 5
local lastCVar = {}  -- [Name] = { value, at }

local function foreignCVarChange(name, value)
  if ns.CVars.IsWriting() then return false end
  if type(name) ~= "string" or ns.IsSecret(name) or ns.IsSecret(value) then return true end
  local now, last = GetTime(), lastCVar[name]
  if last and last.value == value and now - last.at < CVAR_REPEAT_SECONDS then return false end
  if last then
    last.value, last.at = value, now
  else
    lastCVar[name] = { value = value, at = now }
  end
  return true
end

-- Beute-Würfe (364): was Client und Historie zu einem Wurf liefern (Würfel-ID gleich der Historie? geheim?)
local function lootRollStart(rollID)
  return { link = call("GetLootRollItemLink", rollID), info = call("GetLootRollItemInfo", rollID),
    timeLeft = call("GetLootRollTimeLeft", rollID), active = call("GetActiveLootRollIDs") }
end

local function legacyRollChanged(itemIndex, playerIndex)
  return { item = call("C_LootHistory.GetItem", itemIndex),
    player = call("C_LootHistory.GetPlayerInfo", itemIndex, playerIndex) }
end

local function lootDrop(encounterID, lootListID)
  local drop = call("C_LootHistory.GetSortedInfoForDrop", encounterID, lootListID)
  if type(drop) ~= "table" or ns.IsSecret(drop) then return { drop = drop } end
  local rolls = {}
  for index, info in ipairs(type(drop.rollInfos) == "table" and drop.rollInfos or {}) do
    if index > MAX_ITEMS then break end
    rolls[index] = { info.playerName, info.playerClass, info.state, info.roll, info.isWinner, info.isSelf }
  end
  local winner = type(drop.winner) == "table" and { drop.winner.playerName, drop.winner.roll } or drop.winner
  return { link = drop.itemHyperlink, lootListID = drop.lootListID, lootListKey = drop.lootListKey,
    allPassed = drop.allPassed, isTied = drop.isTied, winner = winner, rolls = rolls }
end

local EVENT_PROBES = {
  -- Beute-Würfe (364)
  { event = "START_LOOT_ROLL", extra = lootRollStart },
  { event = "CANCEL_LOOT_ROLL" },
  { event = "CANCEL_ALL_LOOT_ROLLS" },
  { event = "LOOT_ROLLS_COMPLETE" },
  { event = "LOOT_HISTORY_ROLL_CHANGED", extra = legacyRollChanged },
  { event = "LOOT_HISTORY_ROLL_COMPLETE" },
  { event = "LOOT_HISTORY_FULL_UPDATE", extra = function() return call("C_LootHistory.GetNumItems") end },
  { event = "LOOT_HISTORY_UPDATE_DROP", extra = lootDrop },
  { event = "LOOT_HISTORY_UPDATE_ENCOUNTER" },
  -- Taint und gesperrte Aktionen (alle Punkte mit „kein Aktion blockiert“): Addon-Name und Funktion
  { event = "ADDON_ACTION_BLOCKED", state = true },
  { event = "ADDON_ACTION_FORBIDDEN", state = true },
  { event = "MACRO_ACTION_BLOCKED" },
  { event = "MACRO_ACTION_FORBIDDEN" },
  -- CVars, die wir oder der Spieler ändern (329 Schritt 5, 330)
  { event = "CVAR_UPDATE", filter = foreignCVarChange },
  -- Einnahmen und Ausgaben nach Fenster (276): Reihenfolge Schließen gegen PLAYER_MONEY
  { event = "LOOT_OPENED" },
  { event = "LOOT_CLOSED" },
  { event = "MERCHANT_CLOSED" },
  { event = "MAIL_CLOSED" },
  { event = "TRADE_CLOSED" },
  { event = "TAXIMAP_CLOSED" },
  { event = "QUEST_FINISHED" },
  { event = "UPDATE_INVENTORY_DURABILITY", extra = durability },  -- 329 Schritt 2d (Haltbarkeit)
  -- AFK und Leerlauf (263, 283)
  { event = "PLAYER_FLAGS_CHANGED", filter = forPlayer, extra = afkState },
  -- Gruppe, Freunde, Inspizieren (291, 293, 329 Schritt 3a)
  { event = "GROUP_JOINED" },
  { event = "GROUP_LEFT" },
  { event = "INSPECT_READY" },
  { event = "BN_FRIEND_INVITE_ADDED" },
  -- Schlachtfeld-Ergebnis (246, Level Time Goals)
  { event = "PVP_MATCH_COMPLETE", extra = battlegroundWinner },
  -- Screenshots (294), Beute-Glitzer-Ziel (330)
  { event = "SCREENSHOT_FAILED" },
  { event = "PLAYER_SOFT_INTERACT_CHANGED" },
  -- Eigene Ansagen im Chat (264, 282, Level-Up-Ansage)
  { event = "CHAT_MSG_PARTY", filter = isOwnMessage },
  { event = "CHAT_MSG_PARTY_LEADER", filter = isOwnMessage },
  { event = "CHAT_MSG_INSTANCE_CHAT", filter = isOwnMessage },
  { event = "CHAT_MSG_INSTANCE_CHAT_LEADER", filter = isOwnMessage },
  { event = "CHAT_MSG_RAID", filter = isOwnMessage },
  { event = "CHAT_MSG_RAID_LEADER", filter = isOwnMessage },
  { event = "CHAT_MSG_GUILD", filter = isOwnMessage },
}

local function probeEvent(probe, ...)
  if not DebugLog.IsEnabled() then return end
  if probe.filter and not probe.filter(...) then return end
  local count = math.min(select("#", ...), Probe.MAX_EVENT_ARGS)
  while count > 0 and select(count, ...) == nil do count = count - 1 end
  local entry = { area = "event", event = probe.event, args = packCount(count, ...) }
  if probe.state then entry.state = Probe.playerState() end
  if probe.extra then entry.extra = safe(probe.extra, ...) end
  write(entry)
end

for _, probe in ipairs(EVENT_PROBES) do
  ns.RegisterEvent(probe.event, function(...) probeEvent(probe, ...) end)
end

-- Classic-Schlachtfelder melden den Sieger nur über UPDATE_BATTLEFIELD_SCORE (kommt alle paar Sekunden): nur
-- schreiben, wenn sich der Sieger ändert
local lastWinner
ns.RegisterEvent("UPDATE_BATTLEFIELD_SCORE", function()
  if not DebugLog.IsEnabled() then return end
  local winner = call("GetBattlefieldWinner")
  if winner == lastWinner then return end
  lastWinner = winner
  write({ area = "event", event = "UPDATE_BATTLEFIELD_SCORE", extra = battlegroundWinner() })
end)

---------------------------------------------------------------------------
-- Allgemeine Prüfungen: Einstellungen, Fensterzeilen, Frames, CVars
---------------------------------------------------------------------------
local check = DebugLog.AddCheck

-- Ehre-Zähler (LT-572): welcher Pfad aktiv ist und was die Ehre-Währung im Client meldet
check("LT572.honor.currency", function()
  local lines = { "source=" .. ns.HonorCounter.Source() }
  for _, id in ipairs(ns.HonorCounter.CurrencyIds()) do
    local info = C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo and C_CurrencyInfo.GetCurrencyInfo(id)
    lines[#lines + 1] = ("id=%s name=%s quantity=%s"):format(id, plain(info and info.name), plain(info and info.quantity))
  end
  return chunked(lines)
end)

-- Crit-Zähler (LT-573): Pfad und das zuletzt gesehene UNIT_COMBAT (ohne den geheimen Betrag selbst)
check("LT573.crits.secret", function()
  local sample = ns.CritCounter.LastSample()
  return { source = ns.CritCounter.Source(), event = plain(sample.event), flagText = plain(sample.flagText),
    unit = plain(sample.unit), amountSecret = plain(sample.amountSecret), attributed = plain(sample.attributed),
    time = plain(sample.time) }
end)

-- Alle Einstellungen als "Schlüssel=Wert" (welche Schalter waren beim Test an?)
check("settings.all", function()
  local keys = {}
  for key in pairs(ns.db) do keys[#keys + 1] = tostring(key) end
  table.sort(keys)
  local lines = {}
  for _, key in ipairs(keys) do lines[#lines + 1] = key .. "=" .. plain(ns.db[key]) end
  return chunked(lines)
end)

-- Was das Zeitfenster je Bereich zeigt: "Schalter*: Zeile=Wert | ..." (* = sichtbar). Antwortet auf alle Punkte
-- "Zeile zeigt ..." (150, 151, 270, 273, 276, 278, 283, 149)
local function windowRows(scope)
  local lines = {}
  for _, stat in ipairs(ns.STAT_LINES) do
    if not stat.available or stat.available() then
      local parts = {}
      for _, row in ipairs(stat.rows) do
        local ok, value = pcall(row.value, scope)
        parts[#parts + 1] = tostring(ns.L[row.label]) .. "=" .. (ok and plain(value) or "error: " .. tostring(value))
      end
      local shown = ns.IsStatShown(stat, ns.db) and "*" or ""
      lines[#lines + 1] = stat.setting .. shown .. ": " .. table.concat(parts, " | ")
    end
  end
  return chunked(lines)
end
check("window.rows.level", function() return windowRows(Stats.LEVEL) end)
check("window.rows.session", function() return windowRows(Stats.SESSION) end)
check("window.rows.instance", function() return windowRows(Stats.INSTANCE) end)

-- Zeitfenster: Reiter, XP-Balken, offener Instanz-Lauf (118, 149, 161)
check("window.state", function()
  local frame = _G.LevelTimerFrame
  local run = ns.Instances.GetCurrentRun()
  return {
    frame = frameState(frame), xpBar = xpBarShown(),
    scope = ns.db.windowScope, leveling = ns.Experience.IsLeveling(), instanceOpen = Stats.IsOpen(Stats.INSTANCE),
    run = run and { name = run.name, seconds = ns.Instances.GetRunSeconds(run), summary = { ns.Instances.Summarize(run) },
      running = ns.Instances.IsRunning() },
  }
end)

-- Eigene Fenster und Anzeigen: Sichtbarkeit, Größe, Position (Position nach /reload, Wandern beim Skalieren)
check("frames.addon", function()
  local names = {}
  for _, suffix in ipairs({ "Frame", "Alert", "Notice", "Camp", "Food", "Flight", "Splits", "LevelUp", "QuestItemBar",
    "Recap", "MinimapButton", "MapCoordinates", "Emergency", "DeathMap", "Options", "History",
    "ObsSignal", "SpellHistory", "TargetRange", "TargetThreat" }) do
    names[#names + 1] = ns.GlobalName(suffix)
  end
  return framesByName(names)
end)

-- 238/266: Blizzard-Fenster, die "Fenster verschieben" kennt (Position, Größe nach Öffnen und /reload)
check("238.moveFrames.frames", function()
  return { frames = framesByName(ns.MoveFrames.FRAME_NAMES), positions = ns.db.movedFrames,
    scales = ns.db.movedFrameScales }
end)

-- CVars der Komfort-Einstellungen mit Standardwerten und gemerkten Originalen (329 Schritt 5, 330, 2d)
local CVARS = {
  "autoLootDefault", "cameraDistanceMaxZoomFactor", "ffxGlow", "ffxDeath", "ffxNether", "weatherDensity",
  "RAIDweatherDensity", "nameplateShowEnemies", "nameplateShowFriends", "Sound_EnableEmoteSounds",
  "Sound_MasterVolume", "Sound_EnableAllSound", "SoftTargetInteract", "SoftTargetIconGameObject",
  "SoftTargetIconInteract", "SoftTargetNameplateInteract", "SoftTargetInteractRange", "SoftTargetIconLoot",
  "scriptErrors", "loadDeprecationFallbacks", "chatStyle", "chatMouseScroll",
  "threatShowNumeric", "countdownForCooldowns",
}
check("329.cvars", function()
  local values, defaults = {}, {}
  for _, name in ipairs(CVARS) do
    values[name] = call("C_CVar.GetCVar", name) or call("GetCVar", name)
    defaults[name] = call("C_CVar.GetCVarDefault", name)
  end
  return { values = values, defaults = defaults, originals = LevelTimerDB and LevelTimerDB.cvarOriginals,
    characterOriginals = ns.character and ns.character.cvarOriginals, lowLevelRaid = call("GetAllowLowLevelRaid"),
    lowLevelRaidOriginal = ns.character and ns.character.lowLevelRaidOriginal }
end)




-- 139/194: Zeit- und Geldtexte in der eingestellten Sprache, auch über 100 Tage
check("194.format.units", function()
  local levelSeconds = Stats.GetSeconds(Stats.LEVEL)  -- nil, bis /played geantwortet hat
  return { language = ns.db.language, duration = ns.Format.Duration(SAMPLE_DURATION),
    long = ns.Format.Duration(LONG_DURATION), clock = ns.Format.Clock(LONG_DURATION),
    plainMoney = ns.Format.PlainMoney(SAMPLE_COPPER), levelTime = levelSeconds and ns.Format.Duration(levelSeconds) }
end)




-- 180/280: letzte Tode mit Ursache, Ort und letzten Worten
check("280.deaths.recent", function() return recentEntries("deathLog") end)


-- 240: Questziel-Markierung je Namensplakette
check("240.questMarks.plates", function()
  local plates = {}
  for index = 1, NAMEPLATES do
    local unit = "nameplate" .. index
    if call("UnitExists", unit) == true then
      plates[#plates + 1] = { name = call("UnitName", unit), related = call("C_QuestLog.UnitIsRelatedToActiveQuest", unit),
        plate = frameState(call("C_NamePlate.GetNamePlateForUnit", unit)) }
    end
  end
  return { enabled = ns.db.questMarks, available = ns.QuestMarks.IsAvailable(), plates = plates }
end)

-- 249: gemerkte Lehrer-Fähigkeiten für die nächsten Level
check("249.trainer.cache", function()
  return { available = ns.TrainerCache.IsAvailable(), count = ns.TrainerCache.Count(),
    nextLevel = ns.TrainerCache.ForLevel(ns.level + 1), afterNext = ns.TrainerCache.ForLevel(ns.level + 2) }
end)



-- 268: Kandidaten für den Quest-Item-Knopf (mit Zone je Quest und Ort des Spielers), Wahl, Zielname
check("268.questItem.pick", function()
  local pick = ns.QuestItem.Pick()
  local candidates = ns.QuestItem.Candidates()
  for _, candidate in ipairs(candidates) do
    local inZone, signals = ns.QuestItem.ZoneOf(candidate.questID)
    candidate.inZone, candidate.zoneSignals = inZone, signals
    candidate.questMap = ns.QuestLog.QuestMap(candidate.questID)
  end
  local here = ns.QuestItem.Here()
  local names = {}
  for name in pairs(here.names) do names[#names + 1] = name end
  table.sort(names)
  return { candidates = candidates, pick = pick and { itemId = pick.itemId, questID = pick.questID },
    zoneOnly = ns.db.questButtonsZoneOnly, here = { mapID = here.mapID, zone = here.zone, names = names },
    targets = ns.QuestItem.TargetNames(), canTarget = ns.QuestItem.CanTarget(),
    buttons = framesByName({ ns.GlobalName("QuestItemButton"), ns.GlobalName("QuestTargetButton") }) }
end)

-- 268: benutzbare Taschengegenstände mit den Rohfeldern von C_Container.GetContainerItemQuestInfo (laut Doku
-- isQuestItem, questID, isActive in allen Zweigen; ob Forever questID/isActive für Quest-Gegenstände füllt, ist offen)
-- und den Taschen-Kandidaten des Quest-Item-Knopfs mit ihrer Quelle
check("268.questItem.bagItems", function()
  local bagCandidates = {}
  for _, candidate in ipairs(ns.QuestItem.Candidates()) do
    if candidate.source ~= "special" then
      bagCandidates[#bagCandidates + 1] = { questID = candidate.questID, itemId = candidate.itemId,
        source = candidate.source }
    end
  end
  return { api = api("C_Container.GetContainerItemQuestInfo") ~= nil,
    itemSpell = api("C_Item.GetItemSpell") ~= nil or api("GetItemSpell") ~= nil,
    usable = chunked(ns.QuestBagItems.Inspect()), candidates = bagCandidates,
    startItems = ns.character.questStartItems or false }
end)

-- 269: Koordinatentext der Weltkarte und Spielerposition
check("269.mapCoordinates", function()
  local map = _G.WorldMapFrame
  return { player = ns.MapCoordinates.PlayerText(nil), map = type(map) == "table" and safe(ns.MapCoordinates.Text, map),
    mapId = method(map, "GetMapID") }
end)






-- 277: Spielstunden der Woche (Summe, belegte Kacheln)
check("277.playHours", function()
  local grid = ns.PlayHours.Grid(ns.characterKey)
  local cells = {}
  for day, hours in pairs(grid.cells) do
    for hour, cell in pairs(hours) do
      if cell.seconds > 0 then cells[#cells + 1] = day .. "-" .. hour .. "=" .. cell.seconds .. "s/" .. cell.xp .. "xp" end
    end
  end
  return { total = grid.total, max = grid.maxSeconds, now = ns.PlayHours.Slot(time()), cells = chunked(cells) }
end)


-- 279: Linien der Fortschrittskurve (Anzahl Punkte, letzter Punkt)
check("279.progressCurve", function()
  local series = {}
  for _, line in ipairs(ns.ProgressCurve.Series(ns.characterKey)) do
    series[#series + 1] = { label = line.label, points = #line.points, last = line.points[#line.points],
      dashed = line.dashed }
  end
  return series
end)


-- 284-289, 293: Zeilen der Split-Liste mit Farbcodes (Gold lila, Toleranz gelb), Fußzeilen, Prognose, SSF
check("284.splitList.lines", function()
  local lines = {}
  for _, line in ipairs(ns.SplitList.BuildLines()) do
    lines[#lines + 1] = { level = line.level, seconds = line.seconds, delta = line.delta, text = line.deltaText,
      gold = line.gold, friend = line.friendText }
  end
  return { lines = lines, footer = ns.SplitList.BuildFooterLines(), comparison = ns.db.splitComparison,
    reference = ns.Splits.GetReferenceName and ns.Splits.GetReferenceName(), tolerance = ns.db.splitTolerancePercent }
end)






-- 246: Schlachtfeld-Sieger (Level Time Goals zählt einen Sieg einmal)
check("246.battleground", function()
  return { result = battlegroundWinner(), counted = StreamGoalDB and StreamGoalDB.bgResultCounted }
end)

-- 329 Schritt 3a/265: Freund, Gilde, vertrauenswürdig für das Ziel
check("329.social.target", function()
  local name, guid = (callValues("UnitName", "target")), call("UnitGUID", "target")
  if type(name) ~= "string" then return { target = false } end
  return { name = name, friend = call("C_FriendList.IsFriend", guid), guild = call("C_GuildInfo.MemberExistsByName", name),
    trusted = safe(ns.Friends.IsTrusted, name, guid), info = safe(ns.InviteInfo.Describe, name, guid) }
end)

-- 364: Beute-Würfe: welche Quelle (Historie alt/neu, Chat), welche Formate der Client kennt (roh), Blizzards
-- Würfelfenster und die verfolgten Würfe mit Zählung
check("364.lootRoll.api", function()
  local LootRolls = ns.LootRolls
  local formats, missing = {}, {}
  for _, name in ipairs(LootRolls.FORMAT_NAMES) do
    local format = _G[name]
    if format == nil then missing[#missing + 1] = name else formats[#formats + 1] = name .. "=" .. plain(format) end
  end
  local frames = {}
  for index = 1, 10 do
    local frame = _G["GroupLootFrame" .. index]
    if type(frame) ~= "table" then break end
    frames[index] = { state = frameState(frame), rollID = plain(frame.rollID) }
  end
  local tracked = {}
  for _, roll in ipairs(LootRolls.All()) do
    tracked[#tracked + 1] = { id = roll.id, link = roll.link, counts = LootRolls.Counts(roll), closed = roll.closed,
      fromHistory = roll.fromHistory, historyId = roll.historyId, dropKey = roll.dropKey }
  end
  return { source = LootRolls.HistorySource(), wanted = LootRolls.IsWanted(ns.db) and true or false,
    apis = { legacy = api("C_LootHistory.GetItem") ~= nil, drops = api("C_LootHistory.GetSortedInfoForDrop") ~= nil,
      activeIds = call("GetActiveLootRollIDs"), container = frameState(_G.GroupLootContainer) },
    missing = missing, formats = chunked(formats), frames = frames, tracked = tracked }
end)

-- 329 Schritt 3b: Chatfenster (Kampflog-Reiter, Knöpfe, Eingabezeile, Ausblenden)
check("329.chat.windows", function()
  local frames = {}
  for _, chatFrame in ipairs(ns.ChatFrames()) do
    local name = frameName(chatFrame)
    local tab = _G[name .. "Tab"]
    frames[#frames + 1] = { name = name, shown = method(chatFrame, "IsShown"), fading = method(chatFrame, "GetFading"),
      tab = frameState(tab), editBox = pointOf(_G[name .. "EditBox"]),
      buttonFrame = frameState(_G[name .. "ButtonFrame"]) }
  end
  return { frames = frames, buttons = framesByName({ "ChatFrameMenuButton", "ChatFrameChannelButton",
    "ChatFrameToggleVoiceDeafenButton", "QuickJoinToastButton", "FriendsMicroButton" }) }
end)

-- 329 Schritt 3b/5: Chatfarben (eine Gruppenfarbe)
check("329.chat.colors", function()
  local colors = {}
  for _, chatType in ipairs({ "PARTY", "PARTY_LEADER", "RAID", "RAID_LEADER", "RAID_WARNING", "INSTANCE_CHAT",
    "INSTANCE_CHAT_LEADER" }) do
    local info = ChatTypeInfo and ChatTypeInfo[chatType]
    colors[chatType] = info and { info.r, info.g, info.b } or false
  end
  return { colors = colors, originals = ns.character.chatColorOriginals }
end)

-- 329 Schritt 4: Namenshintergrund von Ziel und Fokus (Klassenfarbe), Klasse der Einheit
check("329.classColors", function()
  local result = {}
  for _, frame in ipairs(ns.ClassColors.Frames()) do
    local unit = frame.unit
    result[frameName(frame)] = { unit = unit, color = { method(ns.ClassColors.NameBackground(frame), "GetVertexColor") },
      class = unit and call("UnitClass", unit), player = unit and call("UnitIsPlayer", unit) }
  end
  return result
end)

-- 329 Schritt 2d/4: Haltbarkeit (eigene Summe gegen Anzeige), Lautstärke
check("329.characterFrame", function()
  local value, slider = ns.CharacterFrameExtras.Widgets()
  return { durability = ns.GearWarnings.GetOverallDurability(), lowest = ns.GearWarnings.GetLowestDurability(),
    shownText = method(value, "GetText"), shown = method(value, "IsShown"),
    slider = slider and { shown = method(slider, "IsShown"), value = method(slider, "GetValue") },
    volume = call("C_CVar.GetCVar", "Sound_MasterVolume") or call("GetCVar", "Sound_MasterVolume") }
end)

-- 329 Schritt 4: Minimap-Knöpfe und Mausrad
check("329.minimap", function()
  local zoom = {}
  for _, button in ipairs(ns.MinimapTweaks.ZoomButtons()) do zoom[frameName(button)] = frameState(button) end
  return { zoom = zoom, calendar = frameState(_G.GameTimeFrame), canWheelZoom = ns.MinimapTweaks.CanWheelZoom(),
    wheel = method(_G.Minimap, "IsMouseWheelEnabled"),
    buttonBar = ns.db.minimapButtonBar,
    collectedButtons = ns.MinimapBar and #ns.MinimapBar.Collected() or 0,
    barExpanded = ns.MinimapBar and ns.MinimapBar.IsExpanded() or false }
end)

-- 451: Minimap-Knopfleiste, Zustand je gesammeltem Knopf (Klickbarkeit, Deckkraft, Ebenen der Unterframes)
check("451.minimapBar.buttons", function()
  local bar = ns.MinimapBar and ns.MinimapBar.BarFrame()
  local buttons = {}
  for _, button in ipairs(ns.MinimapBar and ns.MinimapBar.Collected() or {}) do
    local children = {}
    local ok, list = pcall(function() return { button:GetChildren() } end)
    for _, sub in ipairs(ok and list or {}) do
      children[#children + 1] = { name = frameName(sub), level = method(sub, "GetFrameLevel"),
        strata = method(sub, "GetFrameStrata"), mouse = method(sub, "IsMouseEnabled") }
    end
    local state = frameState(button)
    state.name = frameName(button)
    state.objectType = method(button, "GetObjectType")
    state.effectiveAlpha = method(button, "GetEffectiveAlpha")
    state.mouse = method(button, "IsMouseEnabled")
    state.mouseClick = method(button, "IsMouseClickEnabled")
    state.enabled = method(button, "IsEnabled")
    state.strata = method(button, "GetFrameStrata")
    state.level = method(button, "GetFrameLevel")
    state.parent = frameName(method(button, "GetParent"))
    state.libDBIcon = type(state.name) == "string" and state.name:find("^LibDBIcon10_") ~= nil
    state.fadeOutPlaying = type(button.fadeOut) == "table" and method(button.fadeOut, "IsPlaying") or nil
    state.children = children
    buttons[#buttons + 1] = state
  end
  return { bar = bar and { level = method(bar, "GetFrameLevel"), strata = method(bar, "GetFrameStrata"),
    shown = method(bar, "IsShown"), mouse = method(bar, "IsMouseEnabled") }, buttons = buttons }
end)



-- 358: angemeldete Anzeigen: gespeicherter Eintrag gegen Anker und Größe des Rahmens
check("358.frames.positions", function()
  local result = {}
  for _, reg in ipairs(ns.Frames.All()) do
    result[reg.id] = { saved = ns.db.frames and ns.db.frames[reg.id], scale = ns.Frames.GetScale(reg.id),
      frame = frameState(reg.frame) }
  end
  return { locked = ns.db.locked, frames = result }
end)


-- 365: Blizzards Erfahrungs- und Rufleiste: gefundene Behälter und Leisten mit Zustand (Alpha, Maus, Rahmen)
-- LT-483: derselbe Zustand kurz nach Login oder /reload (afterLogin, automatisch gemerkt) und jetzt: kommt die
-- ausgeblendete Leiste nach dem Neuladen zurück, und sind die Trennstriche (Forever, dividers) mit ausgeblendet?
local XP_BAR_LOGIN_SECONDS = 5
local function blizzardXpBarState()
  local HideFrames = ns.HideFrames
  local function bars(kind)
    local list = {}
    for _, bar in ipairs(HideFrames.StatusBars(kind)) do
      local state = frameState(bar)
      state.name, state.mouse = frameName(bar), method(bar, "IsMouseEnabled")
      table.insert(list, state)
    end
    return list
  end
  local containers = {}
  for _, container in ipairs(HideFrames.StatusBarContainers()) do
    local state = frameState(container)
    local art = HideFrames.ContainerArt(container)
    state.name, state.shownBar, state.art = frameName(container), HideFrames.ShownBarIndex(container), #art
    state.artAlpha = art[1] and method(art[1], "GetAlpha")
    state.dividers, state.dividerAlpha = #art - 1, art[2] and method(art[2], "GetAlpha")
    table.insert(containers, state)
  end
  return { hideXp = ns.db.hideBlizzardXpBar, hideRep = ns.db.hideBlizzardRepBar,
    manager = type(_G.StatusTrackingBarManager) == "table", experienceIndex = HideFrames.BarIndex("experience"),
    reputationIndex = HideFrames.BarIndex("reputation"), containers = containers, xp = bars("experience"),
    rep = bars("reputation"), legacyXp = frameState(_G.MainMenuExpBar),
    maxLevelBar = frameState(_G.MainMenuBarMaxLevelBar), combat = call("InCombatLockdown") }
end

local xpBarAfterLogin = false
ns.RegisterEvent("PLAYER_ENTERING_WORLD", function()
  if xpBarAfterLogin or not (C_Timer and C_Timer.After) then return end
  xpBarAfterLogin = { pending = true }
  C_Timer.After(XP_BAR_LOGIN_SECONDS, function() xpBarAfterLogin = safe(blizzardXpBarState) end)
end)
check("LT483.xpBar.afterLogin", function()
  return { afterLogin = xpBarAfterLogin, now = blizzardXpBarState() }
end)

-- LT-436: Das Freunde-Rennen flüstert Level-Ups an Spieler, die in dieser Sitzung gefragt haben. Sind sie inzwischen
-- offline, meldet der Client dann "Spieler nicht gefunden" im Chat? Zählt diese Systemmeldungen seit dem Login.
local PLAYER_NOT_FOUND = _G.ERR_CHAT_PLAYER_NOT_FOUND_S
local playerNotFoundPattern = type(PLAYER_NOT_FOUND) == "string"
  and ("^" .. PLAYER_NOT_FOUND:gsub("%p", "%%%0"):gsub("%%%%s", "(.+)") .. "$") or nil
local playerNotFound = { count = 0, last = false }
ns.RegisterEvent("CHAT_MSG_SYSTEM", function(text)
  if not playerNotFoundPattern or type(text) ~= "string" or ns.IsSecret(text) then return end
  local name = text:match(playerNotFoundPattern)
  if name then playerNotFound.count, playerNotFound.last = playerNotFound.count + 1, name end
end)
check("LT436.friendRace.whisperOffline", function()
  return { friendRace = ns.db.friendRace, patternKnown = playerNotFoundPattern ~= nil,
    notFound = playerNotFound.count, last = playerNotFound.last }
end)



-- 442/LT-388: Grafikdetails und Beyond Ultra (WoW Forever): je CVar aktueller Wert, Client-Standard und gemerktes
-- Original; exists = false heißt, der Client kennt die CVar nicht (weatherDensity, rippleDetail, sunshafts, HDR*?).
-- paused = Pause in Instanzen greift gerade (Einstellung an und in einer Instanz).
check("LT388.graphics.cvars", function()
  local cvars, missing = {}, {}
  for _, name in ipairs(ns.ForeverGraphics.CVarNames()) do
    local default = Probe.call("C_CVar.GetCVarDefault", name)
    cvars[name] = { value = Probe.call("C_CVar.GetCVar", name), default = default, exists = default ~= nil,
      overridden = ns.CVars.IsOverridden(name) }
    if default == nil then missing[#missing + 1] = name end
  end
  local pause = ns.db[ns.ForeverGraphics.PAUSE.setting]
  return { available = ns.ForeverGraphics.IsAvailable(), enabled = ns.db.foreverGraphics, hdr = ns.db.graphicsHdr,
    paused = pause == true and IsInInstance() == true, missing = table.concat(missing, ","), cvars = cvars }
end)

-- 360: Layout des Hauptfensters: Zeilen des Modells, Maße und je sichtbarem Text die gemessene Breite gegen die
-- Fensterbreite (abgeschnitten = IsTruncated, wo es das gibt); Schrift der Rolle mit Kontur
local function fontStringState(fontString)
  return { text = plain(method(fontString, "GetText")), width = method(fontString, "GetStringWidth"),
    truncated = method(fontString, "IsTruncated"), font = { method(fontString, "GetFont") } }
end

check("360.window.layout", function()
  local elements, model = ns.TimerWindow.Elements(), ns.TimerWindow.Model()
  local texts = {}
  local barSlots = ns.TimerWindow.ActiveLayout() == "bar" and elements.barSlots or {}
  for _, fontString in ipairs({ elements.time, elements.big, elements.sub }) do
    if method(fontString, "IsShown") then texts[#texts + 1] = fontStringState(fontString) end
  end
  for index, row in ipairs(elements.rows) do
    if method(row.value, "IsShown") then
      -- LT564: reservierte Breite (Beispielwert) und Platz in der Leiste je Wert; Fensterbreite steht in frame
      texts[#texts + 1] = { label = fontStringState(row.label), value = fontStringState(row.value),
        reserved = ns.WindowLayouts.ValueWidth(row.value), barSlot = barSlots[index] }
    end
  end
  for _, field in ipairs(elements.fields) do
    if method(field, "IsShown") then texts[#texts + 1] = fontStringState(field) end
  end
  local rows = {}
  for index, row in ipairs(model.rows) do rows[index] = row.key end
  return { layout = ns.TimerWindow.ActiveLayout(), setting = ns.db.windowLayout, rows = rows,
    order = ns.db.rowOrder, bigTime = ns.db.bigTime, frame = frameState(_G.LevelTimerFrame),
    renders = ns.TimerWindow.RenderCount(), texts = chunked(texts),
    outlined = { method(_G[ns.Theme.Font("small", true)], "GetFont") } }
end)






-- 430: Schlafsack-Timer (WoW Forever). Prüfung: Item in der Tasche, Zauber des Items, "Gut erholt" mit allen Feldern
-- (stapelt er über applications?), Zustand des Timers. Proben, solange ein Startsignal frisch ist oder der Timer
-- läuft: gewirkte Zauber (welcher ist der Schlafsack?) und jede Buff-Änderung samt Spell-IDs aller Buffs (hat das
-- Schlafen eine eigene Aura?). Das Emote selbst schreibt SleepTimer per ns.Debug ("sleep").
local function wellRestedInfo()
  local aura = ns.Auras.FindBySpellId(ns.SleepTimer.WELL_RESTED_SPELL_ID)
  if not aura then return aura end  -- false = keiner, nil = nicht lesbar
  return { name = aura.name, applications = aura.applications, charges = aura.charges,
    maxCharges = aura.maxCharges, duration = aura.duration, expirationTime = aura.expirationTime,
    remaining = ns.Auras.RemainingSeconds(aura), now = GetTime() }
end

local function buffSpellIds()
  local ids = {}
  ns.Auras.ForEachBuff(function(aura)
    ids[#ids + 1] = aura.spellId
  end)
  return table.concat(ids, ",")
end

check("430.sleep.state", function()
  local SleepTimer = ns.SleepTimer
  local state = SleepTimer.State()
  return {
    available = SleepTimer.IsAvailable(), setting = ns.db.sleepTimer, ownsBag = SleepTimer.OwnsBag(),
    bagCount = ns.BuffReminder.SleepingBagCount(), itemSpell = call("C_Item.GetItemSpell", SleepTimer.ITEM_ID),
    itemSpellId = SleepTimer.ItemSpellId(), wellRested = wellRestedInfo(), stacks = SleepTimer.Stacks(),
    performEmote = api("C_ChatInfo.PerformEmote") ~= nil, doEmote = api("DoEmote") ~= nil,
    jumpHook = api("JumpOrAscendStart") ~= nil, sitHook = api("SitStandOrDescendStart") ~= nil,
    moving = call("IsPlayerMoving"),
    timer = state and { phase = state.phase, signal = state.signal, stacks = state.stacks,
      duration = state.duration, elapsed = GetTime() - state.startedAt } or false,
    rolledOut = SleepTimer.RolledOut(),
    shown = ns.SleepDisplay.ShownKind(),
  }
end)

local sleepProbes = ns.NewEventGroup()
local sleepAuraVersion
sleepProbes.Add("UNIT_SPELLCAST_SUCCEEDED", "player", function(_, _, spellId)
  if not ns.SleepTimer.Probing() then return end
  write({ area = "event", event = "UNIT_SPELLCAST_SUCCEEDED", name = "430.sleep.cast",
    extra = { spellId = spellId, itemSpellId = ns.SleepTimer.ItemSpellId() } })
end)
sleepProbes.Add("UNIT_AURA", "player", function()
  if not ns.SleepTimer.Probing() then return end
  ns.Auras.Snapshot()
  local version = ns.Auras.Version()
  if version == sleepAuraVersion then return end
  sleepAuraVersion = version
  write({ area = "event", event = "UNIT_AURA", name = "430.sleep.auras",
    extra = { wellRested = wellRestedInfo(), buffs = buffSpellIds() } })
end)

if ns.SleepTimer.IsAvailable() then
  DebugLog.OnStateChanged(function(enabled) sleepProbes.SetActive(enabled) end)
end



-- 450: Level Time Post / Postal Light (Mail.lua)
check("450.mail", function()
  return {
    setting = ns.db.mailAssist,
    isOpening = ns.Mail and ns.Mail.IsOpening and ns.Mail.IsOpening() or false,
    openAllButtonShown = _G.LevelTimerMailOpenAllButton and _G.LevelTimerMailOpenAllButton:IsShown() or false,
    altPanelShown = ns.MailAltPanel and ns.MailAltPanel.IsShown() or false,
    -- LT565: nach dem Verlassen der Post ist MailFrame zu; SendMailFrame:IsShown() bleibt evtl. wahr, IsVisible nicht
    mailFrame = { shown = method(_G.MailFrame, "IsShown"), visible = method(_G.MailFrame, "IsVisible") },
    sendMailFrame = { shown = method(_G.SendMailFrame, "IsShown"), visible = method(_G.SendMailFrame, "IsVisible") },
    -- 480: UnitName-Rückgaben und gespeicherter Nachname (WoW Forever: Vor- und Nachname)
    unitName = { UnitName("player") },
    surname = ns.character and ns.character.surname,
    -- Twinks, die das Seitenfenster "An Twink senden" listet (ohne Sichtprüfung am Briefkasten)
    altRecipients = (function()
      local names = {}
      for _, alt in ipairs(ns.Mail and ns.Mail.GetKnownAlts() or {}) do names[#names + 1] = alt.name end
      return names
    end)(),
  }
end)


-- Bleibt die GUID nach Fraktionswechsel/Charakter-Umzug gleich? Sonst hält Database.lua den Charakter für neu
-- erstellt und seine Daten beginnen neu (Prüfung nach so einem Wechsel)
check("character.guid", function()
  local guid = UnitGUID("player")
  if ns.IsSecret(guid) then guid = "<secret>" end
  local stored = ns.character and ns.character.guid
  return { current = guid, stored = stored, same = stored == guid }
end)

-- 452: Liefert das Kampflog eigene Schläge (SWING_*)? Sonst nutzt der Schwungbalken den Ersatztakt ab Kampfbeginn
check("452.swing.combatlog", function()
  local status = ns.SwingTimer.Status()
  local mainSpeed, offSpeed  -- "A and f()" liefert nur den ersten Rückgabewert
  if UnitAttackSpeed then mainSpeed, offSpeed = UnitAttackSpeed("player") end
  local rangedSpeed = UnitRangedDamage and UnitRangedDamage("player")
  local function shown(value) return ns.IsSecret(value) and "<secret>" or value end
  return { available = ns.SwingTimer.IsAvailable(), enabled = ns.db.swingTimer,
    combatLogApi = ns.Client.CombatLogEventInfo ~= nil, swingSource = status.swingSource,
    autoAttacking = status.autoAttacking, mainSpeed = shown(mainSpeed), offSpeed = shown(offSpeed),
    rangedSpeed = shown(rangedSpeed) }
end)

-- LT-267: Kampflog-Abruf in WoW Forever 1.60.1 laut Doku weg (forever CombatLogDocumentation.lua); feuert
-- COMBAT_LOG_EVENT_UNFILTERED trotzdem, ist das Kampflog gesperrt, und welche Quelle nutzt jede Funktion?
-- Ohne Abruf ist schon das Anmelden des Events verboten (Forever: ADDON_ACTION_FORBIDDEN, BugGrabber 2026-11-16).
local combatLogEvents = { count = ns.Client.CombatLogEventInfo and 0 or "forbidden" }
if ns.Client.CombatLogEventInfo then
  X.On("COMBAT_LOG_EVENT_UNFILTERED", function() combatLogEvents.count = combatLogEvents.count + 1 end)
end
-- PLAYER_SWING selbst zählen: der Schwungtimer meldet seine Quelle nur, wenn seine Einstellung an ist
local playerSwings = { count = 0 }
if C_SwingTimer then X.On("PLAYER_SWING", function() playerSwings.count = playerSwings.count + 1 end) end
check("LT267.combatlog.api", function()
  local restricted
  if C_CombatLog and C_CombatLog.IsCombatLogRestricted then
    local ok, value = pcall(C_CombatLog.IsCombatLogRestricted)
    restricted = not ok and "error" or ns.IsSecret(value) and "<secret>" or value
  end
  return { cCombatLogGetCurrentEventInfo = (C_CombatLog and C_CombatLog.GetCurrentEventInfo) ~= nil,
    globalCombatLogGetCurrentEventInfo = CombatLogGetCurrentEventInfo ~= nil, restricted = restricted,
    cleuEvents = combatLogEvents.count,
    deathCause = ns.Client.CombatLogEventInfo and "combatlog" or ns.DeathRecap.IsAvailable() and "deathrecap" or "none",
    bossDeaths = ns.InstanceBosses.DeathSource(),
    swing = ns.SwingTimer.Status().swingSource or (C_SwingTimer and "player_swing pending" or "fallback"),
    playerSwingEvents = C_SwingTimer and playerSwings.count or nil, swingTimerOn = ns.db.swingTimer,
    extractorSpells = X.CombatSpells.Status().api }
end)



-- 488: Reagenzien (Reagents.lua): Name und Bestand je Item der eigenen Klasse und welche Zauber bekannt sind
-- (stimmen die Classic-IDs in WoW Forever?)
check("488.reagents", function()
  local items = {}
  for _, need in ipairs(ns.Reagents.CLASSES[select(2, UnitClass("player"))] or {}) do
    for _, option in ipairs(need) do
      local known = {}
      for _, spell in ipairs(option.spells) do known[#known + 1] = call("IsPlayerSpell", spell) end
      table.insert(items, { item = option.item, name = ns.Items.GetName(option.item),
        count = call("C_Item.GetItemCount", option.item), known = known })
    end
  end
  return { setting = ns.db.warnReagents, available = ns.Reagents.IsAvailable(), items = items,
    low = ns.Reagents.LowText() }
end)

---------------------------------------------------------------------------
-- Prüfungen einzelner Module (lagen früher in den Modulen selbst; lesen nur deren öffentliche Funktionen)
---------------------------------------------------------------------------
local readable = ns.Readable

-- Erster Rückgabewert von api(path)(...), geschützt; Fehler, geheime oder fehlende Werte = nil
local function read(path, ...)
  local fn = api(path)
  if type(fn) ~= "function" then return nil end
  local ok, value = pcall(fn, ...)
  return ok and readable(value) or nil
end

local function readXY(vector)
  if type(vector) ~= "table" or ns.IsSecret(vector) or not vector.GetXY then return nil end
  local x, y = vector:GetXY()
  return readable(x), readable(y)
end

-- /lt debug check (als Geist): Karte, Positionen, Blickrichtung und Ergebnis des Leichenpfeils
check("deaths.corpseArrow", function()
  local CorpseArrow = ns.CorpseArrow
  local mapID = read("C_Map.GetBestMapForUnit", "player")
  local info = { ghost = CorpseArrow.IsGhost(), mapID = mapID,
    hasWorldPos = api("C_Map.GetWorldPosFromMapPos") ~= nil, hasFacing = GetPlayerFacing ~= nil }
  if type(mapID) == "number" and api("C_DeathInfo.GetCorpseMapPosition") then
    info.corpseX, info.corpseY = readXY(C_DeathInfo.GetCorpseMapPosition(mapID))
    info.world = { ns.MapCoords.MapToWorld(mapID, info.corpseX or 0, info.corpseY or 0) }
  end
  info.facing = GetPlayerFacing and readable(GetPlayerFacing())
  info.rotation, info.distance = CorpseArrow.Direction()
  return info
end)

-- /lt debug check: welche Items und Zauber der Notfall-Liste der Client kennt (Namen in der Client-Sprache)
check("emergency.actions", function()
  local items, spells = {}, {}
  for _, itemId in ipairs(ns.Emergency.ITEMS) do
    items[#items + 1] = { id = itemId, name = read("C_Item.GetItemInfo", itemId) }
  end
  for _, spellId in ipairs(ns.Emergency.SPELLS) do
    spells[#spells + 1] = { id = spellId, name = read("C_Spell.GetSpellName", spellId) or read("GetSpellInfo", spellId) }
  end
  return { items = items, spells = spells }
end)

-- /lt debug check (vor einem Erz, Kraut oder einer Leiche stehen): was der Client über das Ziel verrät, roh
-- (Datei-ID, Pfad oder Atlas des Zeigers sind nicht dokumentiert) und eingeordnet; dazu die beteiligten CVars
check("lootSparkles.target", function()
  local LootTarget = ns.LootTarget
  local unit = LootTarget.UNIT
  local info = { available = LootTarget.IsAvailable(), cvars = {} }
  info.style = ns.LootSparkle and ns.LootSparkle.CurrentStyle and ns.LootSparkle.CurrentStyle() or nil
  for _, name in ipairs({ "SoftTargetInteract", "SoftTargetIconGameObject", "SoftTargetInteractRange",
    "SoftTargetInteractArc", "SoftTargetInteractOnlyInRange", "SoftTargetNameplateInteract",
    "outlineModeShowLootEffectWhenDisabled", "graphicsOutlineMode" }) do
    info.cvars[name] = ns.CVars.Get(name) or "<missing>"
  end
  if not info.available then return info end
  info.exists, info.isObject = read("UnitExists", unit), read("UnitIsGameObject", unit)
  info.name, info.dead = read("UnitName", unit), read("UnitIsDead", unit)
  info.inRange = read("UnitIsInInteractRange", unit)
  info.related = read("C_QuestLog.UnitIsRelatedToActiveQuest", unit)
  info.cursorKind, info.cursorBlocked, info.cursorTexture, info.cursorAtlas = LootTarget.ReadCursor(unit)
  info.kind, info.blocked = LootTarget.Classify(unit)
  info.plate = read("C_NamePlate.GetNamePlateForUnit", unit) ~= nil
  return info
end)

-- /lt debug check (als Kürschner vor einer leergeplünderten, häutbaren Leiche): zeigt der Tooltip des
-- Interaktionsziels die Kürschner-Zeile, was meldet CanLootUnit danach, ist Kürschnern erkannt?
check("479.lootSparkles.skinning", function()
  local LootTarget = ns.LootTarget
  local unit = LootTarget.UNIT
  local info = { dead = read("UnitIsDead", unit), name = read("UnitName", unit),
    lines = LootTarget.TooltipTexts(unit), skinningTrained = LootTarget.IsGatheringTrained(LootTarget.SKIN),
    skinnableText = UNIT_SKINNABLE_LEATHER }
  local guid = read("UnitGUID", unit)
  if guid and type(CanLootUnit) == "function" then
    local ok, hasLoot, canLoot = pcall(CanLootUnit, guid)
    info.hasLoot, info.canLoot = ok and readable(hasLoot), ok and readable(canLoot)
  end
  info.kind = LootTarget.Classify(unit)
  return info
end)

-- 493: Woran erkennt man beim Betreten den Flügel (Scharlachrotes Kloster, Düsterbruch: gleicher Name, gleiche Karten-ID)?
-- uiMapID und Zonentexte je Flügel; Rückfall wären Trash-Namen je Flügel: sind Namen von Namensplaketten und Ziel in
-- Forever-Instanzen lesbar (secret = nein)? Je Flügel direkt nach dem Betreten mit Gegnern in Sicht prüfen
-- LT-580: entrance = Eingang beim letzten Blick draußen ({ mapID, wing }), wing = Flügel-Hinweis des Laufs
check("493.instances.wing", function()
  local function visible(value) return ns.IsSecret(value) and "secret" or value end
  local function callVisible(fn, ...) return fn and visible(fn(...)) end
  local function nameOf(unit)
    local exists = UnitExists(unit)
    if ns.IsSecret(exists) or not exists then return nil end
    return visible(UnitName(unit))
  end
  local plates = {}
  for unit in pairs(ns.NamePlates.Active()) do plates[#plates + 1] = nameOf(unit) end
  local _, _, difficultyID, _, _, _, _, mapID = GetInstanceInfo()
  local run = ns.Instances.GetCurrentRun()
  return {
    entrance = ns.InstanceWings and ns.InstanceWings.State().entrance, wing = run and run.wing,
    plates = plates, target = nameOf("target"), mouseover = nameOf("mouseover"),
    instance = ns.InstanceCopy.GetInsideName(), mapID = visible(mapID),
    difficultyID = visible(difficultyID),
    uiMapID = C_Map and callVisible(C_Map.GetBestMapForUnit, "player"),
    zone = callVisible(GetRealZoneText), subZone = callVisible(GetSubZoneText), minimapZone = callVisible(GetMinimapZoneText),
  }
end)


-- /lt debug check (vor einem Questgegner mit Ziel): rohe Tooltipzeilen (Typ, Text, completed) und die Deutung
check("quests.unitTooltip", function()
  local QuestTooltip = ns.QuestTooltip
  local unit = "target"
  local info = { hasTooltipInfo = QuestTooltip.HasTooltipInfo(), name = readable(UnitName(unit)), lines = {} }
  if info.hasTooltipInfo then
    local ok, data = pcall(C_TooltipInfo.GetUnit, unit)
    if ok and type(data) == "table" and type(data.lines) == "table" then
      for _, line in ipairs(data.lines) do
        table.insert(info.lines, { type = readable(line.type), text = readable(line.leftText),
          completed = readable(line.completed) })
      end
    end
  end
  QuestTooltip.Forget()
  info.parsed = QuestTooltip.Objectives(unit)
  info.progress = QuestTooltip.ProgressText(unit)
  return info
end)

-- /lt debug check: wie viele Quests, Ziele und Namen gelernt sind und was gerade offen ist
check("quests.learned", function()
  local quests, objectives, names = 0, 0, 0
  for _, learned in pairs(LevelTimerStatsDB and LevelTimerStatsDB.questMobs or {}) do
    quests = quests + 1
    for _, data in pairs(learned) do
      objectives = objectives + 1
      for _ in pairs(data.mobs) do names = names + 1 end
    end
  end
  return { quests = quests, objectives = objectives, mobNames = names, openMobs = ns.QuestMobs.OpenMobNames(),
    pending = ns.QuestMobs.PendingCount(),
    related = C_QuestLog ~= nil and C_QuestLog.UnitIsRelatedToActiveQuest ~= nil }
end)


-- Gewählte Buffs bei eingeklappter Buffleiste (Roadmap 500): Einklapp-Zustand je Client, passende Buffs mit
-- Ladungen und Restzeit, und ob Blizzards Cooldown-Manager in diesem Client verfügbar ist
check("500.collapsedBuffs", function()
  local CollapsedBuffs = ns.CollapsedBuffs
  local buffFrame = type(BuffFrame) == "table" and BuffFrame or nil
  local button = buffFrame and buffFrame.CollapseAndExpandButton
  local matches = {}
  local aurasReadable = ns.Auras.ForEachBuff(function(aura)
    if CollapsedBuffs.Matches(aura) then
      table.insert(matches, { name = readable(aura.name), spellId = readable(aura.spellId),
        applications = readable(aura.applications), remaining = ns.Auras.RemainingSeconds(aura) })
    end
  end)
  return {
    setting = ns.db.collapsedBuffs, list = ns.db.collapsedBuffsList, collapsed = CollapsedBuffs.IsBarCollapsed(),
    hasIsExpanded = buffFrame ~= nil and buffFrame.IsExpanded ~= nil,
    buttonEnabled = button and safe(button.IsEnabled, button) or false,
    consolidateBuffs = ns.CVars.Get("consolidateBuffs") or "<missing>",
    cooldownViewer = call("C_CooldownViewer.IsCooldownViewerAvailable"),
    aurasReadable = aurasReadable == true, matches = matches, shown = CollapsedBuffs.ShownCount(),
    -- LT-349 im Kampf: gibt Blizzard die Schilde einzeln frei? (true/false = lesbar, nil = geheim)
    restricted = ns.Auras.Restricted(), bySpellId = (function()
      local result = {}
      for _, spellId in ipairs({ 324, 408510, 52127, 974 }) do
        local aura = ns.Auras.PlayerAuraBySpellId(spellId)
        result[tostring(spellId)] = aura == nil and "secret" or (aura and "active" or "none")
      end
      return result
    end)(),
  }
end)

-- LT-10/LT-11 (/lt debug check, Maus über einem Dungeon-Gegner, in und außerhalb von Instanzen): ist die GUID lesbar
-- (sonst keine Mechanik-Zeilen), welche NPC-ID, wie viele Mechaniken kennt der Datensatz?
check("LT10.mechanics.mouseover", function()
  local unit = "mouseover"
  local guid = api("UnitGUID") and UnitGUID(unit)
  local npcID = ns.MechanicTips.NpcOf(unit)
  local mechanics = ns.MechanicTips.ForNpc(npcID)
  local _, instanceType = GetInstanceInfo()
  return { exists = read("UnitExists", unit), name = read("UnitName", unit), guidSecret = ns.IsSecret(guid),
    npcID = npcID, mechanics = mechanics and #mechanics or 0, available = ns.MechanicTips.IsAvailable(),
    instanceType = readable(instanceType) }
end)

-- LT-808 (/lt debug check mit der Maus über einem Gegner im Dungeon, außerhalb des Kampfs): Name und GUID sind dort
-- geheim. Ist wenigstens der Text, den Blizzard in den Tooltip schreibt, lesbar (erste Zeile GameTooltipTextLeft1
-- oder C_TooltipInfo.GetUnit)? Dann könnte der Kill-Zähler den Namen von dort nehmen.
check("LT808.tooltip.text", function()
  local unit = "mouseover"
  local line = _G.GameTooltipTextLeft1
  local text = line and method(line, "GetText")
  local data = read("C_TooltipInfo.GetUnit", unit)
  local first = type(data) == "table" and type(data.lines) == "table" and data.lines[1]
  local _, instanceType = GetInstanceInfo()
  return { exists = read("UnitExists", unit), nameSecret = ns.IsSecret(api("UnitName") and UnitName(unit)),
    guidSecret = ns.IsSecret(api("UnitGUID") and UnitGUID(unit)), tooltipShown = GameTooltip:IsShown(),
    lineText = plain(text), infoAvailable = api("C_TooltipInfo.GetUnit") ~= nil,
    infoText = first and plain(first.leftText) or "nil", inCombat = read("InCombatLockdown"),
    instanceType = readable(instanceType) }
end)

-- LT-808 Probe (läuft mit /lt debug log von selbst): bei jedem Gegner-Tooltip in einer Instanz, ob Name, GUID, erste
-- Tooltip-Zeile und C_TooltipInfo-Zeile lesbar sind. Je Kombination (Instanzart, Kampf, Lesbarkeit) einmal je Sitzung,
-- damit das Log nicht bei jedem Mausüberfahren wächst.
local tooltipTextSeen = {}
local function probeTooltipText()
  if not DebugLog.IsEnabled() or not GameTooltip:IsShown() then return end
  local unit = "mouseover"
  local isPlayer = api("UnitIsPlayer") and UnitIsPlayer(unit)
  if ns.IsSecret(isPlayer) or isPlayer or not read("UnitExists", unit) then return end
  local inInstance, instanceType = IsInInstance()
  if not readable(inInstance) then return end
  local line = _G.GameTooltipTextLeft1
  local text = line and method(line, "GetText")
  local data = read("C_TooltipInfo.GetUnit", unit)
  local first = type(data) == "table" and type(data.lines) == "table" and data.lines[1]
  local result = { instanceType = readable(instanceType), inCombat = read("InCombatLockdown") == true,
    nameSecret = ns.IsSecret(UnitName(unit)), guidSecret = ns.IsSecret(UnitGUID(unit)),
    lineSecret = ns.IsSecret(text), infoSecret = first and ns.IsSecret(first.leftText) or "none" }
  local key = DebugLog.Encode(result)
  if tooltipTextSeen[key] then return end
  tooltipTextSeen[key] = true
  -- lesbarer Text gehört mit ins Log: daran sieht man, ob es wirklich der Name ist
  result.lineText, result.infoText = plain(text), first and plain(first.leftText) or "nil"
  write({ area = "event", event = "LT808.tooltip.text", extra = result })
end
ns.RegisterEvent("UPDATE_MOUSEOVER_UNIT", function() C_Timer.After(0, probeTooltipText) end)

-- LT-52 (/lt debug check nach ein paar Kämpfen in einem Dungeon): sind die Quell-GUIDs im Kampflog lesbar
-- (npcSources > 0) oder geheim (secretGuids), liefert es Zauber-IDs (nameKeys = Zauber ohne ID)?
-- Ohne Kampflog (Forever, unitCasts = true, LT-278) zählt es UNIT_SPELLCAST_* von Ziel/Namensplakette/Boss.
check("LT52.combatlog.guid", function()
  local result = X.CombatSpells.Status()
  result.forever = ns.Client.IsForever()
  result.lastGuid = plain(result.lastGuid)
  return result
end)

-- LT-708 (/lt debug check nach einem Bosskampf oder Schlachtfeld): läuft der Mitschnitt (Collect/Boss*.lua, SavedVariable
-- LevelTimerBossLog)? Versuche und Zeilen, laufender Versuch mit Zeilen je Art (counts) und was im Kampf geheim war
-- (secrets, z.B. castSpell, auraUpdate, health, timeline, chat); api = welche Quellen der Client hat
check("LT708.raid.capture", function()
  local status = X.BossLog and X.BossLog.Status() or {}
  status.api = { combatLog = X.GET_COMBAT_EVENT ~= nil, timeline = C_EncounterTimeline ~= nil,
    castingInfo = UnitCastingInfo ~= nil }
  return status
end)

-- LT-708, Fragen aus docs/research/bossmod-datasources.md 4.3 (nach einem Bosskampf; Zählerstände aus dem Mitschnitt,
-- Schalter live). snap() = Feldsatz der Zeile "snapshot" (Collect/BossSnapshot.lua), counts/secrets = laufender Versuch.
local function bossLogStatus() return X.BossLog and X.BossLog.Status() or { counts = {}, secrets = {} } end

local function bossLogSnap(...)
  local fields, snap = X.BossLog and X.BossLog.SnapshotFields("check") or {}, {}
  for _, key in ipairs({ ... }) do snap[key] = fields[key] end
  return snap
end

-- Füllt Forever die Bossleiste und Boss-Warnungen? Erwartung: Schalter false, timeline/warning 0
check("LT708.raid.timelineLive", function()
  local status = bossLogStatus()
  local result = bossLogSnap("timelineAvailable", "timelineEnabled", "warningsAvailable", "warningsEnabled", "showTimeline",
    "timelineEvents", "timelineHasEvents", "timelineEventValid", "warningEventValid")
  result.timelineLines, result.warningLines = status.counts.timeline or 0, status.counts.warning or 0
  return result
end)

-- Welche Addon-Beschränkungen gelten gerade (vor dem Pull, im Trash, im Encounter) und wie oft wechselten sie
check("LT708.raid.restrictions", function()
  local result = bossLogSnap("restrictions", "chatLockdown", "combatLogRestricted")
  result.changes = bossLogStatus().counts.restriction or 0
  return result
end)

-- Einheit lesbar? Jeder Wert "secret", "none" oder der Wert (Kürzel: boss1, target, focus, mouseover)
local function identityOf(unit)
  local function value(fn, ...)
    local ok, result = pcall(fn, ...)
    if not ok then return "error" end
    if ns.IsSecret(result) then return "secret" end
    return result == nil and "none" or result
  end
  if not UnitExists(unit) then return "absent" end
  local info = { guid = value(UnitGUID, unit), level = value(UnitLevel, unit), class = value(UnitClassification, unit),
    canAttack = value(UnitCanAttack, "player", unit) }
  if UnitCastingInfo then
    local ok, name, _, _, startMs = pcall(UnitCastingInfo, unit)
    info.casting = not ok and "error" or ns.IsSecret(name) and "secret" or name and "yes" or "no"
    info.castStart = ok and (ns.IsSecret(startMs) and "secret" or startMs ~= nil) or nil
  end
  if info.guid ~= "secret" and type(info.guid) == "string" then info.guid = "readable" end
  return info
end

-- Boss-Zauber im Kampf: Kürzel, Zauber-ID, castGUID, GUID, Zeiten lesbar? Außerhalb des Kampfs gegen den Boss im Ziel
-- aufrufen und im Kampf wiederholen; Erwartung auf Forever im Kampf: guid secret, level/class/canAttack lesbar
check("LT708.raid.castIdentity", function()
  local status = bossLogStatus()
  return { boss1 = identityOf("boss1"), target = identityOf("target"), focus = identityOf("focus"),
    mouseover = identityOf("mouseover"), casts = status.counts.cast or 0, castSpellSecret = status.secrets.castSpell or 0,
    castDurationSecret = status.secrets.castDuration or 0, castGuidSecret = status.secrets.castGuid or 0,
    levelSecret = status.secrets.unitLevel or 0, classSecret = status.secrets.unitClass or 0,
    hostileSecret = status.secrets.unitHostile or 0 }
end)

-- Erkennung wie die Fojji-Packs (castBarID, Wiederholungen, Kick-Daten): nach einem Bosskampf oder Trash mit Kicks aufrufen.
-- Erwartung: bar > 0 (castBarID im Kampf lesbar), aliasBar > 0 (gleicher castBarID über Ziel und Plakette),
-- interruptible > 0, kickFlags > 0 (UNIT_SPELLCAST_(NOT_)INTERRUPTIBLE feuern für NPCs), kicked > 0 nach eigenem Kick;
-- aim/aimed > 0 (UnitSpellTargetName auf NPCs abfragbar), auraTick > 0 bei Boss-Debuffs, auraEnd > 0 nach dem Kampf
-- (auraAfterCombatSecret = 0, sonst sind Auren nach AFTER_COMBAT_DELAY noch geheim), model > 0 beim Dornenrat, poll ohne Ziel
check("LT708.raid.castDetect", function()
  local result = { casts = 0, bar = 0, aliasBar = 0, replay = 0, interruptible = 0, kicked = 0, kickFlags = 0, power = 0,
    aimed = 0, poll = 0 }
  local KINDS = { aim = true, model = true, auraTick = true, auraEnd = true }
  for kind in pairs(KINDS) do result[kind] = 0 end
  for _, line in ipairs(X.BossLog and X.BossLog.Lines() or {}) do
    if type(line) == "string" and line:find('"k":"cast"', 1, true) then
      result.casts = result.casts + 1
      local hasBar = line:find('"bar":', 1, true) ~= nil
      if hasBar then result.bar = result.bar + 1 end
      if hasBar and line:find('"alias":', 1, true) then result.aliasBar = result.aliasBar + 1 end
      if line:find('"replay":true', 1, true) then result.replay = result.replay + 1 end
      if line:find('"interruptible":', 1, true) then result.interruptible = result.interruptible + 1 end
      if line:find('"kicked":true', 1, true) then result.kicked = result.kicked + 1 end
      if line:find('kickable"', 1, true) then result.kickFlags = result.kickFlags + 1 end
      if line:find('"power":', 1, true) then result.power = result.power + 1 end
      if line:find('"aimed":true', 1, true) then result.aimed = result.aimed + 1 end
      if line:find('"ev":"poll"', 1, true) then result.poll = result.poll + 1 end
    elseif type(line) == "string" then
      local kind = line:match('"k":"(%a+)"')
      if KINDS[kind] then result[kind] = result[kind] + 1 end
    end
  end
  local status = bossLogStatus()
  result.interruptibleSecret = status.secrets.castInterruptible or 0
  result.auraAfterCombatSecret = status.counts.auraAfterCombatSecret or 0
  return result
end)

-- Gibt es boss1-5 bei ENCOUNTER_START, und feuern engage/targetable? Erwartung laut DBM: nein
check("LT708.raid.bossUnits", function()
  local status = bossLogStatus()
  local result = bossLogSnap("bossUnits", "bossIdentitySecret", "bossCastSecret")
  result.engage, result.targetable = status.counts.engage or 0, status.counts.targetable or 0
  return result
end)

-- RAID_BOSS_EMOTE lesbar (kein Secret-Flag), während CHAT_MSG_RAID_BOSS_EMOTE geheim ist? chat = Zeilen, chatSecret = Texte
check("LT708.raid.bossEmote", function()
  local status = bossLogStatus()
  return { chat = status.counts.chat or 0, chatSecret = status.secrets.chat or 0 }
end)

-- Feuert UNIT_TARGET für Boss-Kürzel während des Wirkens? Ist boss1target lesbar, der Vergleich mit dem Spieler geheim?
check("LT708.raid.targetSwap", function()
  local result = { targetLines = bossLogStatus().counts.target or 0,
    victimSecret = bossLogStatus().secrets.targetVictim or 0, existsSecret = bossLogStatus().secrets.targetExists or 0 }
  if UnitExists("boss1") then
    local ok, same = pcall(UnitIsUnit, "boss1target", "player")
    result.boss1targetExists = readable(UnitExists("boss1target"))
    result.isPlayer = not ok and "error" or ns.IsSecret(same) and "secret" or same
  end
  return result
end)

-- Aura-Töne für Boss-Debuffs: gibt es C_UnitAuras.AddAuraSound, und lässt sich ohne Beschränkung registrieren (restrictions)?
-- Ob der Ton im Encounter spielt, ist nur im Raid hörbar (Todo-Schritt LT-708)
check("LT708.raid.auraSound", function()
  local result = bossLogSnap("restrictions", "aurasSecret")
  result.addAuraSound = C_UnitAuras ~= nil and type(C_UnitAuras.AddAuraSound) == "function"
  result.auraLines = bossLogStatus().counts.aura or 0
  result.auraUpdateSecret = bossLogStatus().secrets.auraUpdate or 0
  return result
end)

-- LT-279 (/lt debug check nach ein paar Kills in Forever): feuert PARTY_KILL, ist die GUID lesbar (secretGuids),
-- wie oft fehlt der Name (unnamed), kommt UNIT_DIED an? active = false: Client hat Kampflog, Zählung läuft dort anders.
check("LT279.kills.events", function() return X.Units.KillStatus() end)

-- LT-259/LT-260 (/lt debug check mit fokussierter Quest, draußen und in einer Instanz): Fokus, Kontextmenü-API,
-- Blickrichtung und Ergebnis des Questpfeils (rotation/distance nil = kein Pfeil)
check("LT259.questArrow.state", function()
  local info = { focus = ns.QuestFocus.Get(), hasModifyMenu = Menu ~= nil and Menu.ModifyMenu ~= nil,
    hasEraLogClick = QuestLogTitleButton_OnClick ~= nil, mapID = ns.MapDirection.PlayerMap(),
    facing = GetPlayerFacing and readable(GetPlayerFacing()) }
  info.rotation, info.distance = ns.QuestArrow.Direction()
  return info
end)

-- LT-254 (/lt debug check, am besten mit einem Charakter, der eine Reihe begonnen hat): kennt der Client die Quests
-- der Schlüssel- und Einstimmungsreihen (unknown = ohne Titel aus C_QuestLog.GetTitleForQuestID, nur Forever/Retail),
-- und stimmt der erkannte Stand (done)?
check("LT254.attunements", function()
  local result, titleOf = { forever = ns.Client.IsForever() }, C_QuestLog and C_QuestLog.GetTitleForQuestID
  for _, mapID in ipairs({ 229, 230, 289 }) do
    for _, attunement in ipairs(ns.Attunements.At(mapID)) do
      local unknown = {}
      for _, step in ipairs(attunement.steps) do
        if titleOf and not readable(titleOf(step.questID)) then unknown[#unknown + 1] = step.questID end
      end
      result[tostring(attunement.mapID)] = { steps = #attunement.steps, done = attunement.done,
        unknown = table.concat(unknown, ",") }
    end
  end
  return result
end)

-- LT-285 (/lt debug check, einmal nach einem Kampf außer Kampf): C_DamageMeter als Quelle für Gegner-Zauber (DamageTaken)
-- und Todesursache (Deaths), LT-286. Fehlende API = "absent"; geheime Werte werden als "secret" gemeldet.
local DAMAGE_METER_SAMPLE = 3   -- so viele Quellen/Zauber je Sitzung vollständig

-- Feld einer Tabelle als lesbarer Wert, "secret" oder "none"
local function fieldOrSecret(tbl, key)
  if type(tbl) ~= "table" then return "none" end
  local value = tbl[key]
  if ns.IsSecret(value) then return "secret" end
  return value == nil and "none" or value
end

local function damageMeterSession(fn, ...)
  local ok, value = pcall(fn, ...)
  if not ok then return nil, "error" end
  if ns.IsSecret(value) then return nil, "secret" end
  return type(value) == "table" and value or nil, value == nil and "nil" or "ok"
end

-- Die ersten Quellen einer DamageTaken-/Deaths-Sitzung: Feldwerte (oder "secret") und Zauberanzahl
local function damageMeterSources(sessionID, meterType, withSpells)
  local session, state = damageMeterSession(C_DamageMeter.GetCombatSessionFromID, sessionID, meterType)
  local out = { state = state }
  local sources = session and session.combatSources
  if type(sources) ~= "table" or ns.IsSecret(sources) then return out end
  out.sources = #sources
  out.sample = {}
  for index = 1, math.min(#sources, DAMAGE_METER_SAMPLE) do
    local source = sources[index]
    local entry = { name = fieldOrSecret(source, "name"), sourceGUID = fieldOrSecret(source, "sourceGUID"),
      sourceCreatureID = fieldOrSecret(source, "sourceCreatureID"), deathRecapID = fieldOrSecret(source, "deathRecapID"),
      deathTimeSeconds = fieldOrSecret(source, "deathTimeSeconds") }
    if withSpells and type(source) == "table" then
      local detail = damageMeterSession(C_DamageMeter.GetCombatSessionSourceFromID, sessionID, meterType,
        readable(source.sourceGUID), readable(source.sourceCreatureID))
      local spells = detail and detail.combatSpells
      if type(spells) == "table" and not ns.IsSecret(spells) then
        entry.spells = #spells
        entry.spell1 = spells[1] and { spellID = fieldOrSecret(spells[1], "spellID"),
          creatureName = fieldOrSecret(spells[1], "creatureName"), isDeadly = fieldOrSecret(spells[1], "isDeadly"),
          overkillAmount = fieldOrSecret(spells[1], "overkillAmount") } or "none"
      else entry.spells = "none" end
    end
    out.sample[index] = entry
  end
  return out
end

check("LT285.damageMeter.api", function()
  if type(C_DamageMeter) ~= "table" then return { api = "absent" } end
  local result = { inCombat = read("InCombatLockdown") and true or false,
    cvar = read("GetCVar", "damageMeterEnabled") or "none", collector = X.DamageMeter.Status() }
  if type(C_DamageMeter.IsDamageMeterAvailable) == "function" then
    local ok, available, reason = pcall(C_DamageMeter.IsDamageMeterAvailable)
    result.available = not ok and "error" or plain(available)
    result.failureReason = ok and plain(reason) or nil
  else result.available = "absent" end
  if type(C_DamageMeter.GetAvailableCombatSessions) ~= "function" then
    result.sessions = "absent"
    return result
  end
  local sessions = damageMeterSession(C_DamageMeter.GetAvailableCombatSessions)
  result.sessions = {}
  for _, session in ipairs(sessions or {}) do
    table.insert(result.sessions, { id = fieldOrSecret(session, "sessionID"), name = fieldOrSecret(session, "name"),
      duration = fieldOrSecret(session, "durationSeconds") })
  end
  local last = sessions and sessions[#sessions]
  local sessionID = last and readable(last.sessionID)
  if not sessionID or type(C_DamageMeter.GetCombatSessionFromID) ~= "function" then return result end
  local types = Enum and Enum.DamageMeterType
  if not types then result.types = "absent" return result end
  result.checkedSession = sessionID
  result.damageTaken = damageMeterSources(sessionID, types.DamageTaken,
    type(C_DamageMeter.GetCombatSessionSourceFromID) == "function")
  result.deaths = damageMeterSources(sessionID, types.Deaths, false)
  return result
end)

---------------------------------------------------------------------------
-- LT-72/LT-352 Gruppensuche (WoW Forever): welche Gruppensuche hat der Client, welche Felder liefert C_LFGList wirklich?
-- Sammelt nebenbei: bei jedem Suchergebnis (Event lfg.results) und beim Überfahren einer Gruppe (lfg.hover) alle
-- Felder der Gruppe und ihrer Mitglieder (Rollen, Klassen für die Filter von LT-352).
---------------------------------------------------------------------------
local LFG_SAMPLE_RESULTS = 3   -- so viele Gruppen je Suchergebnis vollständig
local LFG_SAMPLE_MEMBERS = 5   -- so viele Mitglieder je Gruppe vollständig
local LFG_UI = { "LFGListUtil_SetSearchEntryTooltip", "LFGBrowseSearchEntryTooltip_UpdateAndShow",
  "LFGListFrame", "LFGBrowseFrame", "LFGParentFrame", "PVEFrame", "GroupFinderFrame", "LFGBrowseSearchEntryTooltip" }

-- Alle lesbaren Felder einer Tabelle; Untertabellen nur als Feldliste, geheime Werte als "secret"
local function fieldsOf(value)
  if type(value) ~= "table" then return value end
  if ns.IsSecret(value) then return "secret" end
  local fields = {}
  for key, field in pairs(value) do
    if ns.IsSecret(field) then fields[tostring(key)] = "secret"
    elseif type(field) == "table" then
      local keys = {}
      for subKey, subField in pairs(field) do keys[#keys + 1] = tostring(subKey) .. "=" .. plain(subField) end
      table.sort(keys)
      fields[tostring(key)] = table.concat(keys, ","):sub(1, 200)
    else fields[tostring(key)] = field end
  end
  return fields
end

local function lfgResult(resultID)
  if resultID == nil or ns.IsSecret(resultID) then return { resultID = "secret" } end
  local info = call("C_LFGList.GetSearchResultInfo", resultID)
  local entry = { resultID = resultID, info = fieldsOf(info), leader = fieldsOf(call("C_LFGList.GetSearchResultLeaderInfo", resultID)),
    memberCounts = fieldsOf(call("C_LFGList.GetSearchResultMemberCounts", resultID)),
    encounters = fieldsOf(call("C_LFGList.GetSearchResultEncounterInfo", resultID)),
    friends = fieldsOf(call("C_LFGList.GetSearchResultFriends", resultID)), members = {} }
  local count = type(info) == "table" and not ns.IsSecret(info) and readable(info.numMembers) or 0
  for index = 1, math.min(count, LFG_SAMPLE_MEMBERS) do
    entry.members[index] = fieldsOf(call("C_LFGList.GetSearchResultPlayerInfo", resultID, index))
  end
  return entry
end

-- GetSearchResults() -> totalResultsFound, results; call packt beide Rückgaben in eine Liste
local function lfgResultIDs()
  local packed = call("C_LFGList.GetSearchResults")
  local results = type(packed) == "table" and packed[2]
  return type(results) == "table" and not ns.IsSecret(results) and results or {}
end


ns.RegisterEvent("LFG_LIST_SEARCH_RESULTS_RECEIVED", function()
  if not DebugLog.IsEnabled() then return end
  local ids, sample = lfgResultIDs(), {}
  for index = 1, math.min(#ids, LFG_SAMPLE_RESULTS) do sample[index] = safe(lfgResult, ids[index]) end
  write({ area = "event", event = "lfg.results", extra = { count = #ids, sample = sample } })
end)

-- Überfahren einer Gruppe: einmal je Gruppe, solange keine andere überfahren wurde
local lastHovered
local function lfgHover(variant, resultID)
  if not DebugLog.IsEnabled() or resultID == lastHovered then return end
  lastHovered = resultID
  write({ area = "event", event = "lfg.hover", extra = { variant = variant, result = safe(lfgResult, resultID) } })
end

local lfgHooked = {}
local function hookLfg()
  if not lfgHooked.retail and api("LFGListUtil_SetSearchEntryTooltip") then
    lfgHooked.retail = true
    hooksecurefunc("LFGListUtil_SetSearchEntryTooltip", function(_, resultID) lfgHover("retail", resultID) end)
  end
  if not lfgHooked.classic and api("LFGBrowseSearchEntryTooltip_UpdateAndShow") then
    lfgHooked.classic = true
    hooksecurefunc("LFGBrowseSearchEntryTooltip_UpdateAndShow", function(_, resultID) lfgHover("classic", resultID) end)
  end
end
hookLfg()
ns.RegisterEvent("ADDON_LOADED", hookLfg)

-- LT-271: Tooltip-Block und Sprachfilter der Gruppensuche. Welche Gruppensuche lädt Forever (woran hängen die Hooks)?
check("LT271.lfg.finder", function()
  local loaded = {}
  for _, addon in ipairs({ "Blizzard_GroupFinder", "Blizzard_GroupFinder_VanillaStyle", "Blizzard_LookingForGroupUI" }) do
    local isLoaded = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(addon)
    loaded[addon] = isLoaded == true
  end
  local ui = {}
  for _, name in ipairs(LFG_UI) do ui[name] = api(name) ~= nil end
  return { forever = ns.Client.IsForever(), loaded = loaded, ui = ui, tooltipEnabled = ns.LFGTooltip.IsEnabled() == true,
    dataAvailable = ns.LFGData.IsAvailable() }
end)

-- Was liefert GetSearchResultEncounterInfo (Namen? IDs?) und lassen sich die Namen den Bossen der Instanz zuordnen?
check("LT271.lfg.encounters", function()
  local out = {}
  for index, resultID in ipairs(lfgResultIDs()) do
    if index > LFG_SAMPLE_RESULTS then break end
    local info = call("C_LFGList.GetSearchResultInfo", resultID)
    local activityIDs = type(info) == "table" and not ns.IsSecret(info) and readable(info.activityIDs) or {}
    local activity = call("C_LFGList.GetActivityInfoTable", activityIDs[1] or (type(info) == "table" and info.activityID))
    local mapID = type(activity) == "table" and readable(activity.mapID)
    local names, matched = ns.LFGData.KilledBosses(resultID), {}
    for npcID in pairs(mapID and ns.LFGData.KilledBossNpcs(mapID, names) or {}) do matched[#matched + 1] = npcID end
    table.sort(matched)
    out[tostring(resultID)] = { raw = fieldsOf(call("C_LFGList.GetSearchResultEncounterInfo", resultID)), activities = #activityIDs,
      mapID = mapID, activityName = type(activity) == "table" and readable(activity.fullName), names = table.concat(names, ","),
      bossesOfMap = mapID and #(ns.InstanceBosses.List(mapID) or {}) or 0, matchedNpcs = table.concat(matched, ",") }
  end
  return out
end)

-- Ergebnis des Sprachfilters: verfügbare, Standard- und aktive Sprachen, gemerkter Filter, Region
check("LT271.lfg.languages", function()
  local function list(value)
    local keys = {}
    for key, entry in pairs(type(value) == "table" and not ns.IsSecret(value) and value or {}) do
      keys[#keys + 1] = type(key) == "number" and tostring(entry) or (key .. "=" .. plain(entry))
    end
    table.sort(keys)
    return table.concat(keys, ",")
  end
  return { available = list(call("C_LFGList.GetAvailableLanguageSearchFilter")), enabled = list(call("C_LFGList.GetLanguageSearchFilter")),
    defaults = list(call("C_LFGList.GetDefaultLanguageSearchFilter")), setting = ns.db.lfgLanguages and "custom" or "blizzard",
    backup = plain(ns.db.lfgLanguageBackup), region = call("GetCurrentRegionName"), canChange = call("LFGListCanChangeLanguages") }
end)




-- LT-393: Liefert das Dungeonkompendium Bilder für die Guide-Dungeons? found/missing = Guide-Dungeons mit/ohne Bild
-- (missing mit Namen, höchstens SAMPLE), journal = Kompendium-API vorhanden, total = alle gefundenen Instanzbilder
local ART_SAMPLE = 10
check("LT393.dungeonArt.coverage", function()
  local total, journal = ns.DungeonArt.Count()
  local found, missing = 0, {}
  for _, dungeon in ipairs(ns.DungeonGuide.Dungeons()) do
    if ns.DungeonArt.ForMap(dungeon.mapID, 416, 96) then
      found = found + 1
    elseif #missing < ART_SAMPLE then
      missing[#missing + 1] = dungeon.mapID .. " " .. tostring(dungeon.name)
    end
  end
  -- Rohwerte des Kompendiums, falls total 0 ist: Erweiterungen, gewählte, Instanzen je Erweiterung, erste Instanz
  local raw = { tiers = call("EJ_GetNumTiers"), current = call("EJ_GetCurrentTier"),
    loaded = call("C_AddOns.IsAddOnLoaded", "Blizzard_EncounterJournal"), first = call("EJ_GetInstanceByIndex", 1, false) }
  return { journal = journal, total = total, found = found, missing = missing, raw = raw }
end)

-- LT-395: Symbole aus Zauber-IDs (UI/Options/Icons.lua, Mechanik-Typen): kennt der Client jeden Zauber und sein
-- Symbol? missing = Schlüssel ohne Symbol (bleiben in den Einstellungen ohne Icon)
check("LT395.icons.spells", function()
  local missing, count = {}, 0
  for key, source in pairs(ns.OptionsIcons) do
    if type(source) == "number" then
      count = count + 1
      if not ns.Widgets.SpellTexture(source) then missing[#missing + 1] = key .. " " .. source end
    end
  end
  table.sort(missing)
  return { spells = count, missing = missing }
end)

-- LT-404: Zauber-Links im Dungeon Guide verlinken den ersten **Namen** einer Mechanik-Zeile mit deren Zauber-ID. Passt
-- der Clientname der ID zum Namen im Text (Text in Client-Sprache)? unknown = ID ohne Namen im Client, mismatch =
-- Beispiele "ID Client | Text" (höchstens SPELL_LINK_SAMPLE), mismatches = Anzahl aller Abweichungen,
-- unknownIDs = Beispiel-IDs ohne Clientnamen (höchstens UNKNOWN_ID_SAMPLE)
local SPELL_LINK_SAMPLE = 80
local UNKNOWN_ID_SAMPLE = 40  -- Beispiele für unknownIDs
check("LT404.guide.spellLinks", function()
  if not ns.Mechanics then return { available = false } end
  local textIndex = GetLocale() == "deDE" and 3 or 4
  local linked, unknown, mismatch, mismatches, unknownIDs = 0, 0, {}, 0, {}
  for _, list in pairs(ns.Mechanics) do
    for _, mechanic in ipairs(list) do
      local marked = mechanic[1] > 0 and mechanic[textIndex]:match("%*%*(.-)%*%*")
      if marked then
        linked = linked + 1
        local name = C_Spell.GetSpellName(mechanic[1])
        if not name or ns.IsSecret(name) then
          unknown = unknown + 1
          if #unknownIDs < UNKNOWN_ID_SAMPLE then unknownIDs[#unknownIDs + 1] = mechanic[1] end
        elseif name:lower() ~= marked:lower() then
          mismatches = mismatches + 1
          if #mismatch < SPELL_LINK_SAMPLE then mismatch[#mismatch + 1] = mechanic[1] .. " " .. name .. " | " .. marked end
        end
      end
    end
  end
  return { available = true, linked = linked, unknown = unknown, unknownIDs = unknownIDs, mismatches = mismatches,
    mismatch = mismatch }
end)

-- LT-408: Sprache je Gruppe über den Realm? Stehen Realms in den Leader-Namen der aktuellen Suchergebnisse (nach
-- einer Suche ausführen), und welche? realms = Realm -> Anzahl Leader (höchstens REALM_SAMPLE), own = eigener Realm
local REALM_SAMPLE = 15
check("LT408.lfg.realms", function()
  local lfg = C_LFGList
  if not (lfg and lfg.GetFilteredSearchResults and lfg.GetSearchResultInfo) then return { available = false } end
  local _, ids = lfg.GetFilteredSearchResults()
  local total, withRealm, realms, distinct = 0, 0, {}, 0
  for _, resultID in ipairs(ids or {}) do
    local info = lfg.GetSearchResultInfo(resultID)
    local leader = type(info) == "table" and info.leaderName
    if leader and not ns.IsSecret(leader) then
      total = total + 1
      local realm = leader:match("%-(.+)$")
      if realm then
        withRealm = withRealm + 1
        if not realms[realm] and distinct < REALM_SAMPLE then realms[realm], distinct = 0, distinct + 1 end
        if realms[realm] then realms[realm] = realms[realm] + 1 end
      end
    end
  end
  return { available = true, leaders = total, withRealm = withRealm, realms = realms,
    own = GetNormalizedRealmName and GetNormalizedRealmName() or GetRealmName() }
end)



-- Helfer für die Prüfungen nach Bereich (ChecksUI.lua, ChecksQuests.lua, ChecksRuns.lua, laden danach)
-- LT-321 (/lt debug check nach einem Forever-Dungeon): welche Quelle hat welchen Boss gezählt (id:Quelle), und kamen
-- ENCOUNTER_START/ENCOUNTER_END/BOSS_KILL überhaupt an (Zähler dieser Sitzung)?
check("LT321.bossKills.sources", function()
  local sources = ns.InstanceBosses.Sources()
  return { counted = table.concat(sources.counted, ","), encounterStart = sources.encounterStart,
    encounterEnd = sources.encounterEnd, bossKill = sources.bossKill, deathSource = ns.InstanceBosses.DeathSource() }
end)

DebugLog.Helpers = {
  plain = plain, chunked = chunked, method = method, frameName = frameName, pointOf = pointOf, frameState = frameState,
  framesByName = framesByName, recentEntries = recentEntries, readable = readable, read = read, readXY = readXY,
  fieldsOf = fieldsOf,
}

-- LT-405/406: Recap während des Laufs. Gibt es einen offenen Lauf (isCurrent), baut der Recap daraus Spieler und Gegner?
-- Einstellungen der Setup-Assistent-Schalter für Guide und Recap
check("LT405.recap.run", function()
  if not (ns.DungeonRecapWindow and ns.InstanceRecap) then return { available = false } end
  local log = ns.History.GetInstanceLog(ns.characterKey)
  local record = log[1]
  local result = { available = true, runs = #log, current = record and record.isCurrent or false,
    windowShown = ns.DungeonRecapWindow.IsShown(),
    settings = { recapAutoOpen = ns.db.dungeonRecapAutoOpen, guideAuto = ns.db.dungeonGuideAuto,
      runTracker = ns.db.showRunTracker } }
  if record then
    result.players, result.mobs = #ns.InstanceRecap.Players(record), #ns.InstanceRecap.Mobs(record)
    result.completed = ns.InstanceRuns.IsCompleted(record)
  end
  return result
end)

-- LT-707: Setzt der Client die Schadensmesser-Sitzungen beim Betreten einer Instanz zurück? Der Lauf merkt sich beim Start
-- die höchste Sitzungs-ID (meterFrom); sinkt sie danach unter diesen Wert oder liegen alle Sitzungs-IDs darunter, setzt der
-- Client sie zurück und der Recap bliebe leer.
check("LT707.runMeter.sessionsReset", function()
  if not (ns.RunMeter and ns.RunMeter.IsAvailable()) then return { available = false } end
  local run = ns.Instances.GetCurrentRun()
  local latest = ns.RunMeter.LatestSessionID()
  local result = { available = true, hasRun = run ~= nil, latestSessionID = latest }
  if run then
    result.meterFrom = run.meterFrom
    result.sessionsAfterStart = latest ~= nil and run.meterFrom ~= nil and latest > run.meterFrom
    result.idsDroppedBelowStart = latest ~= nil and run.meterFrom ~= nil and latest < run.meterFrom
  end
  return result
end)

-- LT-407: Gruppensuche-Dungeons nach Level aufsteigend (Mindestlevel, dann Höchstlevel; ohne Mindestlevel am Ende)?
-- unsorted = Beispiele "Name min-max" an Stellen, wo die Reihenfolge bricht; levels = erste Einträge
check("LT407.lfg.levelOrder", function()
  if not (ns.LFGSearch and ns.LFGSearch.IsAvailable()) then return { available = false } end
  local result = { available = true, categories = {} }
  for _, category in ipairs(ns.LFGSearch.Categories()) do
    local list = ns.LFGSearch.Activities(category.id)
    local unsorted, levels, noMin = {}, {}, 0
    for index, activity in ipairs(list) do
      if activity.minLevel == 0 then noMin = noMin + 1 end
      if #levels < 6 then levels[#levels + 1] = activity.name .. " " .. activity.minLevel .. "-" .. activity.maxLevel end
      local previous = list[index - 1]
      if previous and previous.minLevel > 0 and activity.minLevel > 0 and activity.minLevel < previous.minLevel
          and #unsorted < 5 then
        unsorted[#unsorted + 1] = activity.name .. " " .. activity.minLevel .. "-" .. activity.maxLevel
      end
    end
    result.categories[#result.categories + 1] = { id = category.id, name = category.name, count = #list,
      noMinLevel = noMin, unsorted = unsorted, levels = levels }
  end
  return result
end)

-- LT-411: Dungeonquests "alle markieren": Zustand des Hinweisfensters (Einträge mit Ort, deren Zonen mit Elternkarte,
-- gesetzte Kartenpunkte)
check("LT411.dungeonQuests.markAll", function()
  local hint = ns.DungeonQuestHint
  if not hint then return { available = false } end
  local rows, entries = hint.Rows()
  local zones, withPlace = {}, 0
  for _, entry in pairs(entries or {}) do
    if entry.place then
      withPlace = withPlace + 1
      local id = entry.place.uiMapID
      if id and zones[id] == nil then
        local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(id)
        zones[id] = info and { name = info.name, parent = info.parentMapID } or false
      end
    end
  end
  return { available = true, shown = hint.IsShown(), rows = #(rows or {}), withPlace = withPlace, zones = zones,
    pins = hint.PinCount(), getMapInfo = type(C_Map and C_Map.GetMapInfo) }
end)

-- Elite-Einblendung: nur allein und je Gegnerart höchstens alle 5 Minuten. Zustand, auf den der Code prüft
check("LT416.alerts.eliteGate", function()
  local inInstance, kind = IsInInstance()
  return { setting = ns.db.alertEliteKill, inGroup = IsInGroup(), instanceType = inInstance and kind or nil,
    wouldShow = ns.db.alertEliteKill and not IsInGroup() and not (inInstance and (kind == "party" or kind == "raid")) }
end)

-- Debug-Log-Aufräumen: Handwerkswaren sind keine Questreste (class 7 darf nicht vorkommen), Dungeonquest-Titel der
-- aktuellen Instanz in Spielsprache (untitled = Platzhalter "#id")
check("LT416.cleanup.leftoversTitles", function()
  local result = { available = true, leftovers = {}, untitled = {} }
  if ns.QuestLeftovers then
    for _, entry in ipairs(ns.QuestLeftovers.InBags()) do
      if #result.leftovers < 8 then
        result.leftovers[#result.leftovers + 1] = { id = entry.itemID, name = entry.name,
          class = C_Item and C_Item.GetItemInfoInstant and select(6, C_Item.GetItemInfoInstant(entry.itemID)) }
      end
    end
  end
  local mapID = select(8, GetInstanceInfo())
  if mapID and ns.DungeonQuests and ns.DungeonQuests.IsAvailable() then
    for _, quest in ipairs(ns.DungeonQuests.OwnQuests(mapID)) do
      if quest.title:match("^#") and #result.untitled < 8 then result.untitled[#result.untitled + 1] = quest.questID end
    end
  end
  return result
end)

-- LT-349: Wasserschild-Anzeige nur bei eingeklappter Buffleiste; was sieht sie gerade?
check("LT349.waterShield.display", function()
  local CollapsedBuffs = ns.CollapsedBuffs
  local point, relativeTo = CollapsedBuffs.Frame():GetPoint(1)
  local shield
  local aurasReadable = ns.Auras.ForEachBuff(function(aura)
    if not shield and CollapsedBuffs.Matches(aura) then
      shield = { name = readable(aura.name), applications = readable(aura.applications),
        countText = readable(CollapsedBuffs.DisplayCount(aura)) }
    end
  end)
  return {
    barCollapsed = CollapsedBuffs.IsBarCollapsed(), aurasReadable = aurasReadable == true, aura = shield or "none",
    restricted = ns.Auras.Restricted(), shown = CollapsedBuffs.ShownCount(),
    anchor = point and { point = point, to = relativeTo and relativeTo.GetName and relativeTo:GetName() or "?" } or "none",
  }
end)

-- LT-659 (/lt debug check im Kampf mit Wasserschild und eingeklappter Buffleiste, Forever): Aura-Container gebaut,
-- Halter im Kampf gezeigt; ob Stapel und Restzeit erscheinen, sieht nur das Auge (Regionen sind geheim)
check("LT659.auras.container", function()
  local state = ns.CollapsedBuffs.ContainerState()
  return { available = state.available, built = state.built, failed = state.failed, holderShown = state.holderShown,
    list = plain(state.list), restricted = plain(ns.Auras.Restricted()), inCombat = InCombatLockdown(),
    barCollapsed = plain(ns.CollapsedBuffs.IsBarCollapsed()) }
end)

-- LT-663 (/lte check, Forever, Schamane, einmal ohne und einmal im Kampf): ob Blizzard die Auren der Aura-Alarme
-- (Schild, Waffe des Mahlstroms, Freizaubern) als geheim einstuft (ShouldSpellAuraBeSecret, GetSpellAuraSecrecy) und ob
-- die eingebauten Spell-IDs im Client existieren (Name); die IDs 408505/53817 und 16246/12536/16870 sind ungeprüft
check("LT663.auras.alertSecrecy", function()
  if not CT then return { available = false, reason = "CooldownTime not loaded" } end
  local result = { inCombat = InCombatLockdown(), restricted = plain(CT.AuraRules.Restricted()), rules = {} }
  for _, rule in ipairs(CT.AuraRules.ForPlayer()) do
    local ids = {}
    for _, spellId in ipairs(rule.spellIDs) do
      local secret, secrecy, name = "n/a", "n/a", nil
      if C_Secrets and C_Secrets.ShouldSpellAuraBeSecret then
        local ok, value = pcall(C_Secrets.ShouldSpellAuraBeSecret, spellId)
        secret = ok and plain(value) or ("error: " .. tostring(value))
      end
      if C_Secrets and C_Secrets.GetSpellAuraSecrecy then
        local ok, value = pcall(C_Secrets.GetSpellAuraSecrecy, spellId)
        secrecy = ok and plain(value) or ("error: " .. tostring(value))
      end
      if C_Spell and C_Spell.GetSpellName then name = C_Spell.GetSpellName(spellId) end
      ids[#ids + 1] = { spellId = spellId, name = plain(name), shouldBeSecret = secret, secrecy = secrecy }
    end
    result.rules[#result.rules + 1] = { id = rule.id, condition = rule.condition, ids = ids }
  end
  return result
end)

-- LT-663 (/lte check, Forever, Schamane im Kampf mit Wasser-/Blitzschlagschild, Waffe des Mahlstroms mit 5 Ladungen und
-- Freizaubern): Aura-Container je Regel gebaut, Knopf/Leiste/Symbol/Rand sichtbar (kitIconVisible, kitEdgeVisible: Rand
-- als Kind des Knopfes mit Anker am UIParent), Kampftöne angenommen (sounds > 0). Sehen muss es das Auge.
check("LT663.auras.alertContainer", function()
  if not CT then return { available = false, reason = "CooldownTime not loaded" } end
  local state = CT.AuraAlerts.State()
  local rules = {}
  for _, rule in ipairs(state.rules) do
    rules[#rules + 1] = { id = rule.id, enabled = rule.enabled, active = plain(rule.active), container = rule.container,
      failed = rule.failed, holderShown = rule.holderShown, kitRootShown = rule.kitRootShown, barShown = rule.barShown,
      kitIconVisible = rule.kitIconVisible, kitEdgeVisible = rule.kitEdgeVisible, viewIconShown = rule.viewIconShown,
      viewEdgeShown = rule.viewEdgeShown, sounds = rule.sounds, learned = rule.learned }
  end
  return { available = state.available, containerMode = state.containerMode, restricted = plain(state.restricted),
    inCombat = InCombatLockdown(), rules = rules }
end)

-- LT-663 (/lte check im Kampf, Forever, Schamane; auch nach Login direkt im Kampf und nach einem neuen Rang): je Regel die
-- Spell-IDs (eingebaut plus gelernt), gelernte IDs, Container, Kampftöne und die letzten Zustandswechsel mit GetTime;
-- dieselben Wechsel stehen mit Bereich "ct.auraAlerts" im Debug-Log
check("LT663.auras.combatTrace", function()
  if not CT then return { available = false, reason = "CooldownTime not loaded" } end
  local trace = CT.AuraAlerts.Trace()
  local rules = {}
  for _, rule in ipairs(trace.rules) do
    rules[#rules + 1] = { id = rule.id, ids = table.concat(rule.ids, ","), learned = table.concat(rule.learned, ","),
      active = plain(rule.active), container = rule.container, sounds = rule.sounds }
  end
  local transitions = {}
  for _, item in ipairs(trace.transitions) do
    transitions[#transitions + 1] = ("%.1f %s %s"):format(item.gt, item.rule, item.text)
  end
  return { restricted = plain(trace.restricted), containerMode = trace.containerMode, inCombat = InCombatLockdown(),
    now = GetTime(), rules = rules, transitions = transitions }
end)

-- LT-658 (/lt debug check mit Gift/Waffenöl auf der Haupthand): welcher Weg die Waffen-Verzauberung liefert und was
-- er meldet (Forever: nur C_Item, das globale GetWeaponEnchantInfo fehlt ohne Deprecation-CVar)
check("LT658.classbuffs.weaponEnchant", function()
  local result = { cItem = (C_Item and C_Item.GetWeaponEnchantInfo) ~= nil, global = _G.GetWeaponEnchantInfo ~= nil,
    deprecationCVar = plain(C_CVar and C_CVar.GetCVar and C_CVar.GetCVar("loadDeprecationFallbacks")) }
  if result.cItem and Enum and Enum.WeaponSlot then
    local ok, enchants = pcall(C_Item.GetWeaponEnchantInfo, Enum.WeaponSlot.MainHand)
    local first = ok and type(enchants) == "table" and enchants[1] or nil
    result.mainHand = not ok and ("error: " .. tostring(enchants)) or first and { hasEnchant = plain(first.hasEnchant),
      timeLeft = plain(first.timeLeft), charges = plain(first.charges), enchantID = plain(first.enchantID) } or "none"
  elseif result.global then
    result.mainHand = plain((_G.GetWeaponEnchantInfo()))
  end
  return result
end)

-- LT-660 (/lt debug check mit Notfall an, einmal mit viel und einmal mit wenig Leben, Forever): Nur-Anzeige-Modus,
-- Rand gezeigt, Alpha geheim oder lesbar, UnitHealthPercent ohne Kurve geheim?
check("LT660.emergency.curve", function()
  local edge = _G[ns.GlobalName("Emergency")]
  local alpha = edge and edge:GetAlpha()
  local ok, percent = pcall(UnitHealthPercent or error, "player", true)
  return { setting = ns.db.emergencyHighlight == true, available = ns.Emergency.IsAvailable(),
    displayOnly = ns.Emergency.IsDisplayOnly(), active = ns.Emergency.IsActive(),
    edgeShown = edge ~= nil and edge:IsShown(), edgeAlpha = edge and plain(alpha) or "no frame",
    healthPercent = ok and plain(percent) or ("error: " .. tostring(percent)) }
end)

-- LT-661 (/lt debug check direkt nach einem Kampf mit Ziel, Reichweiten-Anzeige an): gewählter Aktionsplatz und ob
-- ACTION_RANGE_CHECK_UPDATE im Kampf lesbar war (inRangeSecret/checksRangeSecret, inCombat)
check("LT661.range.event", function()
  local state = ns.TargetRange.RangeState()
  local event = state.lastEvent
  return { setting = ns.db.showTargetRange == true, slot = plain(state.slot), yards = plain(state.yards),
    inRange = plain(state.inRange), eventSeen = event.time ~= nil, inRangeSecret = plain(event.inRangeSecret),
    checksRangeSecret = plain(event.checksRangeSecret), eventInCombat = plain(event.inCombat),
    eventAge = event.time and plain(GetTime() - event.time) or "never", pollOk = plain(state.lastPoll.ok),
    pollSecret = plain(state.lastPoll.secret), pollNil = plain(state.lastPoll.isNil) }
end)

-- LT-278 (/lt debug check nach ein paar Kämpfen in einem Dungeon, Forever): Gegner-Zauber aus UNIT_SPELLCAST_* ohne
-- Kampflog: Ereignisse gesehen (castEvents), Zauber-IDs lesbar oder geheim, NPCs mit Zaubern, Beispiel
check("LT278.spells.casts", function()
  local status = X.CombatSpells.Status()
  local npcs, sample = 0, nil
  for _, instance in pairs((X.db and X.db.instances) or {}) do
    for npcID, spells in pairs(instance.spells or {}) do
      npcs = npcs + 1
      if not sample then
        for key, spell in pairs(spells) do
          if key ~= "count" then sample = { npc = npcID, spell = key, count = spell.count } break end
        end
      end
    end
  end
  return { unitCasts = status.unitCasts, castEvents = status.castEvents, spellIDReadable = status.spellIDReadable,
    spellIDSecret = status.spellIDSecret, secretGuids = status.secretGuids, npcsWithSpells = npcs,
    sample = sample or "none" }
end)

-- LT-553 (Waffenmeister und Klassenlehrer je einmal öffnen, dann /lt debug check): woran unterscheidet sich ein
-- Waffenmeister vom Klassenlehrer? Blizzards Quelltext beantwortet das nicht (Blizzard_TrainerUI prüft nur
-- Enum.TrainerType.Pet). Je Lehrer (NPC) roh: Art, Berufslehrer-Kennzeichen und die ersten Zeilen mit allen Rückgaben
-- von GetTrainerServiceInfo, Fertigkeitslinie und -anforderung. Mit laufendem Log zusätzlich eine Zeile je Lehrer.
local TRAINER_KIND = "LT553.trainer.kind"
local TRAINER_ROWS = 5      -- so viele Zeilen je Lehrer
local TRAINERS_KEPT = 6     -- so viele Lehrer merkt sich die Prüfung
local trainersSeen = { order = {} }

local function trainerRow(index)
  local name, second, third, fourth, fifth, sixth = callValues("GetTrainerServiceInfo", index)
  local learnSpell, petSpell = callValues("IsTrainerServiceLearnSpell", index)
  local skill, skillRank, hasSkillReq = callValues("GetTrainerServiceSkillReq", index)
  return {
    info = { plain(name), plain(second), plain(third), plain(fourth), plain(fifth), plain(sixth) },
    skillLine = plain((call("GetTrainerServiceSkillLine", index))),
    skillReq = { plain(skill), plain(skillRank), plain(hasSkillReq) },
    learnSpell = plain(learnSpell), petSpell = plain(petSpell),
  }
end

local function noteTrainer()
  local count = call("GetNumTrainerServices")
  if ns.IsSecret(count) or type(count) ~= "number" or count < 1 then return end
  local guid = plain((call("UnitGUID", "npc")))
  if trainersSeen[guid] or #trainersSeen.order >= TRAINERS_KEPT then return end
  local entry = { guid = guid, npc = plain((callValues("UnitName", "npc"))), services = count,
    trainerType = plain((call("C_Trainer.GetTrainerType"))), tradeskill = plain((call("IsTradeskillTrainer"))), rows = {} }
  for index = 1, math.min(count, TRAINER_ROWS) do entry.rows[index] = trainerRow(index) end
  trainersSeen[guid] = entry
  table.insert(trainersSeen.order, guid)
  write({ area = "event", event = TRAINER_KIND, extra = entry })
end
ns.RegisterEvent("TRAINER_SHOW", noteTrainer)
ns.RegisterEvent("TRAINER_UPDATE", noteTrainer)  -- die Liste ist bei TRAINER_SHOW manchmal noch leer

check(TRAINER_KIND, function()
  local trainers = {}
  for index, guid in ipairs(trainersSeen.order) do trainers[index] = trainersSeen[guid] end
  return { seen = #trainers, trainers = trainers }
end)

-- LT-556 (in einer Gruppe: ein Mitglied geht freiwillig, eines wird vom Anführer entfernt, dann /lt debug check):
-- welche Systemmeldung sehen die übrigen Mitglieder, und unterscheidet sie einen direkten Kick vom Gehen? Die
-- GlobalStrings fehlen in Blizzards UI-Quelltext. Je Verkleinerung der Gruppe: Größe vorher/nachher und die
-- Systemmeldungen bis GROUP_SHRINK_WINDOW Sekunden davor und danach, roh; dazu die Texte der vermuteten Vorlagen.
local GROUP_SHRINK = "LT556.lfg.memberRemoved"
local GROUP_SHRINK_WINDOW = 3
local GROUP_SHRINKS_KEPT = 5
local SYSTEM_MESSAGES_KEPT = 5
local groupShrinks = { size = 0, recent = {}, list = {} }

ns.RegisterEvent("CHAT_MSG_SYSTEM", function(text)
  local now, last = GetTime(), groupShrinks.list[#groupShrinks.list]
  if last and now - last.at <= GROUP_SHRINK_WINDOW then
    table.insert(last.after, plain(text))
    write({ area = "event", event = GROUP_SHRINK, extra = { after = plain(text), from = last.from, to = last.to } })
    return
  end
  table.insert(groupShrinks.recent, { at = now, text = plain(text) })
  if #groupShrinks.recent > SYSTEM_MESSAGES_KEPT then table.remove(groupShrinks.recent, 1) end
end)

ns.RegisterEvent("GROUP_ROSTER_UPDATE", function()
  local size = call("GetNumGroupMembers")
  if ns.IsSecret(size) or type(size) ~= "number" then return end
  local before = groupShrinks.size
  groupShrinks.size = size
  if size >= before then return end
  local now = GetTime()
  local shrink = { at = now, from = before, to = size, before = {}, after = {} }
  for _, message in ipairs(groupShrinks.recent) do
    if now - message.at <= GROUP_SHRINK_WINDOW then table.insert(shrink.before, message.text) end
  end
  table.insert(groupShrinks.list, shrink)
  if #groupShrinks.list > GROUP_SHRINKS_KEPT then table.remove(groupShrinks.list, 1) end
  write({ area = "event", event = GROUP_SHRINK, extra = shrink })
end)

check(GROUP_SHRINK, function()
  return { shrinks = groupShrinks.list, size = groupShrinks.size,
    templates = { left = plain(_G.ERR_LEFT_GROUP_S), removed = plain(_G.ERR_RAID_MEMBER_REMOVED_S),
      uninviteYou = plain(_G.ERR_UNINVITE_YOU) } }
end)

-- LT-554 (im Kampf ausloggen oder /reload, wieder einloggen, dann /lt debug check): gilt die Kampfsperre schon beim
-- Login (InCombatLockdown), oder kommt PLAYER_REGEN_DISABLED erst danach? UI/Changelog.lua verschiebt das
-- Änderungsfenster nur, wenn die Sperre beim Login schon gilt. Laut warcraft.wiki.gg beginnt sie nach
-- PLAYER_REGEN_DISABLED; ob das Ereignis beim Einloggen im Kampf kommt, sagt keine Quelle.
local LOGIN_COMBAT = "LT554.changelog.loginCombat"
local loginCombat = { logins = 0 }

ns.OnLogin(function()
  loginCombat.logins = loginCombat.logins + 1
  loginCombat.at, loginCombat.regenDisabledAfter = GetTime(), "none"
  loginCombat.lockdown = plain((call("InCombatLockdown")))
  loginCombat.affectingCombat = plain((call("UnitAffectingCombat", "player")))
  write({ area = "event", event = LOGIN_COMBAT, extra = { lockdown = loginCombat.lockdown,
    affectingCombat = loginCombat.affectingCombat } })
end)

ns.RegisterEvent("PLAYER_REGEN_DISABLED", function()
  if not loginCombat.at or loginCombat.regenDisabledAfter ~= "none" then return end
  loginCombat.regenDisabledAfter = GetTime() - loginCombat.at
  write({ area = "event", event = LOGIN_COMBAT, extra = { regenDisabledAfter = loginCombat.regenDisabledAfter } })
end)

check(LOGIN_COMBAT, function()
  return { logins = loginCombat.logins, lockdown = loginCombat.lockdown, affectingCombat = loginCombat.affectingCombat,
    regenDisabledAfter = loginCombat.regenDisabledAfter, changelogShown = ns.Changelog.IsShown() }
end)

-- LT-566 (/lt debug check mit offenen Taschen und mindestens einem Ausrüstungsset, Forever): Format von setList aus
-- C_Container.GetContainerItemEquipmentSetInfo (Trennzeichen ", " angenommen) gegen die Set-Namen
check("LT566.bagSets.setList", function()
  if not ns.BagSetMarks.IsAvailable() then return { available = false } end
  local names = {}
  for _, setID in ipairs(C_EquipmentSet.GetEquipmentSetIDs() or {}) do
    names[#names + 1] = readable(C_EquipmentSet.GetEquipmentSetInfo(setID)) or "?"
  end
  local samples = {}
  ns.Bags.ForEachItem(function(bag, slot)
    if #samples >= 5 then return end
    local setList = ns.BagSetMarks.SetsOf(bag, slot)
    if setList ~= false then samples[#samples + 1] = { bag = bag, slot = slot, setList = setList or "none" } end
  end)
  return { available = true, sets = names, gear = samples }
end)

-- Schlachtfeld-Checks lesen die Module von Battle Time; ohne Battle Time melden sie "nicht verfügbar" statt Fehler
local function bgCheck(name, fn)
  check(name, function()
    if not BT then return { available = false, reason = "BattleTime not loaded" } end
    return fn()
  end)
end

-- LT-592 (/lt debug check im Schlachtfeld, am besten bei einem umkämpften Ziel): Rohwerte der Schlachtfeld-Anzeige;
-- melden Forever-Schlachtfelder Ziele mit Zeit (timed/secondsLeft), und gibt es die Warteschlangen-Werte?
bgCheck("LT592.bg.status", function()
  local queues = {}
  for index = 1, tonumber(plain(call("GetMaxBattlefieldID"))) or 0 do
    queues[#queues + 1] = { index = index, status = plain(call("GetBattlefieldStatus", index)),  -- Liste, wenn mehrere Werte
      waited = plain((call("GetBattlefieldTimeWaited", index))), estimated = plain((call("GetBattlefieldEstimatedWaitTime", index))) }
  end
  local mapID = call("C_Map.GetBestMapForUnit", "player")
  local pois = {}
  local ids = call("C_AreaPoiInfo.GetAreaPOIForMap", mapID)
  for _, id in ipairs(type(ids) == "table" and ids or {}) do
    local info = call("C_AreaPoiInfo.GetAreaPOIInfo", mapID, id)
    info = type(info) == "table" and info or {}
    pois[#pois + 1] = { id = id, name = plain(info.name), textureIndex = plain(info.textureIndex),
      atlasName = plain(info.atlasName), factionID = plain(info.factionID),
      timed = plain((call("C_AreaPoiInfo.IsAreaPOITimed", id))), secondsLeft = plain((call("C_AreaPoiInfo.GetAreaPOISecondsLeft", id))) }
  end
  return { queues = queues, inInstance = plain(call("IsInInstance")), scoreCount = plain((call("GetNumBattlefieldScores"))),
    matchState = plain((call("C_PvP.GetActiveMatchState"))), duration = plain((call("C_PvP.GetActiveMatchDuration"))),
    winner = plain((call("GetBattlefieldWinner"))), startSecondsLeft = BT.BattlegroundStatus.StartSecondsLeft(),
    mapID = plain(mapID), pois = pois, display = BT.BattlegroundDisplay.Lines() }
end)

-- LT-600 (/lte check, am besten mit Marken im Beutel): Zahl und Name der drei Ehrenmarken als Gegenstand; führt das
-- Spiel Marken stattdessen als Währung (Name mit Mark/Abzeichen/Marque/Marca in der Währungsliste)?
bgCheck("LT600.bg.marks", function()
  local items = {}
  for _, mark in ipairs(BT.BattlegroundMarks.MARKS) do
    items[#items + 1] = { id = mark.id, count = plain((call("C_Item.GetItemCount", mark.id, true))),
      name = plain((callValues("C_Item.GetItemInfo", mark.id))) }
  end
  local currencies = {}
  local size = tonumber(plain((call("C_CurrencyInfo.GetCurrencyListSize")))) or 0
  for index = 1, size do
    local info = call("C_CurrencyInfo.GetCurrencyListInfo", index)
    local name = type(info) == "table" and not ns.IsSecret(info.name) and info.name or ""
    if name:find("Mark") or name:find("Abzeichen") or name:find("Marque") or name:find("Marca") then
      currencies[#currencies + 1] = { index = index, name = name, quantity = plain(info.quantity) }
    end
  end
  local marks, total, rate = BT.BattlegroundMarks.Get()
  return { items = items, currencyListSize = size, markCurrencies = currencies, gained = total, rate = plain(rate),
    counts = marks }
end)

-- LT-595/LT-598/LT-599 (/lte check im laufenden Schlachtfeld): Punktestand-Widgets oben mittig (Typ, Texte, Balken)
-- und Flaggenpositionen; geheime Felder erscheinen als <secret>
check("LT595.bg.widgets", function()
  local setID = call("C_UIWidgetManager.GetTopCenterWidgetSetID")
  local widgets = {}
  local list = call("C_UIWidgetManager.GetAllWidgetsBySetID", setID)
  for _, widget in ipairs(type(list) == "table" and list or {}) do
    local id = widget.widgetID
    local iconText = call("C_UIWidgetManager.GetIconAndTextWidgetVisualizationInfo", id)
    local bars = call("C_UIWidgetManager.GetDoubleStatusBarWidgetVisualizationInfo", id)
    local icons = call("C_UIWidgetManager.GetDoubleStateIconRowVisualizationInfo", id)
    widgets[#widgets + 1] = { id = plain(id), type = plain(widget.widgetType),
      text = type(iconText) == "table" and plain(iconText.text) or nil,
      tooltip = type(iconText) == "table" and plain(iconText.tooltip) or nil,
      left = type(bars) == "table" and plain(bars.leftBarValue) or nil,
      right = type(bars) == "table" and plain(bars.rightBarValue) or nil,
      max = type(bars) == "table" and plain(bars.leftBarMax) or nil,
      iconRow = type(icons) == "table" and plain(icons) or nil }
  end
  local mapID = call("C_Map.GetBestMapForUnit", "player")
  local flags = {}
  for index = 1, 2 do
    local x, y, token = callValues("C_PvP.GetBattlefieldFlagPosition", index, mapID)
    flags[#flags + 1] = { index = index, x = plain(x), y = plain(y), token = plain(token) }
  end
  return { setID = plain(setID), widgets = widgets, mapID = plain(mapID), flags = flags }
end)

-- LT-595/LT-619 (/lte check im laufenden Schlachtfeld, Arathibecken, Darkspear Islands oder Alteractal): was das Fenster aus
-- den Widgets macht: Stand (im Alteractal die Verstärkung aus den Textwidgets), gehaltene Basen und laufende Eroberungen,
-- die Prognose (Sieger, Zeit, Endstand, braucht N Basen, ob die Raten nur angenommen sind) und die gelernten Raten.
-- Stimmt der Stand nicht, zeigt LT595.bg.widgets die Rohwerte der Widgets.
bgCheck("LT619.bg.forecast", function()
  local scores, reinforcements = BT.BattlegroundStatus.ShownScores()
  local state = BT.BattlegroundStatus.BaseState()
  return { key = BT.BattlegroundStatus.SettingsKey(), scores = scores, reinforcements = reinforcements,
    held = state.held, assaults = state.assaults, forecast = BT.BattlegroundForecast.Current(),
    learned = BT.BattlegroundLearned.Dump() }
end)

-- LT-626 (/lte check im Alteractal, mit einem General oder Hauptmann im Ziel, Fokus oder unter der Maus, auch im Kampf):
-- je Einheit (target, focus, mouseover, Namensplaketten) ob GUID, Name und Gesundheit geheim oder lesbar sind, die NPC-ID,
-- welcher General erkannt wurde, und die gemerkten Bosse der Anzeige (geheime Werte erscheinen als <secret>).
bgCheck("LT626.bg.generalUnit", function()
  local units = {}
  local tokens = { "target", "focus", "mouseover" }
  for index = 1, 40 do tokens[#tokens + 1] = "nameplate" .. index end
  for _, unit in ipairs(tokens) do
    if plain((call("UnitExists", unit))) == "true" then
      local guid = call("UnitGUID", unit)
      local boss, why = BT.BattlegroundBosses.Identify(unit)
      units[#units + 1] = { unit = unit, guidSecret = ns.IsSecret(guid), npc = not ns.IsSecret(guid) and type(guid) == "string"
        and guid:match("^%a+%-%d+%-%d+%-%d+%-%d+%-(%d+)") or nil, name = plain((callValues("UnitName", unit))),
        health = plain((call("UnitHealth", unit))), healthMax = plain((call("UnitHealthMax", unit))),
        percent = plain((call("UnitHealthPercent", unit, false, CurveConstants and CurveConstants.ScaleTo100))),
        boss = boss and boss.key or nil, notIdentified = why }
    end
  end
  return { units = units, seen = BT.BattlegroundBosses.Dump() }
end)

-- LT-599 (/lte check in der Warsongschlucht, mit einem Flaggenträger, auch im Kampf): Anzahl der Flaggenpositionen und je
-- Index Position und Textur von C_PvP.GetBattlefieldFlagPosition, jeweils ob geheim. Daraus: meldet Forever die Flaggen
-- (auch im Kampf), und ist die Textur eine Datei-ID oder ein Name (Fraktion der Flagge)?
bgCheck("LT599.bg.flag", function()
  local mapID = call("C_Map.GetBestMapForUnit", "player")
  local count = call("GetNumBattlefieldFlagPositions")
  local flags = {}
  for index = 1, 4 do
    local x, y, texture = callValues("C_PvP.GetBattlefieldFlagPosition", index, mapID)
    flags[index] = { x = plain(x), y = plain(y), texture = plain(texture),
      textureType = ns.IsSecret(texture) and "secret" or type(texture) }
  end
  return { mapID = plain(mapID), count = plain(count), flags = flags, drawn = BT.BattlegroundMap.Shown(BT.BattlegroundMapHud.Map()).flags }
end)

-- LT-630 (/lte check im Schlachtfeld, Option "Eigene Schlachtfeld-Karte" an): Kartenebenen und Kachelzahl der aktuellen
-- Karte, ob die Punkte eine Position und ein Kartensymbol (atlasName) haben und was die Karte gezeichnet hat
bgCheck("LT630.bg.map", function()
  local mapID = call("C_Map.GetBestMapForUnit", "player")
  local layers = call("C_Map.GetMapArtLayers", mapID)
  local files = call("C_Map.GetMapArtLayerTextures", mapID, 1)
  local points = {}
  for _, point in ipairs(BT.BattlegroundStatus.Points()) do
    points[#points + 1] = { name = point.name, textureIndex = point.textureIndex, atlas = point.atlasName,
      x = point.position and point.position.x, y = point.position and point.position.y }
  end
  return { mapID = plain(mapID), layers = type(layers) == "table" and #layers or plain(layers),
    firstLayer = type(layers) == "table" and layers[1] or nil, tiles = type(files) == "table" and #files or plain(files),
    points = points, hud = BT.BattlegroundMapHud.State() }
end)

-- LT-670 (/lte check in der Warsongschlucht oder auf den Darkspear Islands, während mindestens eine Flagge getragen wird,
-- auch im Kampf): je Einheit arena1..arena5 ob sie existiert, ob der Aufruf klappt und ob Name, Klasse, Fraktion, Leben
-- und Lebensanteil geheim sind (enthalten die Slots wirklich beide Träger?), dazu was Battle Time daraus zeigt
bgCheck("LT670.bg.carriers", function()
  local units = {}
  for index = 1, 5 do
    local unit = "arena" .. index
    local exists = call("UnitExists", unit)
    local entry = { unit = unit, exists = plain(exists) }
    if plain(exists) == "true" then
      local _, class = callValues("UnitClass", unit)
      entry.name, entry.class = plain((callValues("UnitName", unit))), plain(class)
      entry.faction, entry.enemy = plain((callValues("UnitFactionGroup", unit))), plain((call("UnitIsEnemy", "player", unit)))
      entry.health, entry.healthMax = plain((call("UnitHealth", unit))), plain((call("UnitHealthMax", unit)))
      entry.percent = plain((call("UnitHealthPercent", unit, true, CurveConstants and CurveConstants.ScaleTo100)))
    end
    units[#units + 1] = entry
  end
  return { units = units, shown = BT.BattlegroundFlags.Dump().carriers }
end)

-- LT-671 (/lte check in der Warsongschlucht kurz nachdem eine Flagge fallen gelassen wurde): je Textwidget oben mittig
-- Text und roher state (2 = Symbol blinkt; blinkt es am Stand des tragenden Teams oder des Teams, dessen Flagge getragen
-- wird? Ist 3 auch "getragen"?), die zuletzt erkannten Wechsel (pickup/drop/capture mit Zeit und Stand) und die laufenden
-- Rückkehr-Balken. Stimmt die Rückkehrzeit (10 s laut Forever BG), passt das Verschwinden der Flagge zum Balkenende.
bgCheck("LT671.bg.flagState", function()
  local widgets = {}
  local list = call("C_UIWidgetManager.GetAllWidgetsBySetID", call("C_UIWidgetManager.GetTopCenterWidgetSetID"))
  for _, widget in ipairs(type(list) == "table" and list or {}) do
    local info = call("C_UIWidgetManager.GetIconAndTextWidgetVisualizationInfo", widget.widgetID)
    if type(info) == "table" then
      widgets[#widgets + 1] = { id = plain(widget.widgetID), text = plain(info.text), state = plain(info.state) }
    end
  end
  return { widgets = widgets, now = plain(GetTime()), flags = BT.BattlegroundFlags.Dump() }
end)

-- LT-602 (/lte check im Alteractal, Arathibecken oder Darkspear Islands nach einem Angriff auf ein eigenes Ziel): eigene
-- Fraktion, welche Punkte zuletzt der eigenen Seite gehörten und wie lange der letzte Alarm her ist, dazu die zuletzt
-- gelesenen Ansagen (LT618.bg.announce zeigt sie ausführlich)
bgCheck("LT602.bg.alarm", function()
  return { alarm = BT.BattlegroundAlarm.Dump(), announce = BT.BattlegroundAnnounce.Recent() }
end)

-- LT-620 (/lte check am Ende einer Partie, vor dem Verlassen): liest BattlegroundStatus.TeamScores() (Widgets oben mittig,
-- Doppelbalken links Allianz / rechts Horde, sonst "n/max"-Texte) neben dem Sieger und dem zuletzt gespeicherten Eintrag
bgCheck("LT620.bg.finalScore", function()
  local last = BT.BattlegroundHistory.GetAll()
  last = last[#last]
  return { teamScores = BT.BattlegroundStatus.TeamScores(), winner = plain((call("GetBattlefieldWinner"))),
    stored = last and { result = last.result, alliance = last.scoreAlliance, horde = last.scoreHorde } or nil }
end)

-- LT-617 (/lte check in Darkspear Islands, am besten mit einem umkämpften Ziel): Instanz- und Karten-ID, erkannter
-- Schlüssel, alle Kartenpunkte mit Name, textureIndex, Beschreibung und Restzeit des Spiels, die Widgets oben mittig
-- und die Eroberungszeit, mit der Battle Time rechnet (angenommen oder gelernt). Daraus: echte Instanz-ID, Knotennamen,
-- Symbole der Basen und die Widget-Art des Punktestands.
bgCheck("LT617.bg.ds", function()
  local name, _, _, _, _, _, _, instanceID = callValues("GetInstanceInfo")
  local mapID = call("C_Map.GetBestMapForUnit", "player")
  local pois = {}
  local ids = call("C_AreaPoiInfo.GetAreaPOIForMap", mapID)
  for _, id in ipairs(type(ids) == "table" and ids or {}) do
    local info = call("C_AreaPoiInfo.GetAreaPOIInfo", mapID, id)
    info = type(info) == "table" and info or {}
    pois[#pois + 1] = { id = id, name = plain(info.name), description = plain(info.description),
      textureIndex = plain(info.textureIndex), atlasName = plain(info.atlasName),
      timed = plain((call("C_AreaPoiInfo.IsAreaPOITimed", id))), secondsLeft = plain((call("C_AreaPoiInfo.GetAreaPOISecondsLeft", id))) }
  end
  local widgets = {}
  local list = call("C_UIWidgetManager.GetAllWidgetsBySetID", call("C_UIWidgetManager.GetTopCenterWidgetSetID"))
  for _, widget in ipairs(type(list) == "table" and list or {}) do
    widgets[#widgets + 1] = { id = plain(widget.widgetID), type = plain(widget.widgetType) }
  end
  local points = {}
  for _, point in ipairs(BT.BattlegroundStatus.Points()) do
    points[#points + 1] = { id = point.id, name = point.name, seconds = point.seconds, total = point.total,
      estimated = point.estimated, attacker = point.attacker }
  end
  return { name = plain(name), instanceID = plain(instanceID), mapID = plain(mapID), key = BT.BattlegroundStatus.SettingsKey(),
    teamScores = BT.BattlegroundStatus.TeamScores(), pois = pois, widgets = widgets, points = points,
    learned = BT.BattlegroundLearned.Dump() }
end)

-- LT-618 (/lte check im Schlachtfeld nach einigen Angriffen): die zuletzt gelesenen Ansagen (CHAT_MSG_BG_SYSTEM_*,
-- Herold-Rufe) im genauen Wortlaut, ob und welches Ziel/welcher Angreifer daraus erkannt wurde, die bekannten Zielnamen
-- und die gemerkten Anfänge laufender Angriffe. Zeilen ohne Erkennung zeigen den echten Wortlaut je Sprache.
bgCheck("LT618.bg.announce", function()
  local recent = {}
  for _, line in ipairs(BT.BattlegroundAnnounce.Recent()) do
    recent[#recent + 1] = { event = line.event, text = line.text, name = line.name, attacker = line.attacker }
  end
  local names = {}
  for name in pairs(BT.BattlegroundStatus.PointNames()) do names[#names + 1] = name end
  table.sort(names)
  return { recent = recent, pointNames = names, savedStarts = ns.db and ns.db.bgAssaultStarts or nil }
end)

-- LT-621 (/lte check nach einigen Partien): gelernte Eroberungszeiten (Proben je Schlachtfeld) und Punkte-Raten je Zahl
-- gehaltener Basen; Werte gelten ab drei Proben als Median der letzten sieben
bgCheck("LT621.bg.learned", function()
  local learned = BT.BattlegroundLearned
  return { data = learned.Dump(), av = learned.CaptureSeconds("av"), ab = learned.CaptureSeconds("ab"),
    ds = learned.CaptureSeconds("ds"), abRateOneBase = learned.Rate("ab", 1), dsRateOneBase = learned.Rate("ds", 1) }
end)

-- LT-603 (/lte check mit einem gegnerischen Spieler im Ziel, im Schlachtfeld): sind Leben, Höchstleben und
-- Zauberleiste fremder Spieler lesbar oder geheim?
bgCheck("LT603.bg.enemy", function()
  local function unitData(unit)
    if not call("UnitExists", unit) then return nil end
    local casting = call("UnitCastingInfo", unit)
    return { isPlayer = plain((call("UnitIsPlayer", unit))), enemy = plain((call("UnitIsEnemy", "player", unit))),
      class = plain(select(2, callValues("UnitClass", unit))), health = plain((call("UnitHealth", unit))),
      healthMax = plain((call("UnitHealthMax", unit))), casting = plain(casting) }
  end
  return { target = unitData("target"), mouseover = unitData("mouseover"),
    inBattleground = BT.BattlegroundStatus.IsInBattleground() }
end)

-- LT-596 (/lte check, nach einer Schlachtfeld-Partie): letzter Verlaufseintrag und welche Werte am Partieende
-- geheim waren (nil im Eintrag trotz gesetzter Quelle = geheim oder nicht geliefert)
bgCheck("LT596.bg.history", function()
  local all = BT.BattlegroundHistory.GetAll()
  local last = all[#all]
  local missing = {}
  if last then
    for _, field in ipairs({ "map", "faction", "duration", "kb", "deaths", "hk", "honor", "damage", "healing", "marks" }) do
      if last[field] == nil then missing[#missing + 1] = field end
    end
  end
  return { matches = #all, last = last, missingFields = missing, winner = plain(call("GetBattlefieldWinner")),
    matchState = plain(BT.BattlegroundStatus.MatchState()), summaries = BT.BattlegroundHistory.Summaries() }
end)

-- LT-593 (/lte check im Schlachtfeld, Reiter Schlachtfeld offen): Hauptfenster im Schlachtfeld. Zählt der Ehre-Zähler in
-- der Partie (honor/honorSession), und lassen sich die Zellen mit geheimen Werten messen (widthReadable)?
bgCheck("LT605.bg.mainwindow", function()
  local current = BT.BattlegroundHistory.Current()
  local elements, model = ns.TimerWindow.Elements(), ns.TimerWindow.Model()
  local cells = {}
  for index, row in ipairs(model.rows) do
    local cell = elements.rows[index]
    cells[index] = { key = row.key, secret = row.secret == true,
      widthReadable = cell ~= nil and (pcall(cell.value.GetStringWidth, cell.value)) }
  end
  return { active = BT.BattlegroundRows.IsActive(), layout = ns.db.windowLayout, tab = model.tabs[3].text,
    seconds = plain(BT.BattlegroundRows.Seconds()), honor = current and current.honor, marks = current and current.marks,
    rep = current and current.rep,
    honorSession = ns.Stats.Get(ns.Stats.SESSION, ns.Stats.HONOR_GAINED), cells = cells }
end)

-- LT-593 (/lte check im Schlachtfeld): Rangliste der Übersicht; sind Schaden und Zeilenzahl geheim, ist Tab belegt?
bgCheck("LT593.bg.overview", function()
  local count = call("GetNumBattlefieldScores")
  local first = not ns.IsSecret(count) and type(count) == "number" and count >= 1 and call("C_PvP.GetScoreInfo", 1) or nil
  return { available = BT.BattlegroundOverview.IsAvailable(), scoreCount = plain(count),
    firstDamageSecret = type(first) == "table" and ns.IsSecret(first.damageDone) or "no row",
    tabOverrideActive = BT.BattlegroundKey.IsActive(), shown = BT.BattlegroundOverview.IsShown(),
    rows = #BT.BattlegroundOverview.Rows() }
end)

---------------------------------------------------------------------------
-- Cooldown Time: Abklingzeit-Leiste (LT-666)
---------------------------------------------------------------------------
-- Zauber der Leiste (höchstens 3) für die Prüfungen; ohne gelernte Zauber der Klasse leer
local function barSpells()
  local ids = {}
  for index, spellId in ipairs(CT.CooldownBar.State().spellIds) do
    if index > 3 then break end
    ids[#ids + 1] = spellId
  end
  return ids
end

-- geschützt aufrufen; liefert Ergebnis als Text (geheime Werte als "<secret>") plus Flag, ob der Wert geheim war
local function probe(fn, ...)
  local ok, value = pcall(fn, ...)
  if not ok then return "error: " .. tostring(value) end
  return plain(value)
end

-- LT-666 (/lte check, Forever, einmal ohne und einmal im Kampf, am besten kurz nach einem Zauber mit Abklingzeit): ob
-- Blizzard für Zauber der Leiste ein Duration-Objekt liefert (mit und ohne globalen Cooldown, IsZero) und ob Zahlen
-- (GetSpellCooldown) im Kampf geheim sind
check("LT666.cd.durationObject", function()
  if not CT then return { available = false, reason = "CooldownTime not loaded" } end
  local result = { inCombat = InCombatLockdown(), spells = {} }
  for _, spellId in ipairs(barSpells()) do
    local withGcd = C_Spell.GetSpellCooldownDuration and C_Spell.GetSpellCooldownDuration(spellId)
    local ignoreGcd = C_Spell.GetSpellCooldownDuration and C_Spell.GetSpellCooldownDuration(spellId, true)
    local info = C_Spell.GetSpellCooldown and C_Spell.GetSpellCooldown(spellId)
    result.spells[#result.spells + 1] = { spellId = spellId, name = plain(C_Spell.GetSpellName(spellId)),
      withGcdType = type(withGcd), ignoreGcdType = type(ignoreGcd),
      zeroWithGcd = type(withGcd) == "table" and probe(withGcd.IsZero, withGcd) or "n/a",
      zeroIgnoreGcd = type(ignoreGcd) == "table" and probe(ignoreGcd.IsZero, ignoreGcd) or "n/a",
      infoDurationSecret = info and ns.IsSecret(info.duration) or "no info",
      infoStartSecret = info and ns.IsSecret(info.startTime) or "no info",
      isEnabledSecret = info and ns.IsSecret(info.isEnabled) or "no info" }
  end
  return result
end)

-- LT-666 (/lte check mit einem Zauber mit Ladungen, z. B. Druide/Schamane je nach Klient): Ladungen lesbar oder geheim,
-- Ladungs-Duration-Objekt vorhanden?
check("LT666.cd.charges", function()
  if not CT then return { available = false, reason = "CooldownTime not loaded" } end
  local result = { inCombat = InCombatLockdown(), spells = {} }
  for _, spellId in ipairs(barSpells()) do
    local info = C_Spell.GetSpellCharges and C_Spell.GetSpellCharges(spellId)
    local duration = C_Spell.GetSpellChargeDuration and C_Spell.GetSpellChargeDuration(spellId)
    result.spells[#result.spells + 1] = { spellId = spellId, hasCharges = info ~= nil,
      infoSecret = info ~= nil and ns.IsSecret(info), currentSecret = type(info) == "table" and ns.IsSecret(info.currentCharges),
      maxSecret = type(info) == "table" and ns.IsSecret(info.maxCharges), durationType = type(duration) }
  end
  return result
end)

-- LT-666 (/lte check, Leiste sichtbar, Zauber mit Abklingzeit gewirkt, einmal im Kampf): was die Symbole zeigen
-- (Restzeit-Text, Alpha, Ladungstext, Swipe) und wie viele Symbole es gibt
check("LT666.cd.barState", function()
  if not CT then return { available = false, reason = "CooldownTime not loaded" } end
  local state = CT.CooldownBar.State()
  local buttons = {}
  for index, spellId in ipairs(state.spellIds) do
    local button = state.buttons[index]
    buttons[index] = { spellId = spellId, text = plain(button.time:GetText()), charges = plain(button.charges:GetText()),
      alpha = plain(button:GetAlpha()), shown = button:IsShown() }
  end
  return { inCombat = InCombatLockdown(), shown = state.shown, secretDisplay = CT.SecretDisplay.Supported(),
    onlyActive = CT.db.cdOnlyActive, buttons = buttons }
end)

-- LT-798 (/lte check, Leiste sichtbar, Zauber mit Abklingzeit in Kampf wirken, warten bis er fertig ist, erneut prüfen):
-- kommt der goldene Bereit-Ring nach einem geheimen Cooldown im Kampf ohne neues Ereignis zurück? Erwartet: beim bereiten
-- Symbol ring shown=true und ringAlpha 1, beim laufenden ringAlpha 0 (Alpha-Kurve), ohne dass etwas dazwischen feuerte.
check("LT798.cd.readyCurve", function()
  if not CT then return { available = false, reason = "CooldownTime not loaded" } end
  local state = CT.CooldownBar.State()
  local buttons = {}
  for index, spellId in ipairs(state.spellIds) do
    local button = state.buttons[index]
    buttons[index] = { spellId = spellId, ringShown = plain(button.ring:IsShown()), ringAlpha = plain(button.ring:GetAlpha()),
      time = plain(button.time:GetText()), swipe = plain(button.cooldown:IsShown()) }
  end
  return { inCombat = InCombatLockdown(), secretDisplay = CT.SecretDisplay.Supported(), buttons = buttons }
end)

-- LT-798 (/lte check, im Kampf mit eigenem Buff, nach einem Buff-Wechsel): behalten die Knöpfe von Blizzards Containern
-- Zuschnitt und Rand nach UpdateAllAuras? Erwartet: je Knopf crop 0.08/0.92 und inset 1, Größe = abIconSize.
check("LT798.auras.containerStyle", function()
  if not CT then return { available = false, reason = "CooldownTime not loaded" } end
  local buttons = {}
  for index, entry in ipairs(CT.AuraBar.ContainerStyle()) do
    if entry.denied then
      buttons[index] = { row = entry.row, denied = true }
    else
      buttons[index] = { row = entry.row, size = plain(entry.size), inset = plain(entry.inset),
        crop = plain(entry.crop[1]) .. "/" .. plain(entry.crop[2]) .. "/" .. plain(entry.crop[3]) .. "/" .. plain(entry.crop[4]) }
    end
  end
  return { inCombat = InCombatLockdown(), restricted = plain(CT.AuraRules.Restricted()), iconSize = CT.db.abIconSize,
    buttons = buttons }
end)

-- LT-725 (/lte check, außerhalb des Kampfs, direkt nach einem Schock): je Gruppe der Leiste Start/Dauer jedes Mitglieds;
-- gleiche Werte = gemeinsame Abklingzeit (Gruppe zulässig). Nur lesbare Werte, geheime stehen als "<secret>".
check("LT725.cooldowns.groups", function()
  if not CT then return { available = false, reason = "CooldownTime not loaded" } end
  local groups = {}
  for _, entry in ipairs(CT.CooldownBar.State().entries) do
    if entry.members then
      local members = {}
      for _, spellId in ipairs(entry.members) do
        local info = C_Spell.GetSpellCooldown and C_Spell.GetSpellCooldown(spellId)
        members[#members + 1] = ("%s start=%s duration=%s"):format(plain(spellId), plain(info and info.startTime),
          plain(info and info.duration))
      end
      groups[#groups + 1] = table.concat(members, " | ")
    end
  end
  return { inCombat = InCombatLockdown(), groupCount = #groups, groups = chunked(groups) }
end)

-- LT-667 (/lte check, einmal ohne und einmal im Kampf, mit Ziel): ist die Aura-Sperre aktiv, und was sagt die Abfrage der
-- eigenen Debuffs am Ziel (Fehler, geheime Felder)? Entscheidet, ob der lesbare Pfad der Aura-Leiste im Kampf möglich wäre.
check("LT667.auras.restriction", function()
  if not CT then return { available = false, reason = "CooldownTime not loaded" } end
  local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "target", 1, "HARMFUL|PLAYER")
  return { inCombat = InCombatLockdown(), restricted = CT.AuraRules.Restricted(), targetExists = UnitExists("target"),
    queryOk = ok, hasAura = ok and aura ~= nil, spellIdSecret = ok and type(aura) == "table" and ns.IsSecret(aura.spellId),
    error = not ok and tostring(aura) or nil }
end)

-- LT-667 (/lte check, Ziel mit eigenem DoT, einmal im Kampf): Blizzards Aura-Container der Leiste. Offen: wird
-- "HARMFUL|PLAYER" angenommen, folgt der Container auf "target" dem Zielwechsel, wie groß sind Halter und Container
-- (Abstand elementSpacing), wie viele Knöpfe zeichnet Blizzard?
check("LT667.auras.container", function()
  if not CT then return { available = false, reason = "CooldownTime not loaded" } end
  local rows = {}
  for kind, row in pairs(CT.AuraBar.State().rows) do
    local container, holder = row.container, row.holder
    rows[kind] = { built = container ~= nil, failed = row.containerFailed == true, holderShown = holder and holder:IsShown(),
      holderWidth = holder and plain(holder:GetWidth()), containerWidth = container and plain(container:GetWidth()),
      containerHeight = container and plain(container:GetHeight()), children = container and container:GetNumChildren() }
  end
  return { inCombat = InCombatLockdown(), api = CustomAuraContainerGroupDefaultOptions ~= nil, rows = rows }
end)

-- LT-667 (/lte check, Leiste sichtbar, einmal im Kampf): Zustand der Lua-Symbole je Zeile (im Kampf müssen sie verborgen sein)
check("LT667.auras.barState", function()
  if not CT then return { available = false, reason = "CooldownTime not loaded" } end
  local state = CT.AuraBar.State()
  local rows = {}
  for kind, row in pairs(state.rows) do
    local buttons = {}
    for index, button in ipairs(row.buttons) do
      buttons[index] = { shown = button:IsShown(), alpha = plain(button:GetAlpha()), stacks = plain(button.stacks:GetText()) }
    end
    rows[kind] = { presets = #row.presets, buttons = buttons }
  end
  return { inCombat = InCombatLockdown(), shown = state.shown, restricted = CT.AuraRules.Restricted(), rows = rows }
end)

-- LT-668 (/lte check, Aura-Töne für Gained/Faded eingestellt, einmal ohne und einmal im Kampf): wie viele AddAuraSound-
-- Registrierungen der Client angenommen hat (registered), ob Gained/Faded vom Client gedeckt sind (covered) und der
-- Lua-Stand. Offen: spielt der Client "Removed" für eigene Buffs im Kampf, "Added" beim Zielwechsel (Debuffs auf dem
-- neuen Ziel), und gilt der Kanal (outputChannel SFX)? Hören muss es das Ohr.
check("LT668.sounds.registrations", function()
  if not CT then return { available = false, reason = "CooldownTime not loaded" } end
  local state = CT.AuraSounds.State()
  local covered, last = {}, {}
  for tag in pairs(state.covered) do covered[#covered + 1] = tag end
  table.sort(covered)
  for key, entry in pairs(state.last) do last[key] = { present = entry.present, count = entry.count } end
  return { api = C_UnitAuras ~= nil and C_UnitAuras.AddAuraSound ~= nil, inCombat = InCombatLockdown(),
    restricted = plain(CT.AuraRules.Restricted()), registered = state.registered, covered = covered, last = last,
    mute = CT.db.asMute, channel = CT.db.asChannel }
end)

-- LT-668 (/lte check): welche Auren (Voreinstellung der Klasse und eigene) die Seite Töne anbietet, mit Einstellung
check("LT668.sounds.targets", function()
  if not CT then return { available = false, reason = "CooldownTime not loaded" } end
  local list = {}
  for _, target in ipairs(CT.AuraSounds.Targets()) do
    list[#list + 1] = { key = target.key, unit = target.unit, ids = #target.ids, custom = target.custom == true,
      config = CT.AuraSounds.Config(target.key) }
  end
  return { targets = list }
end)

-- LT-668 (/lte check, außer Kampf): Ersatz für LT666.sound.fileIds. Spielt jede Datei-ID der Alarmtöne kurz (willPlay) und stoppt
-- sie. Offen: welche der 40 Dateien hat der Forever-Client? Welcher Ton es ist, zeigt nur das Hören (/lte todo).
check("LT668.sounds.fileIds", function()
  if not CT then return { available = false, reason = "CooldownTime not loaded" } end
  local sounds, missing = {}, {}
  for _, sound in ipairs(CT.AlertEffects.SOUNDS) do
    local ok, willPlay, handle = pcall(PlaySoundFile, sound.file, "Master")
    if ok and handle and StopSound then StopSound(handle) end
    sounds[#sounds + 1] = { file = sound.file, nameKey = sound.nameKey, group = sound.groupKey, ok = ok, willPlay = plain(willPlay) }
    if not (ok and willPlay) then missing[#missing + 1] = sound.file end
  end
  return { count = #sounds, missing = missing, sounds = sounds }
end)

-- LT-668 (/lte check, einmal außer und einmal im Kampf): nimmt AddAuraSound eine Datei-ID der Liste an (soundFileID, Spieler-
-- Buff 1459)? Der Test-Ton wird sofort wieder entfernt.
check("LT668.sounds.auraSoundFileId", function()
  if not CT then return { available = false, reason = "CooldownTime not loaded" } end
  if not (C_UnitAuras and C_UnitAuras.AddAuraSound and Enum.UnitAuraSoundTrigger) then return { available = false } end
  local results = {}
  for _, index in ipairs({ 1, 14, #CT.SoundList.ENTRIES }) do
    local file = CT.SoundList.ENTRIES[index].file
    local ok, id = pcall(C_UnitAuras.AddAuraSound, Enum.UnitAuraSoundTrigger.Added,
      { unitToken = "player", spellID = 1459, soundFileID = file, throttleSeconds = 1 })
    if ok and id and C_UnitAuras.RemoveAuraSound then pcall(C_UnitAuras.RemoveAuraSound, id) end
    results[#results + 1] = { file = file, ok = ok, soundId = ok and plain(id) or nil, error = not ok and tostring(id) or nil }
  end
  return { inCombat = InCombatLockdown(), results = results }
end)

-- LT-668 (/lte check, mit einem Soundpaket-Addon): ist LibSharedMedia-3.0 da, wie viele Töne liefert LSM:List("sound"), welchen
-- Typ haben die Daten (Pfad/Zahl), wie viele hängt Cooldown Time an, und nimmt AddAuraSound den ersten Pfad über soundFileName an?
check("LT668.sounds.lsm", function()
  if not CT then return { available = false, reason = "CooldownTime not loaded" } end
  local lsm = LibStub and LibStub("LibSharedMedia-3.0", true)
  if not lsm then return { present = false } end
  local names = lsm:List("sound")
  local types, first = {}, nil
  for _, name in ipairs(names) do
    local data = lsm:Fetch("sound", name, true)
    types[type(data)] = (types[type(data)] or 0) + 1
    if type(data) == "string" and name ~= "None" then first = first or data end
  end
  local ok, id
  if first and C_UnitAuras and C_UnitAuras.AddAuraSound then
    ok, id = pcall(C_UnitAuras.AddAuraSound, Enum.UnitAuraSoundTrigger.Added,
      { unitToken = "player", spellID = 1459, soundFileName = first, throttleSeconds = 1 })
    if ok and id and C_UnitAuras.RemoveAuraSound then pcall(C_UnitAuras.RemoveAuraSound, id) end
  end
  return { present = true, count = #names, types = types, appended = #CT.AlertEffects.SOUNDS - #CT.SoundList.ENTRIES,
    firstPath = first, auraSoundOk = ok, auraSoundId = plain(id) }
end)

-- LT-663 (/lte check außerhalb des Kampfes mit Blitzschlagschild drauf, dann im Kampf): Blizzards Knopf, Abdeck-Symbol,
-- Halter und Warn-Symbol je Regel mit Sichtbarkeit, Ebene, Schicht und Mitte. Erwartet ohne Kampf mit Schild: Knopf
-- shown, Abdeck-Symbol visible über der Warnung (höhere Ebene, gleiche Mitte); im Kampf Fehler beim Knopf (gesperrt)
check("LT663.auras.coverState", function()
  if not CT then return { available = false, reason = "CooldownTime not loaded" } end
  local rules = {}
  for _, rule in ipairs(CT.AuraAlerts.State().rules) do
    if rule.container then rules[#rules + 1] = { id = rule.id, active = plain(rule.active), cover = rule.cover } end
  end
  return { inCombat = InCombatLockdown(), restricted = plain(CT.AuraAlerts.State().restricted), rules = rules }
end)

-- Abstandsanzeige /lt range (im Raid nahe Mitspielern, einmal ohne und einmal im Kampf): welche Quelle liefert
-- Abstände zu raid1-5? UnitDistanceSquared (squared, checked), UnitPosition, UnitInRange, CheckInteractDistance 1-4
-- (10/11/28 yd), C_Item.IsItemInRange mit Gegenständen fester Reichweite (Leinenverband 15 yd). Erwartet:
-- mindestens eine Quelle mit lesbaren Werten; "<secret>" oder Fehler zeigen, was gesperrt ist
local RANGE_ITEMS = { linenBandage = 1251 }
check("LT713.range.sources", function()
  local function rangeProbe(fn, ...)
    if not fn then return "missing" end
    local result = { pcall(fn, ...) }
    if not result[1] then return "error: " .. tostring(result[2]) end
    local out = {}
    for index = 2, #result do out[#out + 1] = plain(result[index]) end
    return table.concat(out, ",")
  end
  local units = {}
  for index = 1, 5 do
    local unit = (IsInRaid() and "raid" or "party") .. index
    if UnitExists(unit) and not UnitIsUnit(unit, "player") then
      local entry = { unit = unit, distanceSquared = rangeProbe(UnitDistanceSquared, unit),
        position = rangeProbe(_G.UnitPosition, unit), inRange = rangeProbe(_G.UnitInRange, unit), items = {} }
      for slot = 1, 4 do entry["interact" .. slot] = rangeProbe(CheckInteractDistance, unit, slot) end
      for name, itemID in pairs(RANGE_ITEMS) do
        entry.items[name] = rangeProbe(C_Item and C_Item.IsItemInRange, itemID, unit)
      end
      units[#units + 1] = entry
    end
  end
  return { inCombat = InCombatLockdown(), player = rangeProbe(_G.UnitPosition, "player"), units = units }
end)

-- Cooldown Time Zauberbuch-Auswahl: gibt es GetSpellBaseCooldown (nicht in Blizzards API-Doku) und liefert es Werte?
-- Erwartet: available true, Erdschock (8042) etwa 6000 ms, Blitzschlag (403) 0. Ohne die Funktion listet die Auswahl
-- auch Zauber ohne Abklingzeit
check("LT717.ct.baseCooldown", function()
  local fn = _G.GetSpellBaseCooldown
  if not fn then return { available = false } end
  local values = {}
  for _, spellId in ipairs({ 8042, 403, 16190, 2825 }) do
    local ok, ms, gcd = pcall(fn, spellId)
    values[tostring(spellId)] = ok and (plain(ms) .. "/" .. plain(gcd)) or ("error: " .. tostring(ms))
  end
  return { available = true, values = values }
end)

-- LT-720 (/lte check, Forever, Enhancement-Schamane, einmal ohne und einmal im Kampf mit 0-5 Stapeln Waffe des Mahlstroms):
-- Container der Stapel-Auren gebaut, Knöpfe je Stufe (1-5 und Max, je 1), Halter im Kampf sichtbar (holderAlpha 1),
-- ohne Sperre Lua-Schichten = Stapel. Sehen muss es das Auge.
local spriteProbe  -- eine Probe-Textur für alle Läufe
check("LT720.sprites.slots", function()
  if not CT or not CT.StackAuras then return { available = false, reason = "CooldownTime not loaded" } end
  local state = CT.StackAuras.State()
  -- GetTexture liefert im Spiel nur eine Datei-ID: Vergleich mit einer Probe-Textur auf dem erwarteten Pfad zeigt, ob
  -- die Einstellung (Thema/Stil/Form) in der Lua- und Container-Schicht angekommen ist
  spriteProbe = spriteProbe or UIParent:CreateTexture()
  for _, aura in ipairs(state.auras) do
    aura.expectedPath = CT.AuraSprites.Path(aura.theme, aura.style, aura.layout, 1)
    spriteProbe:SetTexture(aura.expectedPath)
    local expected = spriteProbe:GetTexture()
    aura.luaMatches = not ns.IsSecret(aura.luaPath) and aura.luaPath == expected
    -- Container-Schicht: Pfad der Stufe, deren Knopf gelesen wurde (nicht immer Stufe 1)
    spriteProbe:SetTexture(CT.AuraSprites.Path(aura.theme, aura.style, aura.layout, aura.slotStep or 1))
    aura.slotMatches = (ns.IsSecret(aura.slotPath) and "<secret>") or aura.slotPath == spriteProbe:GetTexture()
    aura.luaPath, aura.slotPath = plain(aura.luaPath), plain(aura.slotPath)
  end
  spriteProbe:Hide()
  return { available = state.available, built = state.built, failed = state.failed, enabled = state.enabled,
    restricted = plain(state.restricted), inCombat = InCombatLockdown(), holderAlpha = state.holderAlpha, auras = state.auras }
end)

-- LT-720 (/lte check, Einstellungsseite Auren offen): welche Bilder die Vorschau der Stapel-Auren wirklich zeigt.
-- visible = Datei-IDs der sichtbaren Texturen; expected = Datei-IDs der Bilder, die zur gespeicherten Auswahl gehören
-- (Stufen 1..5 und Max). Weicht visible ab, zeigt die Vorschau eine andere Form als die gewählte.
check("LT720.sprites.preview", function()
  if not CT or not CT.StackAuraPreview then return { available = false, reason = "CooldownTime not loaded" } end
  spriteProbe = spriteProbe or UIParent:CreateTexture()
  local result = {}
  for _, box in ipairs(CT.StackAuraPreview.State()) do
    local rule
    for _, candidate in ipairs(CT.StackAuras.Rules()) do if candidate.id == box.id then rule = candidate end end
    local theme, style, layout = CT.StackAuras.Theme(rule), CT.StackAuras.Style(rule), CT.StackAuras.Layout(rule)
    local expected = {}
    for _, step in ipairs({ 1, 2, 3, 4, 5, "Max" }) do
      spriteProbe:SetTexture(CT.AuraSprites.Path(theme, style, layout, step))
      expected[#expected + 1] = step .. "=" .. plain(spriteProbe:GetTexture())
    end
    local visible = {}
    for _, path in ipairs(box.visiblePaths) do visible[#visible + 1] = plain(path) end
    result[#result + 1] = { id = box.id, theme = theme, style = style, layout = layout, stacks = box.stacks,
      shown = box.visible, expected = table.concat(expected, " "), visible = table.concat(visible, " "),
      db = plain(CT.db and CT.db.saLayout[box.id]) }
  end
  spriteProbe:Hide()
  return { boxes = result }
end)

-- LT-756 (/lte check, Forever, Schamane): welche Spell-IDs der Alarm-Regeln und der Abklingzeit-Leiste der Client nicht
-- kennt (kein Symbol, sonst Fragezeichen). missing = "Regel/Eintrag: ID" ohne Symbol; noIcon = Regeln bzw. Einträge,
-- bei denen keine ID ein Symbol hat (Regel: dann gilt rule.icon, sonst Fragezeichen).
check("LT756.ct.icons", function()
  if not CT then return { available = false, reason = "CooldownTime not loaded" } end
  local getTexture = C_Spell and C_Spell.GetSpellTexture
  if not getTexture then return { available = false, reason = "C_Spell.GetSpellTexture missing" } end
  local missing, noIcon = {}, {}
  local function scan(label, ids)
    local any = false
    for _, spellId in ipairs(ids) do
      if getTexture(spellId) then any = true else missing[#missing + 1] = label .. ": " .. spellId end
    end
    if not any then noIcon[#noIcon + 1] = label end
  end
  local ruleIcons = {}  -- Symbol, das die Anzeige nimmt (nil = Fragezeichen)
  for _, rule in ipairs(CT.AuraRules.ForPlayer()) do
    scan("rule " .. rule.id, rule.spellIDs)
    ruleIcons[#ruleIcons + 1] = rule.id .. "=" .. plain(CT.AuraRules.Icon(rule))
  end
  for _, ranks in ipairs(CT.ClassSets.ForPlayer("cooldowns")) do
    scan("cooldown " .. ranks[1], ranks)
  end
  local bar = {}  -- Einträge der Leiste (auch eigene, Schmuck) mit Symbol ja/nein
  for _, entry in ipairs(CT.CooldownBar.State().entries) do
    local texture
    if entry.kind == "spell" then
      texture = getTexture(entry.id)
    elseif entry.kind == "slot" then
      texture = GetInventoryItemTexture and GetInventoryItemTexture("player", entry.id)
    else
      texture = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(entry.id)
    end
    bar[#bar + 1] = entry.kind .. " " .. plain(entry.id) .. (texture and "" or " NO ICON")
  end
  return { missing = chunked(missing), noIcon = chunked(noIcon), ruleIcons = chunked(ruleIcons), bar = chunked(bar) }
end)

-- LT-754 (/lte check, Forever, Schamane mit Shaman Time Forever, Blitzschlag/Feuernova auf Blizzards Leisten):
-- Leuchten auf der Aktionsleiste. Alle vier lesen nur ActionGlow.State().
local function actionGlowState()
  if not CT or not CT.ActionGlow then return nil end
  return CT.ActionGlow.State()
end
local actionBlocked = 0  -- ADDON_ACTION_BLOCKED seit dem Laden (Versetzen der Halter im Kampf)
ns.RegisterEvent("ADDON_ACTION_BLOCKED", function() actionBlocked = actionBlocked + 1 end)

-- Spell-IDs, die Blizzards Proc-Leuchten zuletzt gemeldet hat (SPELL_ACTIVATION_OVERLAY_GLOW_SHOW). Erwartet: bei
-- Procs wie Waffe des Mahlstroms die ID des Zaubers, der dann nur Blizzards Leuchten zeigt
check("LT754.glow.nativeOverlay", function()
  local state = actionGlowState()
  if not state then return { available = false, reason = "CooldownTime not loaded" } end
  return { overlaySeen = state.overlaySeen, overlayApi = C_SpellActivationOverlay ~= nil }
end)

-- Je Regel mit Leuchten: gewählter Zauber, Name, Ränge im Zauberbuch, gefundene Knöpfe. Erwartet: maelstrom ->
-- Blitzschlag mit allen gelernten Rängen und je Leistenplatz ein Knopf (z.B. ActionButton1)
check("LT754.glow.findButtons", function()
  local state = actionGlowState()
  if not state then return { available = false, reason = "CooldownTime not loaded" } end
  local rules = {}
  for _, rule in ipairs(state.rules) do
    local buttons = {}
    for _, slot in ipairs(rule.slots) do buttons[#buttons + 1] = plain(slot.button) end
    rules[#rules + 1] = { id = rule.id, spell = plain(rule.spell), name = plain(rule.name), ranks = rule.ranks,
      buttons = buttons, failed = rule.failed }
  end
  local getName = C_Spell and C_Spell.GetSpellName or function() return nil end
  -- Rohe Belegung der Blizzard-Leisten (wie Blizzards ActionButtonUtil): Leiste 1 komplett, sonst nur Zauber;
  -- zeigt, warum ein Knopf nicht gefunden wird, und die Forever-IDs (z.B. Feuernova als Rune)
  local bar1, spells = {}, {}
  local prefixes = ActionButtonUtil and ActionButtonUtil.ActionBarButtonNames or { "ActionButton" }
  for _, prefix in ipairs(prefixes) do
    for index = 1, NUM_ACTIONBAR_BUTTONS or 12 do
      local button = _G[prefix .. index]
      if button then
        local slot = button.action
        local kind, id, subType = nil, nil, nil
        if type(slot) == "number" and GetActionInfo then kind, id, subType = GetActionInfo(slot) end
        local line = prefix .. index .. " slot=" .. plain(slot) .. " " .. plain(kind) .. "/" .. plain(subType) .. " "
          .. plain(id) .. " "
          .. plain(type(id) == "number" and not ns.IsSecret(id) and getName(id) or nil)
          .. " visible=" .. plain(button:IsVisible())
        if prefix == "ActionButton" then bar1[#bar1 + 1] = line end
        if not ns.IsSecret(kind) and kind == "spell" and prefix ~= "ActionButton" then spells[#spells + 1] = line end
      end
    end
  end
  return { baseNames = { lightningBolt = plain(getName(403)), fireNova = plain(getName(408345)) }, rules = rules,
    bar1 = bar1, otherSpells = spells, prefixes = #prefixes }
end)

-- Im Kampf mit 5 Stapeln: Halter über dem Knopf (Mitte gleich der Knopfmitte, holderAlpha 1, holderVisible true)
check("LT754.glow.containerAnchor", function()
  local state = actionGlowState()
  if not state then return { available = false, reason = "CooldownTime not loaded" } end
  local slots = {}
  for _, rule in ipairs(state.rules) do
    for _, slot in ipairs(rule.slots) do
      slots[#slots + 1] = { rule = rule.id, button = plain(slot.button), container = slot.container,
        alpha = plain(slot.holderAlpha), shown = plain(slot.holderShown), visible = plain(slot.holderVisible),
        holder = plain(slot.holderX) .. "," .. plain(slot.holderY), at = plain(slot.buttonX) .. "," .. plain(slot.buttonY) }
    end
  end
  return { inCombat = state.inCombat, restricted = plain(state.restricted), slots = slots }
end)

-- Leiste im Kampf wechseln (z.B. Seite umschalten): Versetzen der Halter im Kampf. Erwartet: failures 0, blocked 0
check("LT754.glow.combatReanchor", function()
  local state = actionGlowState()
  if not state then return { available = false, reason = "CooldownTime not loaded" } end
  return { attempts = state.reanchorAttempts, failures = state.reanchorFailures, missing = state.reanchorMissing,
    blocked = actionBlocked, inCombat = state.inCombat }
end)

-- LT-740 (Real Pickup Forever): Währung "Angelaufener Lorenhallreal" / "Tarnished Undermine Real" finden. Liest die
-- Währungsliste ohne Kategorien aufzuklappen (zugeklappte Reals tauchen evtl. nicht auf: dann Kategorie öffnen, erneut prüfen).
-- Erwartet: mindestens ein Treffer mit id (aus currencyID oder Link); name und id für den Addon-Code notieren.
local REAL_PATTERNS = { "real", "lorenhall", "undermine" }
local function nop() end

local function isRealName(name)
  if type(name) ~= "string" or ns.IsSecret(name) then return false end
  name = name:lower()
  for _, pattern in ipairs(REAL_PATTERNS) do
    if name:find(pattern, 1, true) then return true end
  end
  return false
end

check("LT740.reals.currency", function()
  local currencyApi = C_CurrencyInfo
  if not (currencyApi and currencyApi.GetCurrencyListSize and currencyApi.GetCurrencyListInfo) then return { available = false } end
  local matches, size = {}, currencyApi.GetCurrencyListSize()
  for index = 1, size do
    local ok, info = pcall(currencyApi.GetCurrencyListInfo, index)
    if ok and type(info) == "table" and isRealName(info.name) then
      -- pcall liefert bei Fehler den Fehlertext: der darf nicht als Link oder ID im Log landen
      local okLink, link = pcall(currencyApi.GetCurrencyListLink or nop, index)
      if not okLink then link = nil end
      local okId, fromLink = pcall(link and currencyApi.GetCurrencyIDFromLink or nop, link)
      if not okId then fromLink = nil end
      matches[#matches + 1] = { index = index, name = plain(info.name), currencyID = plain(info.currencyID),
        idFromLink = plain(fromLink), link = plain(link), quantity = plain(info.quantity), isHeader = plain(info.isHeader) }
    end
  end
  return { available = true, listSize = size, matches = matches }
end)

-- LT-740: Tageswechsel des Servers; resetClock = Uhrzeit des nächsten Resets in der Ortszeit des Rechners (date)
check("LT740.reals.reset", function()
  local secs = C_DateAndTime and C_DateAndTime.GetSecondsUntilDailyReset and C_DateAndTime.GetSecondsUntilDailyReset()
  local now = GetServerTime and GetServerTime()
  local clock = type(secs) == "number" and type(now) == "number" and date("%Y-%m-%d %H:%M", now + secs) or nil
  return { secondsUntilReset = plain(secs), serverTime = plain(now), resetClockLocal = clock,
    resetClockLocalHm = clock and clock:sub(-5) }
end)

-- LT-806: Schiffs- und Zeppelin-Pins auf der Minimap: aktiv, wie viele Anleger als Kandidaten, wie viele gezeigt, wie
-- weit der nächste weg ist (nur öffentliche Funktionen von TransportMinimap und Transports)
check("LT806.transport.minimap", function()
  local state = ns.TransportMinimap.State()
  local docks = 0
  for _ in pairs(ns.Transports.Data().docks) do docks = docks + 1 end
  return { enabled = plain(state.enabled), candidates = plain(state.candidates), shown = plain(state.shown),
    nearestYards = plain(state.nearestYards), learnedDocks = docks, available = plain(ns.Transports.IsAvailable()) }
end)

-- Weltkarte offen: Symbole der gelernten Anleger auf der gezeigten Karte (andere Zonen rechnet MapPins um)
check("LT806.transport.worldmap", function()
  local map = _G.WorldMapFrame
  local mapID = map and map.GetMapID and map:GetMapID()
  local points = type(mapID) == "number" and not ns.IsSecret(mapID) and ns.TransportWorldMap.PointsOn(mapID) or {}
  return { shown = plain(map and map:IsShown()), mapID = plain(mapID), stitched = plain(ns.MapCompat.Stitched()),
    points = #points }
end)
