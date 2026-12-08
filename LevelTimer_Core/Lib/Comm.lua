-- Gemeinsamer Nachrichten-Bus für Addon-Nachrichten (LT-629), eingebettet je Addon:
--   Comm.Listen(topic, fn, opts)  fn(payload, sender, channel) für ein Thema; opts.guild / opts.whisper melden die
--                                 Kanäle GUILD / WHISPER an (Opt-in: ohne angemeldeten Hörer wird dort nichts
--                                 angenommen, Gruppenkanäle immer). Erst der erste Hörer meldet Präfixe und
--                                 CHAT_MSG_ADDON an (aus geschaltete Funktionen registrieren nichts).
--   Comm.Unlisten(topic, fn)
--   Comm.Send(topic, payload, channel, target)  Text an GUILD/PARTY/RAID/INSTANCE_CHAT/WHISPER (channel nil = Gruppe);
--                                 false bei ungültigen oder geheimen Werten, ohne Kanal und im Schlachtfeld (Forever
--                                 sperrt Addon-Nachrichten dort). Lange Texte werden gestückelt.
--   Comm.RegisterCodec(codec)     fremdes Format an der Grenze übersetzen (LevelTimer_Core/Lib/CommFojji.lua): Hörer
--                                 sehen nur unser Thema und unseren Text.
-- Drahtformat (eigenes Präfix PREFIX): "1~thema~serie~teil~teile~text", Zahlen hexadezimal, höchstens MAX_PARTS
-- Teile. Gesendet wird ein Teil je SEND_GAP Sekunden (ns.Every); ein neuer Stand desselben Themas für denselben Kanal
-- und dasselbe Ziel ersetzt einen noch nicht begonnenen (Dedup). Flüstern steht hinter Gilde und Gruppe. Bei Chat-Sperre
-- (C_ChatInfo.InChatMessagingLockdown) wartet die Schlange; im Schlachtfeld wird sie geleert.
-- Rückgabe von SendAddonMessage (Enum.SendAddonMessageResult, alle Flavors): nur Drossel (3 AddonMessageThrottle,
-- 8 ChannelThrottle) und false (ältere Clients) werden wiederholt, alles andere (NotInGuild, TargetOffline, ...) fällt weg.
-- Zusammenbau-Puffer begrenzt auf INBOX_LIMIT Nachrichten und INBOX_SECONDS Sekunden.
LevelTimerCore.Define("Comm", function(_, ns)

  local Comm = {}
  ns.Comm = Comm

  local PREFIX = "LevelTimeComm"  -- für alle Addons gleich (höchstens 16 Zeichen)
  local VERSION = "1"
  local MAX_MESSAGE = 255         -- Byte-Grenze einer Addon-Nachricht
  local MAX_PARTS = 18
  local MAX_TOPIC = 24
  local SEND_GAP = 0.3
  local MAX_TRIES = 20
  local INBOX_LIMIT = 50
  local INBOX_SECONDS = 60
  -- Wiederholen bei: 3 AddonMessageThrottle, 8 ChannelThrottle, 9 GeneralError, 11 AddOnMessageLockdown (Enum.SendAddonMessageResult)
  local RETRY_RESULTS = { [3] = true, [8] = true, [9] = true, [11] = true }
  local GROUP_CHANNELS = { PARTY = true, RAID = true, INSTANCE_CHAT = true }
  local OPT_IN = { GUILD = "guild", WHISPER = "whisper" }
  local WHISPER = "WHISPER"

  Comm.PREFIX = PREFIX
  Comm.MAX_PARTS = MAX_PARTS

  local codecs = {}      -- [prefix] = codec
  local listeners = {}   -- [topic] = { { fn, guild, whisper } }
  local queue = {}       -- { { key, msg, prefix, text, channel, target, tries } }
  local inbox = {}       -- [prefix:sender:topic:serie] = { total, got, parts, born }
  local serial = 0
  local listening = false
  local lastSend = nil

  local function topicValid(topic)
    return type(topic) == "string" and #topic <= MAX_TOPIC and topic:find("^[%w_]+$") ~= nil
  end

  -- Rahmen "thema~serie~teil~teile~text" (hexadezimal); auch von fremden Codecs mit eigenem Vorsatz genutzt
  function Comm.Frame(topic, id, index, total, slice)
    return string.format("%s~%x~%x~%x~%s", topic, id, index, total, slice)
  end

  function Comm.ParseFrame(text)
    local topic, id, index, total, slice = text:match("^([%w_]+)~(%x+)~(%x+)~(%x+)~(.*)$")
    if not topic then return nil end
    return topic, id, tonumber(index, 16), tonumber(total, 16), slice
  end

  -- Eigenes Format: Versionskennung vor dem Rahmen; andere Versionen werden ignoriert
  local own = {
    prefix = PREFIX,
    frame = function(topic, id, index, total, slice) return VERSION .. "~" .. Comm.Frame(topic, id, index, total, slice) end,
    parse = function(text)
      local version, rest = text:match("^(%w+)~(.*)$")
      if version ~= VERSION then return nil end
      return Comm.ParseFrame(rest)
    end,
  }

  local function inBattleground()
    return ns.Client.IsInBattleground()
  end

  local function groupChannel()
    if IsInRaid and IsInRaid() and not (LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE)) then
      return "RAID"
    end
    return ns.GroupChat.PartyChannel()
  end

  -- Ein Teil der Schlange senden (ns.Every und sofort, wenn die Schlange ruht)
  local function pump()
    if #queue == 0 then return end
    if inBattleground() then
      queue = {}
      return
    end
    local api = ns.GroupChat.AddonApi()
    if not api or ns.GroupChat.Locked() then return end
    local item = queue[1]
    item.tries = item.tries + 1
    item.msg.started = true
    local ok, result = pcall(api.SendAddonMessage, item.prefix, item.text, item.channel, item.target)
    lastSend = GetTime()
    if ok and (result == false or RETRY_RESULTS[result]) and item.tries < MAX_TRIES then return end
    if not ok then ns.Debug("comm", "send failed: %s", tostring(result)) end
    table.remove(queue, 1)
  end

  -- Teil einreihen: Flüstern hinten, Gilde und Gruppe davor (ein Einlass-Hinweis darf nicht hinter 20 Freunden warten)
  local function insert(item)
    local position = #queue + 1
    if item.channel ~= WHISPER then
      for index, other in ipairs(queue) do
        if other.channel == WHISPER and not other.msg.started then
          position = index
          break
        end
      end
    end
    table.insert(queue, position, item)
  end

  local function enqueue(codec, topic, payload, channel, target)
    local id = serial % 4095 + 1
    -- Platz je Teil: Nachrichtengrenze minus der längste Rahmen für dieses Thema
    local room = MAX_MESSAGE - #codec.frame(topic, 4095, MAX_PARTS, MAX_PARTS, "")
    local total = math.max(1, math.ceil(#payload / room))
    if total > MAX_PARTS then return false end
    serial = id
    local key = codec.prefix .. "\0" .. topic .. "\0" .. channel .. "\0" .. tostring(target)
    for index = #queue, 1, -1 do
      if queue[index].key == key and not queue[index].msg.started then table.remove(queue, index) end
    end
    local msg = {}
    for index = 1, total do
      insert({ key = key, msg = msg, prefix = codec.prefix, channel = channel, target = target, tries = 0, burst = total == 1,
        text = codec.frame(topic, id, index, total, payload:sub((index - 1) * room + 1, index * room)) })
    end
    return true
  end

  function Comm.Send(topic, payload, channel, target)
    if type(payload) == "number" then payload = tostring(payload) end
    if payload == nil then payload = "" end
    if not topicValid(topic) or type(payload) ~= "string" or ns.IsSecret(payload) or ns.IsSecret(channel)
      or ns.IsSecret(target) or inBattleground() then
      return false
    end
    channel = channel or groupChannel()
    if not channel then return false end
    if channel == WHISPER and (type(target) ~= "string" or target == "") then return false end
    if channel ~= WHISPER then target = nil end
    if not enqueue(own, topic, payload, channel, target) then return false end
    -- Fremde Formate: jeder Codec entscheidet, ob er Thema und Kanal übersetzt
    for _, codec in pairs(codecs) do
      if codec.encode then
        local foreignTopic, foreignPayload = codec.encode(topic, payload, channel)
        if foreignTopic then enqueue(codec, foreignTopic, foreignPayload, channel, target) end
      end
    end
    ns.Debug("comm", "queued %s to %s %s", topic, channel, target or "")
    -- erster Teil sofort, wenn die Schlange ruht (Einlass-Hinweise haben nur Sekunden bis zum Ladebildschirm)
    -- einteilige Rahmen (eigenes und fremdes Format) im selben Zug: der zweite darf nicht 0,3 s hinter dem ersten warten
    if not lastSend or GetTime() - lastSend >= SEND_GAP then
      local first
      repeat
        first = queue[1]
        pump()
      until not queue[1] or queue[1] == first or not queue[1].burst
    end
    ns.RefreshTasks()
    return true
  end

  local function deliver(topic, payload, sender, channel)
    for _, listener in ipairs(listeners[topic] or {}) do
      local key = OPT_IN[channel]
      if GROUP_CHANNELS[channel] or (key and listener[key]) then
        ns.SafeCall(listener.fn, payload, sender, channel)
      end
    end
  end

  local function accepted(channel)
    if GROUP_CHANNELS[channel] then return true end
    local key = OPT_IN[channel]
    if not key then return false end
    for _, list in pairs(listeners) do
      for _, listener in ipairs(list) do
        if listener[key] then return true end
      end
    end
    return false
  end

  -- Ältesten Zusammenbau verwerfen, wenn der Puffer voll ist; abgelaufene immer
  local function trimInbox(now)
    local count, oldestKey, oldestBorn = 0, nil, math.huge
    for key, box in pairs(inbox) do
      if now - box.born > INBOX_SECONDS then
        inbox[key] = nil
      else
        count = count + 1
        if box.born < oldestBorn then oldestKey, oldestBorn = key, box.born end
      end
    end
    if count >= INBOX_LIMIT and oldestKey then inbox[oldestKey] = nil end
  end

  -- Teil annehmen; liefert den ganzen Text, sobald alle Teile da sind
  local function assemble(prefix, sender, topic, id, index, total, slice)
    if total == 1 then return slice end
    local now = GetTime()
    local key = prefix .. ":" .. sender .. ":" .. topic .. ":" .. id
    local box = inbox[key]
    if not box or box.total ~= total then
      trimInbox(now)
      box = { total = total, got = 0, parts = {}, born = now }
      inbox[key] = box
    end
    if not box.parts[index] then
      box.parts[index] = slice
      box.got = box.got + 1
    end
    if box.got < box.total then return nil end
    inbox[key] = nil
    return table.concat(box.parts)
  end

  function Comm.Receive(prefix, text, channel, sender)
    if ns.IsSecret(prefix) or ns.IsSecret(text) or ns.IsSecret(channel) or ns.IsSecret(sender) then return end
    local codec = codecs[prefix]
    if not codec or type(text) ~= "string" or type(sender) ~= "string" or type(channel) ~= "string" then return end
    if not accepted(channel) or ns.GroupChat.IsOwnSender(sender) then return end
    local topic, id, index, total, slice = codec.parse(text)
    if not (topic and index and total) or total < 1 or total > MAX_PARTS or index < 1 or index > total then return end
    -- fremde Themen, die der Codec nicht übersetzt, gar nicht erst zusammenbauen
    if codec.accepts and not codec.accepts(topic, channel) then return end
    local payload = assemble(prefix, sender, topic, id, index, total, slice)
    if not payload then return end
    if codec.decode then
      topic, payload = codec.decode(topic, payload, channel)
      if not topic then return end
    end
    ns.Debug("comm", "received %s from %s %s", topic, sender, channel)
    deliver(topic, payload, sender, channel)
  end

  local function registerPrefix(prefix)
    local api = ns.GroupChat.AddonApi()
    if api and api.RegisterAddonMessagePrefix then api.RegisterAddonMessagePrefix(prefix) end
  end

  -- Erst mit dem ersten Hörer: Präfixe anmelden (abmelden kann der Client nicht) und Nachrichten annehmen
  local function startListening()
    if listening then return end
    listening = true
    for prefix in pairs(codecs) do registerPrefix(prefix) end
    ns.RegisterEvent("CHAT_MSG_ADDON", Comm.Receive)
  end

  function Comm.RegisterCodec(codec)
    codecs[codec.prefix] = codec
    if listening then registerPrefix(codec.prefix) end
  end
  Comm.RegisterCodec(own)

  function Comm.Listen(topic, fn, opts)
    if not topicValid(topic) or type(fn) ~= "function" then return end
    Comm.Unlisten(topic, fn)
    opts = type(opts) == "table" and opts or {}
    listeners[topic] = listeners[topic] or {}
    table.insert(listeners[topic], { fn = fn, guild = opts.guild == true, whisper = opts.whisper == true })
    startListening()
  end

  function Comm.Unlisten(topic, fn)
    local list = listeners[topic]
    if not list then return end
    for index = #list, 1, -1 do
      if list[index].fn == fn then table.remove(list, index) end
    end
    if #list == 0 then listeners[topic] = nil end
  end

  -- Wartende Teile (Tests, Debug)
  function Comm.QueueSize() return #queue end

  -- Zusammenbau-Puffer (Tests): Anzahl offener Nachrichten
  function Comm.InboxSize()
    local count = 0
    for _ in pairs(inbox) do count = count + 1 end
    return count
  end

  ns.Every(SEND_GAP, pump, function() return #queue > 0 end)
end)
