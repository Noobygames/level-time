-- Gepostete Beute (Einstellung postedLoot, Standard an): Gegenstands-Links, die ein Beutemeister (Gargul,
-- RCLootCouncil, von Hand) in Schlachtzugs-, Gruppen- oder Instanzchat postet, solange man in einer Instanz ist, und
-- die Würfe dazu. Nur Daten; Anzeige in UI/PostedLootWindow.lua. Nichts wird fremdem Addon-Code entnommen, es werden
-- nur Chatzeilen anderer Spieler gelesen.
--   Chat     CHAT_MSG_RAID_WARNING, CHAT_MSG_RAID(_LEADER), CHAT_MSG_PARTY(_LEADER), CHAT_MSG_INSTANCE_CHAT(_LEADER).
--            Geheime Zeilen (Forever sperrt den Chat in Bosskämpfen) fallen weg, bevor etwas mit dem Text geschieht.
--   Aufforderung  Zeile mit genau einem Link und einem Würfelwort (WORDS) oder jede Schlachtzugswarnung mit Link;
--            optional eine Zeit ("30 sec", "30s"). Sie wird der aktive Wurf.
--   Würfe    CHAT_MSG_SYSTEM mit dem lokalisierten RANDOM_ROLL_RESULT ("%s rolls %d (%d-%d)"), nie fest verdrahtet.
--            Je Spieler zählt der erste Wurf; Gewinner = höchster Wurf im größten Bereich bis 100 (100 vor 99).
local _, ns = ...
local readable = ns.Readable

ns.Database.RegisterDefaults({ settings = { postedLoot = true } })

local PostedLoot = {}
ns.PostedLoot = PostedLoot

PostedLoot.MAX_ENTRIES = 30
PostedLoot.DEDUP_SECONDS = 60  -- derselbe Link in dieser Zeit ist derselbe Eintrag
PostedLoot.SHOW_SECONDS = 600  -- so lange nach dem letzten Posten bleibt das Fenster bei offener Würfel-Aufforderung
PostedLoot.IDLE_SECONDS = 60   -- ohne Aufforderung (nur gepostet)
-- Farbe als Hex (|cff...) oder neueres Format (|cnIQ4:, Forever)
local ITEM_LINK = "|c[^|]+|Hitem:[^|]+|h%[[^|]-%]|h|r"
-- Würfelwörter (de, en, fr, es); kleingeschrieben verglichen. Ganze Wörter, sonst zählten "Rolle", "Scroll" und
-- "jetzt" mit; PREFIXES gelten für den Wortanfang (würfeln, tirada)
local WORDS = { roll = true, rolls = true, rollt = true, rollen = true, rolling = true, jet = true, jets = true, jetez = true }
local PREFIXES = { "würf", "wuerf", "tirad" }
local CHAT_EVENTS = { "CHAT_MSG_RAID_WARNING", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_PARTY",
  "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER" }

local entries = {}      -- neueste zuletzt
local active            -- Eintrag mit offener Würfel-Aufforderung
local listeners = {}
local compiledRoll

function PostedLoot.OnChange(fn) table.insert(listeners, fn) end

local function changed()
  for _, fn in ipairs(listeners) do fn() end
end

function PostedLoot.All() return entries end
function PostedLoot.Active() return active end

local function inInstance()
  return readable(IsInInstance and IsInInstance()) == true
end

