-- Prüfungen zu den Audit-Fehlerbehebungen (LT-811..LT-822): Fragen, die nur das laufende Spiel beantwortet. Sie laufen
-- von selbst: was nur im Moment eines Ereignisses lesbar ist, wird dort gemerkt, danach löst CheckReminders.Fire die
-- Prüfung aus. Die Kartensymbole der Basen (LT-812) liefern schon LT594.bg.pois, LT619.bg.forecast und LT630.bg.map.
local _, X = ...
local ns = X.LT
if not ns then return end
local DebugLog = X.DebugLog
local Reminders = X.CheckReminders
local Probe, H = DebugLog.Probe, DebugLog.Helpers
local call, callValues = Probe.call, Probe.callValues
local plain, chunked, readable = H.plain, H.chunked, H.readable
local check = DebugLog.AddCheck

local MAIL_SAMPLE = 5
local DIFFICULTY_DELAYS = { 1, 5 }
local SETTLE_SECONDS = 10  -- so lange nach dem Login gelten Zauberbuch und Cooldowns als geladen
local SETTLED = { trigger = "loginSettled", minSeconds = 0 }

---------------------------------------------------------------------------
-- LT-815: Absender im Briefkasten, nur die Form (keine Namen Fremder ins Log)
---------------------------------------------------------------------------
local mailShapes = {}

-- wie MoneyCounter: ab dem ersten Bindestrich beginnt der Realm; ohne Groß-/Kleinschreibung (Umlaute egal: nur Hinweis)
local function matchesOwn(sender)
  local person = (sender:match("^([^%-]+)") or ""):lower()
  for key, data in pairs(ns.Database.GetCharacters()) do
    local name = data.name or key:match("^([^%-]+)")
    if data.surname and person == (name .. ns.Client.SURNAME_SEPARATOR .. data.surname):lower() then return "fullName" end
    if person == name:lower() then return "name" end
  end
  return false
end

local function mailShape(index)
  local _, _, sender = GetInboxHeaderInfo(index)
  if ns.IsSecret(sender) then return { secret = true } end
  if type(sender) ~= "string" then return { kind = type(sender) } end
  return { space = sender:find(" ", 1, true) ~= nil, hyphen = sender:find("-", 1, true) ~= nil, own = matchesOwn(sender) }
end

check("LT815.mail.senderFormat", function() return mailShapes end, { trigger = "mailInbox" })

X.On("MAIL_INBOX_UPDATE", function()
  local count = readable(GetInboxNumItems())
  if type(count) ~= "number" or count == 0 then return end
  mailShapes = {}
  for index = 1, math.min(count, MAIL_SAMPLE) do mailShapes[index] = mailShape(index) end
  Reminders.Fire("mailInbox")
end)

---------------------------------------------------------------------------
-- LT-815: Schwierigkeit direkt beim Betreten und kurz danach (meldet Forever zuerst 0?)
---------------------------------------------------------------------------
local difficulty = {}

local function sampleDifficulty(samples, seconds)
  local _, instanceType, difficultyID, _, _, _, _, mapID = GetInstanceInfo()
  samples[#samples + 1] = { after = seconds, type = plain(instanceType), difficultyID = plain(difficultyID),
    mapID = plain(mapID) }
end

check("LT815.instance.difficultyOnEntry", function() return difficulty end,
  { trigger = "difficultySampled", instance = true, minSeconds = 0 })

X.On("PLAYER_ENTERING_WORLD", function()
  if not IsInInstance() then return end
  local samples = {}
  difficulty = samples
  sampleDifficulty(samples, 0)
  for index, seconds in ipairs(DIFFICULTY_DELAYS) do
    C_Timer.After(seconds, function()
      sampleDifficulty(samples, seconds)
      if index == #DIFFICULTY_DELAYS then Reminders.Fire("difficultySampled") end
    end)
  end
end)

---------------------------------------------------------------------------
-- LT-818: Fertigkeitsliste (Forever C_SkillInfo, Classic die Globals): stehen Waffenfertigkeiten mit Rang darin?
---------------------------------------------------------------------------
check("LT818.skills.list", function()
  local modern = C_SkillInfo and C_SkillInfo.GetNumSkillLines
  local count = call(modern and "C_SkillInfo.GetNumSkillLines" or "GetNumSkillLines")
  local lines = {}
  for index = 1, type(count) == "number" and count or 0 do
    if modern then
      lines[index] = call("C_SkillInfo.GetSkillLineInfo", index)
    else
      -- isExpanded: eine eingeklappte Überschrift versteckt ihre Zeilen
      local name, isHeader, isExpanded, rank, _, _, maxRank = callValues("GetSkillLineInfo", index)
      lines[index] = { name = plain(name), isHeader = plain(isHeader), isExpanded = plain(isExpanded), rank = plain(rank),
        maxRank = plain(maxRank) }
    end
  end
  return { api = modern and "C_SkillInfo" or "global", count = plain(count), lines = chunked(lines) }
end, SETTLED)

