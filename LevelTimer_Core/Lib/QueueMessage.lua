-- Unser Format für geteilte Schlachtfeld-Warteschlangen (Thema TOPIC auf dem Nachrichten-Bus, LT-631), genutzt von
-- Battle Time (Assist/BattlegroundGroupQueue.lua) und vom Fojji-Codec (Lib/CommFojji.lua):
--   "1;KLASSE;zustand:schlachtfeld:sekunden,..."  KLASSE = Klassen-Kürzel (leer erlaubt), zustand q = wartet
--   (sekunden = bisherige Wartezeit), p = Einlass bereit (sekunden = Restzeit, 0 = unbekannt), i = betreten,
--   o = abgelehnt/verfallen. Leere Liste = in keiner Warteschlange mehr.
-- Schlachtfelder heißen sprachunabhängig ("alterac", "arathi", "warsong", "darkspear"); der lokalisierte Name aus
-- GetBattlefieldStatus wird über Wortlisten der vier Addon-Sprachen erkannt, unbekannte behalten ihre Buchstaben.
LevelTimerCore.Define("QueueMessage", function(_, ns)

  local QueueMessage = {}
  ns.QueueMessage = QueueMessage

  QueueMessage.TOPIC = "BGQ"
  local VERSION = "1"
  local MAX_ENTRIES = 6
  local MAX_KEY = 24
  local MAX_SECONDS = 86400
  local STATES = { q = "queued", p = "pop", i = "in", o = "out" }
  local CODES = { queued = "q", pop = "p", ["in"] = "i", out = "o" }

  -- Teilwörter der Namen in enUS, deDE, frFR, esES (klein, ohne Leerzeichen: Fojji schickt fremde Namen als Buchstaben)
  local WORDS = {
    alterac = { "alterac" },
    arathi = { "arathi" },
    warsong = { "warsong", "kriegshymnen", "chanteguerre", "gritodeguerra" },
    darkspear = { "darkspear", "dunkelspeer", "sombrelance", "lanzanegra" },
  }
  local ORDER = { "alterac", "arathi", "warsong", "darkspear" }

  -- Schlüssel zu einem Schlachtfeldnamen (oder fremden Kürzel): bekannter Name, sonst die Buchstaben (klein)
  function QueueMessage.KeyFor(name)
    if type(name) ~= "string" or ns.IsSecret(name) then return nil end
    local letters = name:lower():gsub("[^%a]", "")
    for _, key in ipairs(ORDER) do
      for _, word in ipairs(WORDS[key]) do
        if letters:find(word, 1, true) then return key end
      end
    end
    letters = letters:sub(1, MAX_KEY)
    return letters ~= "" and letters or nil
  end

  -- model = { class = "MAGE", entries = { { key, state, seconds } } } -> Text
  function QueueMessage.Build(model)
    local parts = {}
    for _, entry in ipairs(model.entries or {}) do
      if #parts >= MAX_ENTRIES then break end
      parts[#parts + 1] = string.format("%s:%s:%d", CODES[entry.state], entry.key, math.max(0, math.floor((entry.seconds or 0) + 0.5)))
    end
    return VERSION .. ";" .. (model.class or "") .. ";" .. table.concat(parts, ",")
  end

  -- Text -> model oder nil (andere Version, kaputt); höchstens MAX_ENTRIES Einträge
  function QueueMessage.Parse(text)
    if type(text) ~= "string" then return nil end
    local class, rest = text:match("^" .. VERSION .. ";(%u*);(.*)$")
    if not class then return nil end
    local model = { class = class ~= "" and class or nil, entries = {} }
    for code, key, seconds in rest:gmatch("(%a):([%w]+):(%d+)") do
      seconds = tonumber(seconds)
      if STATES[code] and #key <= MAX_KEY and seconds and seconds < MAX_SECONDS and #model.entries < MAX_ENTRIES then
        table.insert(model.entries, { key = key, state = STATES[code], seconds = seconds })
      end
    end
    return model
  end

  -- Vergleichswert ohne Sekunden: ändert sich nur, wenn Schlachtfelder oder Zustände wechseln
  function QueueMessage.Signature(model)
    local parts = {}
    for _, entry in ipairs(model.entries or {}) do parts[#parts + 1] = entry.state .. ":" .. entry.key end
    table.sort(parts)
    return table.concat(parts, ",")
  end
end)