local function hasRollWord(text)
  -- Links raus: ihre Namen sind keine Ansage
  for word in text:gsub(ITEM_LINK, " "):lower():gmatch("[^%s%p]+") do
    if WORDS[word] then return true end
    for _, prefix in ipairs(PREFIXES) do
      if word:sub(1, #prefix) == prefix then return true end
    end
  end
  return false
end

-- "30 sec", "30s", "30 Sekunden", "30 segundos"; nicht "2 Stück" oder "1 spec"
local function parseSeconds(text)
  local lower = text:lower() .. " "
  local seconds = lower:match("(%d+)%s*se[cgk]") or lower:match("(%d+)%s*s[%s%p]")
  return seconds and tonumber(seconds) or nil
end

local function bossName()
  local event = ns.InstanceBosses and ns.InstanceBosses.LastEvent()
  return event and event.name or nil
end

local function find(link, now)
  for index = #entries, 1, -1 do
    local entry = entries[index]
    if entry.link == link and now - entry.at <= PostedLoot.DEDUP_SECONDS then return entry end
  end
end

-- Schlachtzugswarnung ohne Würfelwort, die einen Würfler nennt: Glückwunsch zum eben gewürfelten Gegenstand
local function awarded(link, text, now)
  for index = #entries, 1, -1 do
    local entry = entries[index]
    if entry.link == link and now - entry.at <= PostedLoot.SHOW_SECONDS then
      for _, roll in ipairs(entry.rolls or {}) do
        -- der Vorname genügt: "Glückwunsch Anna" für "Anna Schmidt" oder "Anna-Realm"
        if text:find(roll.name:match("^[^%s%-]+") or roll.name, 1, true) then return entry end
      end
    end
  end
end

-- Läuft noch ein Wurf, wechseln ihn nur derselbe Poster, Anführer und Warnungen
local function mayReplace(poster, isLeader, now)
  if not active or isLeader or poster == active.poster then return true end
  return now > (active.endsAt or active.requestedAt + PostedLoot.DEDUP_SECONDS)
end

local function openRequest(entry, text, now)
  active = entry
  entry.requestedAt, entry.dismissed = now, nil
  entry.rolls, entry.byName = {}, {}
  local seconds = parseSeconds(text)
  entry.endsAt = seconds and now + seconds or nil
end

-- Eine Chatzeile; sender = Poster, isLeader = Anführer-Kanal oder Warnung. Rückgabe: true, wenn sich etwas geändert hat
function PostedLoot.OnChat(text, sender, isWarning, isLeader)
  if not ns.db.postedLoot or not inInstance() then return false end
  if ns.IsSecret(text) then
    ns.Debug("postedloot", "secret chat line skipped")
    return false
  end
  if type(text) ~= "string" then return false end
  local links = {}
  for link in text:gmatch(ITEM_LINK) do links[#links + 1] = link end
  if #links == 0 then return false end
  local now = GetTime()
  local poster = readable(sender)
  local word = #links == 1 and hasRollWord(text)
  local award = isWarning and not word and #links == 1 and awarded(links[1], text, now) or nil
  local request = not award and (word or (isWarning and #links == 1))
    and mayReplace(poster, isLeader or isWarning, now)
  local dirty = false
  for _, link in ipairs(links) do
    local entry = award or find(link, now)
    if not entry then
      entry = { link = link, poster = type(poster) == "string" and poster or nil, at = now, boss = bossName() }
      table.insert(entries, entry)
      if #entries > PostedLoot.MAX_ENTRIES then table.remove(entries, 1) end
      dirty = true
      ns.Debug("postedloot", "posted %s by %s", link, entry.poster)
    end
    if request and active ~= entry then
      openRequest(entry, text, now)
      dirty = true
      ns.Debug("postedloot", "roll request %s", link)
    end
  end
  if dirty then changed() end
  return dirty
end

local function allowed(roll) return roll.min == 1 and roll.max <= 100 end

-- Würfe sortieren: unübliche Bereiche (/roll 1000) zuletzt, sonst größerer Bereich zuerst (100 vor 99), darin höchster
-- Wurf zuerst, bei Gleichstand früher
local function ranking(a, b)
  if allowed(a) ~= allowed(b) then return allowed(a) end
  if a.max ~= b.max then return a.max > b.max end
  if a.min ~= b.min then return a.min < b.min end
  if a.roll ~= b.roll then return a.roll > b.roll end
  return a.order < b.order
end

function PostedLoot.SortedRolls(entry)
  local list = {}
  for _, roll in ipairs(entry and entry.rolls or {}) do list[#list + 1] = roll end
  table.sort(list, ranking)
  return list
end

-- Gewinner bisher (Wurf-Tabelle) oder nil
function PostedLoot.Winner(entry)
  return PostedLoot.SortedRolls(entry)[1]
end

function PostedLoot.OnSystem(text)
  if not active or not ns.db.postedLoot then return end
  if ns.IsSecret(text) or type(text) ~= "string" then return end
  if not RANDOM_ROLL_RESULT then return end
  compiledRoll = compiledRoll or ns.ChatPatterns.Compile(RANDOM_ROLL_RESULT)
  local args = ns.ChatPatterns.Match(text, compiledRoll)
  if not args then return end
  local name, roll, min, max = args[1], tonumber(args[2]), tonumber(args[3]), tonumber(args[4])
  if not (name and roll and min and max) or active.byName[name] then return end  -- erster Wurf zählt
  if active.endsAt and GetTime() > active.endsAt then return end  -- nach Ablauf zählt nichts mehr
  local entry = { name = name, roll = roll, min = min, max = max, order = #active.rolls + 1 }
  active.byName[name] = entry
  table.insert(active.rolls, entry)
  changed()
end

-- Aufforderung beenden (Schließen, neuer Wurf); der Eintrag bleibt mit seinen Würfen
function PostedLoot.CloseRequest()
  if active then
    active = nil
    changed()
  end
end

function PostedLoot.Clear()
  entries, active = {}, nil
  changed()
end

local events = ns.NewEventGroup()
for _, event in ipairs(CHAT_EVENTS) do
  local isWarning = event == "CHAT_MSG_RAID_WARNING"
  local isLeader = event:find("_LEADER$") ~= nil
  events.Add(event, nil, function(text, sender) PostedLoot.OnChat(text, sender, isWarning, isLeader) end)
end
events.Add("CHAT_MSG_SYSTEM", nil, PostedLoot.OnSystem)
-- Instanz verlassen: offene Aufforderung beenden (Würfe außerhalb gehören nicht dazu)
events.Add("PLAYER_ENTERING_WORLD", nil, function()
  if not inInstance() then PostedLoot.CloseRequest() end
end)

ns.RegisterApply(function(db)
  compiledRoll = nil  -- Sprache neu lesen
  events.SetActive(db.postedLoot)
  if not db.postedLoot then PostedLoot.Clear() end
end)