---------------------------------------------------------------------------
-- LT-813: bekannte Zauber der Klassen-Voreinstellung; LT-817: rohe Berufs-Cooldowns. Beide beim Login und danach
---------------------------------------------------------------------------
local atLogin, settled = {}, {}

-- je Addon (Cooldown Time oder Klassen-Addon, das die Klasse angemeldet hat)
local function knownPresets()
  local result = {}
  for name, api in pairs({ CooldownTime = CooldownTimeAPI, ShamanTimeForever = ShamanTimeForeverAPI,
    PaladinTimeForever = PaladinTimeForeverAPI }) do
    local spells = api.CooldownSpells
    if spells then
      local presets, known = spells.AllPresets(), 0
      for _, preset in ipairs(presets) do
        if spells.IsKnown(preset.spellId()) then known = known + 1 end
      end
      result[name] = { presets = #presets, known = known }
    end
  end
  if not next(result) then return { available = false, reason = "no cooldown addon loaded" } end
  return result
end

local function rawCooldown(entry)
  if entry.item then
    if call("C_Item.GetItemCount", entry.item) == 0 then return nil end
    local start, duration = callValues("C_Container.GetItemCooldown", entry.item)
    return { id = entry.item, start = plain(start), duration = plain(duration) }
  end
  for _, spellID in ipairs(entry.spells) do
    if ns.Client.KnowsSpell(spellID) then
      local info = call("C_Spell.GetSpellCooldown", spellID)
      if type(info) ~= "table" then return { id = spellID, info = plain(info) } end
      return { id = spellID, start = plain(info.startTime), duration = plain(info.duration) }
    end
  end
end

local function rawProfessionCooldowns()
  local result = { getTime = GetTime() }
  for _, entry in ipairs(ns.ProfessionCooldowns.ENTRIES) do result[entry.key] = rawCooldown(entry) end
  return result
end

check("LT813.spellbook.coldLogin", function()
  return { atLogin = atLogin.spells, later = settled.spells }
end, SETTLED)

check("LT817.profession.wrap", function()
  return { atLogin = atLogin.professions, later = settled.professions, now = rawProfessionCooldowns() }
end, SETTLED)

---------------------------------------------------------------------------
-- LT-816: gespeicherter Rend-Stand beim Login (Level Time verbraucht ihn erst bei PLAYER_ENTERING_WORLD)
---------------------------------------------------------------------------
local rend

local function savedRend()
  local run = ns.Instances.GetCurrentRun()
  local saved = run and run.rend
  if not saved then return { openRun = run ~= nil, present = false } end
  return { openRun = true, present = true, ageSeconds = GetServerTime() - saved.loggedOutAt,
    wasRunning = saved.startedAt ~= nil, finished = saved.finished, waves = saved.waves }
end

check("LT816.rend.logout", function() return rend end, SETTLED)

---------------------------------------------------------------------------
-- LT-817: vorzeitige Landung: gibt es die Funktion, und ruft das Spiel sie wirklich?
---------------------------------------------------------------------------
local landingCalls, flying = 0, false

if TaxiRequestEarlyLanding then
  hooksecurefunc("TaxiRequestEarlyLanding", function()
    landingCalls = landingCalls + 1
    DebugLog.Write({ area = "event", event = "LT817.flight.earlyLanding", onTaxi = plain(UnitOnTaxi("player")) })
  end)
end

check("LT817.flight.earlyLanding", function()
  return { exists = TaxiRequestEarlyLanding ~= nil, calls = landingCalls }
end, { trigger = "flightEnded", minSeconds = 0 })

if TakeTaxiNode then hooksecurefunc("TakeTaxiNode", function() flying = true end) end
X.On("PLAYER_CONTROL_GAINED", function()
  if not flying or UnitOnTaxi("player") then return end
  flying = false
  Reminders.Fire("flightEnded")
end)

---------------------------------------------------------------------------
-- LT-812: Söldner im Schlachtfeld
---------------------------------------------------------------------------
check("LT812.bg.mercenary", function()
  return { inInstance = plain((IsInInstance())), exists = UnitIsMercenary ~= nil,
    mercenary = plain((call("UnitIsMercenary", "player"))), faction = plain((callValues("UnitFactionGroup", "player"))) }
end, { trigger = "bgTick", instance = true })

ns.OnLogin(function()
  if not (rend and rend.present) then rend = savedRend() end  -- ein gefundener Stand bleibt stehen
  atLogin = { spells = knownPresets(), professions = rawProfessionCooldowns() }
  C_Timer.After(SETTLE_SECONDS, function()
    settled = { spells = knownPresets(), professions = rawProfessionCooldowns() }
    Reminders.Fire("loginSettled")
  end)
end)
