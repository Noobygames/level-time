-- Schlachtfeld-Warteschlangen von Gilde und Freunden (LT-631) über den Nachrichten-Bus (LevelTimer_Core/Lib/Comm.lua,
-- Thema und Format: Lib/QueueMessage.lua). In der Gilde gehen unsere Nachrichten zusätzlich im Format von Fojji Core
-- hinaus (Lib/CommFojji.lua), Fojji-Nutzer erscheinen hier wie Battle-Time-Nutzer.
--   Teilen (bgShareQueueGuild, bgShareQueueFriends, beide aus): die eigenen Warteschlangen (BattlegroundStatus.Queues)
--   an GUILD bzw. per WHISPER an Freunde online (C_FriendList, höchstens MAX_FRIENDS), nur unser Format. Gesendet wird
--   HOLD Sekunden nach einer Änderung (mehrere Änderungen ergeben eine Nachricht), alle KEEP Sekunden erneut, solange
--   man wartet, und einmal leer, wenn man in keiner mehr ist. Einladung, Betreten und Ablehnen gehen sofort hinaus
--   (Hook auf AcceptBattlefieldPort, alle Flavors); nie im Kampf, in Instanzen oder im Schlachtfeld (Forever sperrt
--   Addon-Nachrichten dort).
--   Anzeigen (bgShowGroupQueue, an; nur mit der Schlachtfeld-Anzeige): Hörer auf GUILD und WHISPER (nur von Freunden).
--   Ton (bgGroupQueueSound, aus; LT-644): einmal, wenn jemand einer Schlange beitritt, in der man selbst wartet.
--   Filter bgGroupQueueOnlyMine (aus) und eigenes Fenster bgGroupQueueWindow (aus): UI/BattlegroundGroupQueueLines.lua und
--   UI/BattlegroundGroupQueueWindow.lua.
--   Einträge verfallen nach STALE Sekunden ohne Nachricht, beim Offline-Text des Clients (ERR_FRIEND_OFFLINE_S) sofort.
local _, ns = ...

ns.RegisterDefaults({
  settings = {
    bgShareQueueGuild = false,
    bgShareQueueFriends = false,
    bgShowGroupQueue = true,
    bgGroupQueueSound = false,
    bgGroupQueueOnlyMine = false,
  },
})

local GroupQueue = {}
ns.BattlegroundGroupQueue = GroupQueue

local QueueMessage = ns.QueueMessage
local Status = ns.BattlegroundStatus
local TOPIC = QueueMessage.TOPIC
local TICK_SECONDS = 1
local HOLD = 2           -- Sekunden nach einer Änderung bis zum Senden
local KEEP = 75          -- erneut senden, solange man wartet
local STALE = 180        -- fremder Eintrag ohne neue Nachricht verfällt
local OWN_MARK_SECONDS = 15  -- eigenes Betreten/Ablehnen bleibt so lange in den Nachrichten
local SHOW = { pop = 150, ["in"] = 10, out = 5 }  -- so lange stehen fremde Einladungen (ohne Restzeit) und Marken
local POP_GRACE = 3      -- Laufzeit der Nachricht zur Restzeit einer Einladung
local MAX_MATES = 60
local MAX_FRIENDS = 20
local GUILD, WHISPER = "GUILD", "WHISPER"
local JOIN_SOUND = SOUNDKIT and SOUNDKIT.MAP_PING or 3175

local mates = {}         -- [Name] = { name, class, at, queues = { { key, began } }, marks = { [key] = { state, at, ends } } }
local ownMarks = {}      -- [key] = { state, at }
local ownPops = {}       -- [key] = true: Einladungen beim letzten Lesen
local said, saidAt, sendAt = "", nil, nil
local sentTo = {}        -- Kanäle der letzten nicht leeren Nachricht: { guild, friends, friendNames }
local listening = false
local events = ns.NewEventGroup()

local function sharing()
  return ns.db ~= nil and (ns.db.bgShareQueueGuild == true or ns.db.bgShareQueueFriends == true)
end

local function showing()
  return ns.db ~= nil and ns.db.bgDisplay == true and ns.db.bgShowGroupQueue == true
end

local function shortName(sender)
  return sender:match("^([^%-]+)") or sender
end

local function isFriend(sender)
  if not (C_FriendList and C_FriendList.GetFriendInfo) then return false end
  return C_FriendList.GetFriendInfo(sender) ~= nil or C_FriendList.GetFriendInfo(shortName(sender)) ~= nil
end

local function playerClass()
  local _, class = UnitClass("player")
  return not ns.IsSecret(class) and type(class) == "string" and class:match("^%u+$") or nil
end

