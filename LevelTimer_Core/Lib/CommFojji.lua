-- Codec für das Addon Fojji Core (LT-629): übersetzt nur an der Grenze des Nachrichten-Busses (Lib/Comm.lua), damit
-- Battle-Time- und Fojji-Nutzer in der Gilde gegenseitig ihre Schlachtfeld-Warteschlangen sehen. Hörer sehen nur unser
-- Thema und Format (Lib/QueueMessage.lua).
-- Fojji-Drahtformat (FojjiCore/Messages.lua): Präfix "FOJJICORE", "thema~serie~teil~teile~text" (hexadezimal, höchstens
-- 18 Teile). Thema "BGQ" (FojjiCore_Battlegrounds/Queue.lua): "1;KLASSE;KEY:sek,!KEY:rest,+KEY:0,-KEY:0", nur über
-- GUILD; Fojji verwirft Texte über 120 Byte und nimmt höchstens 3 Warteschlangen. "!" = Einlass bereit (Restzeit),
-- "+" = betreten, "-" = abgelehnt; leere Liste = in keiner Warteschlange mehr. KEY: AB, DS, WSG, AV (englische Namen),
-- sonst die Buchstaben des lokalisierten Namens. Andere Themen und Versionen werden ignoriert.
LevelTimerCore.Define("CommFojji", function(_, ns)

  local PREFIX = "FOJJICORE"
  local TOPIC = "BGQ"
  local VERSION = "1"
  local CHANNEL = "GUILD"
  local MAX_TEXT = 120
  local MAX_QUEUED = 3
  local MAX_POPS = 2
  local MAX_KEY = 24
  local MAX_SECONDS = 86400
  local MARK_STATES = { ["!"] = "pop", ["+"] = "in", ["-"] = "out" }
  local STATE_MARKS = { pop = "!", ["in"] = "+", out = "-", queued = "" }
  local FOJJI_KEYS = { AV = "alterac", AB = "arathi", WSG = "warsong", DS = "darkspear" }
  local OUR_KEYS = {}
  for fojji, ours in pairs(FOJJI_KEYS) do OUR_KEYS[ours] = fojji end

  local CommFojji = { PREFIX = PREFIX }
  ns.CommFojji = CommFojji

  local function ourKey(key)
    return FOJJI_KEYS[key] or ns.QueueMessage.KeyFor(key)
  end

  -- FOJJICORE-BGQ-Text -> unser Text (nil = nicht verstanden)
  function CommFojji.DecodeQueue(text)
    if type(text) ~= "string" or #text > MAX_TEXT then return nil end
    local class, rest = text:match("^" .. VERSION .. ";(%u*);(.*)$")
    if not class then return nil end
    local model = { class = class, entries = {} }
    local queued = 0
    for mark, key, seconds in rest:gmatch("([!+-]?)(%w+):(%d+)") do
      seconds = tonumber(seconds)
      local state = mark == "" and "queued" or MARK_STATES[mark]
      local ours = #key <= MAX_KEY and ourKey(key)
      if state == "queued" then queued = queued + 1 end
      if ours and seconds and seconds < MAX_SECONDS and (state ~= "queued" or queued <= MAX_QUEUED) then
        table.insert(model.entries, { key = ours, state = state, seconds = seconds })
      end
    end
    return ns.QueueMessage.Build(model)
  end

  -- Unser Text -> FOJJICORE-BGQ-Text (nil = nicht übersetzbar); kürzt auf Fojjis Grenzen
  function CommFojji.EncodeQueue(text)
    local model = ns.QueueMessage.Parse(text)
    if not model then return nil end
    local parts, queued, pops = {}, 0, 0
    for _, entry in ipairs(model.entries) do
      local key = OUR_KEYS[entry.key] or entry.key
      local seconds = (entry.state == "in" or entry.state == "out") and 0 or entry.seconds
      local fits = entry.state == "queued" and queued < MAX_QUEUED or entry.state == "pop" and pops < MAX_POPS
        or entry.state == "in" or entry.state == "out"
      if fits then
        if entry.state == "queued" then queued = queued + 1 elseif entry.state == "pop" then pops = pops + 1 end
        parts[#parts + 1] = STATE_MARKS[entry.state] .. key .. ":" .. seconds
      end
    end
    local head = VERSION .. ";" .. (model.class or "") .. ";"
    local result = head .. table.concat(parts, ",")
    while #result > MAX_TEXT and #parts > 0 do
      table.remove(parts)
      result = head .. table.concat(parts, ",")
    end
    return result
  end

  ns.Comm.RegisterCodec({
    prefix = PREFIX,
    frame = ns.Comm.Frame,
    parse = ns.Comm.ParseFrame,
    accepts = function(topic, channel) return topic == TOPIC and channel == CHANNEL end,
    decode = function(topic, payload, channel)
      if topic ~= TOPIC or channel ~= CHANNEL then return nil end
      local text = CommFojji.DecodeQueue(payload)
      return text and ns.QueueMessage.TOPIC, text
    end,
    encode = function(topic, payload, channel)
      if topic ~= ns.QueueMessage.TOPIC or channel ~= CHANNEL then return nil end
      local text = CommFojji.EncodeQueue(payload)
      return text and TOPIC, text
    end,
  })
end)
