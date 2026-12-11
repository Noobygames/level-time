-- Ansagen des Schlachtfelds als zweite Quelle für den Beginn eines Angriffs (LT-618): "Die Horde hat den Hof
-- angegriffen" kommt im selben Moment wie der Angriff, das umkämpfte Kartensymbol erst später (und nach einem /reload
-- gar nicht mehr als Beginn). Der Beginn geht an BattlegroundStatus.NoteAnnouncedAssault; dort wird daraus der exakte
-- Start des Eroberungs-Timers und die gelernte Eroberungszeit (LT-621).
-- Gehört: CHAT_MSG_BG_SYSTEM_ALLIANCE/HORDE/NEUTRAL und CHAT_MSG_MONSTER_YELL (Herold im Alteractal), nur im
-- Schlachtfeld und nur, solange jemand die Ziele abfragt (BattlegroundStatus.PointsWanted). Laut Forever-Doku
-- (ChatInfoDocumentation.lua) sind CHAT_MSG_BG_SYSTEM_* nicht gesperrt; CHAT_MSG_MONSTER_YELL trägt aber
-- SecretInChatMessagingLockdown: der Herold kann im Match geheim sein und fällt dann still aus (ns.IsSecret vor jeder
-- Auswertung).
-- Erkennung wie bei Wortlisten statt fester Muster: das Ziel ist der längste Zielname der Karte (Namen des Clients, in
-- derselben Sprache wie die Ansage), der als ganzes Wort in der Zeile steht; "Angriff" ein Wortstamm je Sprache;
-- der Angreifer steht im Text (genau eine Fraktion), sonst gilt die Fraktion des Chatkanals. Der genaue Wortlaut je
-- Sprache ist unbekannt: Prüfung LT618.bg.announce (Debug-Log) zeigt die zuletzt gelesenen Zeilen und was daraus wurde.
local _, ns = ...
if ns.INERT then return end

local BattlegroundAnnounce = {}
ns.BattlegroundAnnounce = BattlegroundAnnounce

-- Wortstämme (klein) für "greift an" in Englisch, Deutsch, Französisch, Spanisch; "verteidigt"/"eingenommen" enthalten
-- keinen davon
local ASSAULT_STEMS = { "assault", "attack", "claims", "angegriffen", "greift", "angriff", "attaqu", "assaut", "asalt", "atac" }
local FACTION_WORDS = {
  Alliance = { "alliance", "allianz", "alianza" },
  Horde = { "horde", "horda" },
}
local MAX_RECENT = 20  -- zuletzt gelesene Zeilen für die Prüfung
local recent = {}

-- Steht word als ganzes Wort in text (beide klein)? Ränder: kein Buchstabe, keine Ziffer, kein UTF-8-Byte
local function hasWord(text, word)
  local from = 1
  while true do
    local first, last = text:find(word, from, true)
    if not first then return false end
    if not text:sub(first - 1, first - 1):match("[%w\128-\255]") and not text:sub(last + 1, last + 1):match("[%w\128-\255]") then
      return true
    end
    from = first + 1
  end
end

local function hasStem(text, stems)
  for _, stem in ipairs(stems) do
    if text:find(stem, 1, true) then return true end
  end
  return false
end

-- Fraktion, die im Text genannt wird ("Alliance" oder "Horde"); nil bei keiner oder beiden
local function factionIn(text)
  local found
  for faction, words in pairs(FACTION_WORDS) do
    if hasStem(text, words) then
      if found then return nil end
      found = faction
    end
  end
  return found
end

-- Angriffsansage lesen: gibt { name = Ziel (klein), attacker = "Alliance"/"Horde"/nil } oder nil (keine Angriffsansage
-- oder kein bekanntes Ziel). names = { [Name klein] = true }, channelFaction = Fraktion des Chatkanals oder nil.
function BattlegroundAnnounce.Parse(text, channelFaction, names)
  if type(text) ~= "string" or ns.IsSecret(text) then return nil end
  local low = (text:lower():gsub("%s+", " "))  -- wie die gemerkten Punktnamen
  if not hasStem(low, ASSAULT_STEMS) then return nil end
  local best
  for name in pairs(names) do
    if (not best or #name > #best) and hasWord(low, name) then best = name end
  end
  if not best then return nil end
  return { name = best, attacker = factionIn(low) or channelFaction }
end

-- Zuletzt gelesene Zeilen { text, event, name, attacker } (neueste zuletzt) für die Prüfung LT618.bg.announce
function BattlegroundAnnounce.Recent() return recent end

local function handler(event, channelFaction)
  return function(text)
    if type(text) ~= "string" or ns.IsSecret(text) then return end
    local result = BattlegroundAnnounce.Parse(text, channelFaction, ns.BattlegroundStatus.PointNames())
    table.insert(recent, { text = text, event = event, name = result and result.name, attacker = result and result.attacker })
    if #recent > MAX_RECENT then table.remove(recent, 1) end
    ns.Debug("bgannounce", "%s: %s -> %s", event, text, result and result.name or "no assault")
    if result then ns.BattlegroundStatus.NoteAnnouncedAssault(result.name, result.attacker) end
  end
end

local events = ns.NewEventGroup()
events.Add("CHAT_MSG_BG_SYSTEM_ALLIANCE", nil, handler("CHAT_MSG_BG_SYSTEM_ALLIANCE", "Alliance"))
events.Add("CHAT_MSG_BG_SYSTEM_HORDE", nil, handler("CHAT_MSG_BG_SYSTEM_HORDE", "Horde"))
events.Add("CHAT_MSG_BG_SYSTEM_NEUTRAL", nil, handler("CHAT_MSG_BG_SYSTEM_NEUTRAL", nil))
events.Add("CHAT_MSG_MONSTER_YELL", nil, handler("CHAT_MSG_MONSTER_YELL", nil))

local function update()
  events.SetActive(ns.db ~= nil and ns.BattlegroundStatus.IsInBattleground() and ns.BattlegroundStatus.PointsWanted(ns.db))
end
ns.RegisterApply(update)
ns.RegisterEvent("PLAYER_ENTERING_WORLD", update)