---------------------------------------------------------------- fremde Warteschlangen
-- Wartet der Spieler selbst im Schlachtfeld key? (Schlüssel aus Lib/QueueMessage.lua)
function GroupQueue.WaitingFor(key)
  for _, queue in ipairs(Status.Queues()) do
    if QueueMessage.KeyFor(queue.name) == key then return true end
  end
  return false
end

-- Ton, wenn mate (neu gehört) einer Schlange beitritt, in der wir selbst warten; old = vorheriger Stand desselben Spielers
local function playJoinSound(mate, old)
  if not (ns.db.bgGroupQueueSound and PlaySound) then return end
  local known = {}
  for _, queue in ipairs(old and old.queues or {}) do known[queue.key] = true end
  for _, queue in ipairs(mate.queues) do
    if not known[queue.key] and GroupQueue.WaitingFor(queue.key) then
      PlaySound(JOIN_SOUND)
      return
    end
  end
end

local function count()
  local total = 0
  for _ in pairs(mates) do total = total + 1 end
  return total
end

local function prune(now)
  for name, mate in pairs(mates) do
    for key, mark in pairs(mate.marks) do
      if now >= (mark.ends or (mark.at + SHOW[mark.state])) then mate.marks[key] = nil end
    end
    if now - mate.at > STALE or (#mate.queues == 0 and not next(mate.marks)) then mates[name] = nil end
  end
end

local function heard(payload, sender, channel)
  if channel ~= GUILD and channel ~= WHISPER then return end
  if channel == WHISPER and not isFriend(sender) then return end
  local model = QueueMessage.Parse(payload)
  if not model then return end
  local name, now = shortName(sender), GetTime()
  -- uns selbst nie zeigen (z. B. Fojji Core auf demselben Charakter, Realm-Schreibweise weicht ab)
  -- in WoW Forever trägt der Absender den Nachnamen mit ("Nerzal Ontwitch"); gleiche Vornamen sind andere Spieler
  local full = ns.Client.FullName and ns.Client.FullName("player")
  if not full then  -- ältere Basis ohne FullName: nur der Vorname ist vergleichbar
    if name:match("^%S+") == UnitName("player") then return end
  elseif name == full or name == UnitName("player") then
    return
  end
  local old = mates[name]
  local mate = { name = name, class = model.class, at = now, queues = {}, marks = {} }
  for _, entry in ipairs(model.entries) do
    if entry.state == "queued" then
      table.insert(mate.queues, { key = entry.key, began = now - entry.seconds })
    else
      -- eine Einladung behält ihre Uhr, Betreten oder Ablehnen beginnt neu
      local was = old and old.marks[entry.key]
      local mark = was and was.state == entry.state and was or { state = entry.state, at = now }
      if entry.state == "pop" and entry.seconds > 0 then mark.ends = now + entry.seconds + POP_GRACE end
      mate.marks[entry.key] = mark
    end
  end
  -- Betreten/Ablehnen bleibt seine Sekunden stehen, auch wenn die nächste Nachricht es weglässt
  for key, mark in pairs(old and old.marks or {}) do
    if not mate.marks[key] and mark.state ~= "pop" and now - mark.at < SHOW[mark.state] then mate.marks[key] = mark end
  end
  if #mate.queues == 0 and not next(mate.marks) then
    mates[name] = nil
    return
  end
  if not old and count() >= MAX_MATES then
    prune(now)
    if count() >= MAX_MATES then return end
  end
  ns.Debug("bgqueue", "heard %s via %s: %s", name, channel, payload)
  playJoinSound(mate, old)
  mates[name] = mate
end

-- Offline-Zeile des Clients ("%s has gone offline.", in Retail mit Spieler-Link)
local offlineFormats
events.Add("CHAT_MSG_SYSTEM", nil, function(text)
  if ns.IsSecret(text) or type(text) ~= "string" then return end
  offlineFormats = offlineFormats or ns.ChatPatterns.CompileGlobals({ "ERR_FRIEND_OFFLINE_S" })
  local args = ns.ChatPatterns.MatchAny(text, offlineFormats)
  local name = args and args[1]
  if not name then return end
  name = shortName(name:match("|h%[?([^%]|]+)%]?|h") or name)
  if mates[name] then
    ns.Debug("bgqueue", "%s went offline", name)
    mates[name] = nil
  end
end)

local function setListening(wanted)
  if wanted == listening then return end
  listening = wanted
  events.SetActive(wanted)
  if wanted then
    ns.Comm.Listen(TOPIC, heard, { guild = true, whisper = true })
  else
    ns.Comm.Unlisten(TOPIC, heard)
    mates = {}
  end
end

-- Fremde Warteschlangen: { { name, class, key, state, seconds } }; seconds = Wartezeit (queued, zählt hoch) bzw.
-- Restzeit der Einladung (pop, nil = unbekannt); Einladungen zuerst, dann die längste Wartezeit, dann Name
function GroupQueue.Others()
  local list, now = {}, GetTime()
  if not listening then return list end
  prune(now)
  for _, mate in pairs(mates) do
    for key, mark in pairs(mate.marks) do
      table.insert(list, { name = mate.name, class = mate.class, key = key, state = mark.state,
        seconds = mark.ends and math.max(0, mark.ends - POP_GRACE - now) or nil })
    end
    for _, queue in ipairs(mate.queues) do
      table.insert(list, { name = mate.name, class = mate.class, key = queue.key, state = "queued", seconds = now - queue.began })
    end
  end
  table.sort(list, function(a, b)
    if (a.state == "pop") ~= (b.state == "pop") then return a.state == "pop" end
    local waitA, waitB = a.seconds or 0, b.seconds or 0
    if waitA ~= waitB then return waitA > waitB end
    if a.name ~= b.name then return a.name < b.name end
    return a.key < b.key
  end)
  return list
end

---------------------------------------------------------------- eigene Warteschlangen teilen
-- Eigener Stand als QueueMessage-Modell; merkt Einladungen, die ohne Antwort verschwanden (betreten oder verfallen)
local function ownModel(now)
  local model = { class = playerClass(), entries = {} }
  local pops = {}
  for _, queue in ipairs(Status.Queues()) do
    local key = QueueMessage.KeyFor(queue.name)
    if key and queue.ready then
      pops[key] = true
      -- schon beantwortet (Hook): die Marke ersetzt die Einladung, auch wenn der Client sie noch kurz zeigt
      if not ownMarks[key] then table.insert(model.entries, { key = key, state = "pop", seconds = queue.seconds }) end
    elseif key then
      table.insert(model.entries, { key = key, state = "queued", seconds = queue.waited })
    end
  end
  for key in pairs(ownPops) do
    if not pops[key] and not ownMarks[key] then
      ownMarks[key] = { state = Status.IsInBattleground() and "in" or "out", at = now }
    end
  end
  ownPops = pops
  for key, mark in pairs(ownMarks) do
    if now - mark.at >= OWN_MARK_SECONDS then
      ownMarks[key] = nil
    else
      table.insert(model.entries, { key = key, state = mark.state, seconds = 0 })
    end
  end
  return model
end

-- Namen, denen wir gerade geflüstert haben (Name -> GetTime()); deren "Kein Spieler namens ..." blendet der Filter aus
local whispered = {}
local WHISPER_ERROR_WINDOW = 10
local notFoundFormats
local function hideWhisperError(_, _, text)
  if ns.IsSecret(text) or type(text) ~= "string" then return false end
  notFoundFormats = notFoundFormats or ns.ChatPatterns.CompileGlobals({ "ERR_CHAT_PLAYER_NOT_FOUND_S" })
  local args = ns.ChatPatterns.MatchAny(text, notFoundFormats)
  local at = args and args[1] and whispered[shortName(args[1])]
  return at ~= nil and GetTime() - at <= WHISPER_ERROR_WINDOW
end
-- Filter nur WHISPER_ERROR_WINDOW Sekunden nach dem letzten Flüstern am Chat: Blizzard liest die Rückgabe jedes Filters
-- (ChatFrameFilters.lua ProcessFilters), danach läuft der Chat-Handler verunreinigt und speichert die Zeile so; beim
-- Melden eines Spielers (PLAYER_REPORT_SUBMITTED, RemoveMessagesByPredicate) bricht Blizzard dann am geheimen lineID ab
local filterUntil  -- GetTime(), bis zu der der Filter hängt; nil = nicht angemeldet
local function setWhisperFilter(on)
  local change = on and (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter or ChatFrame_AddMessageEventFilter)
    or (ChatFrameUtil and ChatFrameUtil.RemoveMessageEventFilter or ChatFrame_RemoveMessageEventFilter)
  if change then change("CHAT_MSG_SYSTEM", hideWhisperError) end
end

local function removeWhisperFilterWhenDue()
  if not filterUntil then return end
  local left = filterUntil - GetTime()
  if left > 0 then return C_Timer.After(left, removeWhisperFilterWhenDue) end
  filterUntil = nil
  setWhisperFilter(false)
end

local function addWhisperFilter()
  local due = filterUntil
  filterUntil = GetTime() + WHISPER_ERROR_WINDOW
  if due then return end
  setWhisperFilter(true)
  C_Timer.After(WHISPER_ERROR_WINDOW, removeWhisperFilterWhenDue)
end

-- Freunde online (Namen), höchstens MAX_FRIENDS
local function onlineFriends()
  local names = {}
  if not (C_FriendList and C_FriendList.GetNumFriends and C_FriendList.GetFriendInfoByIndex) then return names end
  for index = 1, C_FriendList.GetNumFriends() or 0 do
    local info = C_FriendList.GetFriendInfoByIndex(index)
    if type(info) == "table" and not ns.IsSecret(info.connected) and info.connected
      and type(info.name) == "string" and not ns.IsSecret(info.name) then
      table.insert(names, info.name)
      if #names >= MAX_FRIENDS then break end
    end
  end
  return names
end

local function blocked()
  local inInstance = IsInInstance()
  return ns.InCombat() or (not ns.IsSecret(inInstance) and inInstance == true)
end

-- Nachricht senden; false = später erneut versuchen
local function send(payload, empty)
  local toGuild = (empty and sentTo.guild or not empty and ns.db.bgShareQueueGuild) and IsInGuild()
  local toFriends = empty and sentTo.friends or not empty and ns.db.bgShareQueueFriends
  if toGuild and not ns.Comm.Send(TOPIC, payload, GUILD) then return false end
  local friendNames = {}
  if toFriends then
    for _, name in ipairs(onlineFriends()) do
      addWhisperFilter()
      whispered[shortName(name)] = GetTime()
      ns.Comm.Send(TOPIC, payload, WHISPER, name)
      table.insert(friendNames, name)
    end
  end
  -- ein abgeschalteter Kanal, der unsere Schlangen kannte, erfährt einmal "keine Schlange mehr" (sonst bis STALE sichtbar)
  if not empty and sentTo.guild and not toGuild and IsInGuild() then
    ns.Comm.Send(TOPIC, QueueMessage.Build({ class = playerClass() }), GUILD)
  end
  -- ebenso die Freunde, denen zuletzt etwas gesagt wurde
  if not empty and sentTo.friends and not toFriends then
    local goodbye = QueueMessage.Build({ class = playerClass() })
    for _, name in ipairs(sentTo.friendNames or {}) do
      addWhisperFilter()
      whispered[shortName(name)] = GetTime()
      ns.Comm.Send(TOPIC, goodbye, WHISPER, name)
    end
  end
  sentTo = empty and {} or { guild = toGuild, friends = toFriends, friendNames = friendNames }
  ns.Debug("bgqueue", "sent %s", payload)
  return true
end

local function flush(now, model, signature)
  if not sendAt or now < sendAt then return end
  if blocked() then
    sendAt = now + HOLD
    return
  end
  local empty = signature == ""
  if send(QueueMessage.Build(empty and { class = model.class } or model), empty) then
    said, saidAt, sendAt = signature, now, nil
  else
    sendAt = now + HOLD
  end
end

-- Einladung, Betreten oder Ablehnen ist neu gegenüber dem zuletzt Gesagten
local function urgent(model)
  for _, entry in ipairs(model.entries) do
    if entry.state ~= "queued" and not said:find(entry.state .. ":" .. entry.key, 1, true) then return true end
  end
  return false
end

function GroupQueue.Tick()
  local now = GetTime()
  setListening(showing())
  local model = ownModel(now)
  local signature = sharing() and QueueMessage.Signature(model) or ""
  if Status.IsInBattleground() then
    -- drinnen geht nichts hinaus; wer den Eintrag kannte, lässt ihn verfallen
    said, sendAt = "", nil
    return
  end
  if signature ~= said then
    if urgent(model) then sendAt = now else sendAt = sendAt or now + HOLD end
  elseif signature ~= "" and saidAt and now - saidAt >= KEEP then
    sendAt = sendAt or now
  else
    sendAt = nil  -- geändert und zurück, bevor etwas gesagt wurde
  end
  flush(now, model, signature)
end

-- Antwort auf eine Einladung: sofort sagen, solange noch Zeit bis zum Ladebildschirm ist
local function answered(index, accept)
  if not sharing() or ns.IsSecret(accept) then return end
  local _, name = GetBattlefieldStatus(index)
  local key = QueueMessage.KeyFor(name)
  if not key then return end
  ownMarks[key] = { state = accept and "in" or "out", at = GetTime() }
  ownPops[key] = nil
  GroupQueue.Tick()
end

if hooksecurefunc and AcceptBattlefieldPort then
  hooksecurefunc("AcceptBattlefieldPort", function(index, accept) ns.SafeCall(answered, index, accept) end)
end

ns.Every(TICK_SECONDS, GroupQueue.Tick, function() return sharing() or showing() or listening or said ~= "" end)
ns.RegisterApply(function() setListening(showing()) end)
