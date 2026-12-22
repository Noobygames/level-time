-- Berufs-Cooldowns (LT-577): Hinweis, sobald ein langer Cooldown wieder frei ist: Transmutationen der Alchemie
-- (geteilter Cooldown, ein Hinweis für alle), Mondstoff (Schneiderei) und Salzstreuer (Gegenstand der Lederverarbeitung).
-- Die Dauer liefert der Client (C_Spell.GetSpellCooldown, C_Container.GetItemCooldown), hier stehen nur IDs (geprüft
-- gegen DB2 SpellName/ItemSparse von WoW Forever 1.60.1); Zauber ohne Cooldown melden nie etwas.
-- Läuft ein Cooldown, merkt sich der Charakter die Bereit-Zeit (ns.character.professionCooldowns[key] = time());
-- ist sie um und der Cooldown frei, kommt ein Hinweis (Hinweisfenster wie die Buff-Hinweise), auch direkt nach dem Login,
-- wenn er offline ablief. Benutzen startet ihn neu und nimmt einen offenen Hinweis zurück. Ohne gemerkte Bereit-Zeit
-- (Cooldown nie laufen gesehen) kein Hinweis. Liest der Client früher "frei" als gemerkt (Daten beim Login noch nicht
-- da), zählt die gemerkte Zeit. Geheime Werte (Forever im Kampf) werden übersprungen, die nächste Prüfung holt sie nach.
local _, ns = ...
local L = ns.L

local ProfessionCooldowns = {}
ns.ProfessionCooldowns = ProfessionCooldowns

ns.RegisterDefaults({ settings = { remindProfessionCooldowns = true } })

local CHECK_SECONDS = 30
local MIN_COOLDOWN = 60      -- kürzere Cooldowns (globaler Cooldown) zählen nicht
local READY_TOLERANCE = 60   -- Sekunden: so früh vor der gemerkten Bereit-Zeit gilt "frei" schon

-- Transmutationen (Classic) und die Forever-Transmutationen "Roter zu Blauem Machtkristall" und "Legionit"
local TRANSMUTES = { 11479, 11480, 17187, 17559, 17560, 17561, 17562, 17563, 17564, 17565, 17566, 25146,
  1289305, 1317279 }

ProfessionCooldowns.ENTRIES = {
  { key = "transmute", spells = TRANSMUTES, label = "PROF_CD_TRANSMUTE" },
  { key = "mooncloth", spells = { 18560 }, label = "PROF_CD_MOONCLOTH" },
  { key = "saltShaker", item = 15846, label = "PROF_CD_SALT_SHAKER" },
}

local TIMER_WRAP = 2 ^ 32 / 1000  -- Sekunden: 32-Bit-Millisekundenzähler

local function knownSpell(entry)
  for _, spellID in ipairs(entry.spells) do
    if C_SpellBook.IsSpellKnown(spellID) then return spellID end
  end
  return nil
end

-- Start und Dauer des Cooldowns; nil, wenn der Charakter Zauber/Gegenstand nicht hat
local function readCooldown(entry)
  if entry.item then
    if C_Item.GetItemCount(entry.item) == 0 then return nil end
    local start, duration = C_Container.GetItemCooldown(entry.item)
    return start, duration
  end
  local spellID = knownSpell(entry)
  local info = spellID and C_Spell.GetSpellCooldown(spellID)
  if not info then return nil end
  return info.startTime, info.duration
end

-- Restsekunden (0 = frei) oder nil (nicht vorhanden oder gerade geheim)
function ProfessionCooldowns.Remaining(entry)
  local start, duration = readCooldown(entry)
  if start == nil or ns.IsSecret(start) or ns.IsSecret(duration) then return nil end
  if start == 0 or duration < MIN_COOLDOWN then return 0 end
  local left = start + duration - GetTime()
  -- Begann der Cooldown vor dem letzten PC-Neustart, liefert der Client den Start um den Zählerüberlauf zu hoch
  if left > duration + 1 then left = left - TIMER_WRAP end
  if left > duration + 1 then return nil end
  return math.max(0, left)
end

local function icon(entry)
  if entry.item then return nil, C_Item.GetItemIconByID(entry.item) end
  return knownSpell(entry)
end

local function notify(entry)
  local spellIcon, texture = icon(entry)
  ns.Alerts.Notify({ text = function() return string.format(L.PROF_CD_READY, L[entry.label]) end,
    key = "professionCooldown." .. entry.key, icon = spellIcon, texture = texture }, ns.Alerts.WARNING_COLOR, ns.Alerts.COLLECT)
end

local function dismiss(entry)
  ns.Hints.DismissKey("professionCooldown." .. entry.key)
  ns.Alerts.DismissKey("professionCooldown." .. entry.key)
end

function ProfessionCooldowns.Check()
  if not ns.character then return end
  local readyAt, now = ns.character.professionCooldowns, time()
  for _, entry in ipairs(ProfessionCooldowns.ENTRIES) do
    local left = ProfessionCooldowns.Remaining(entry)
    if left and left > 0 then
      if not readyAt[entry.key] then dismiss(entry) end  -- wieder benutzt: offener Hinweis ist erledigt
      readyAt[entry.key] = now + math.floor(left + 0.5)
    elseif left == 0 and readyAt[entry.key] and now >= readyAt[entry.key] - READY_TOLERANCE then
      readyAt[entry.key] = nil
      notify(entry)
    end
  end
end

local function enabled(db) return db.remindProfessionCooldowns end
ns.OnLogin(function()
  if enabled(ns.db) then ProfessionCooldowns.Check() end
end)
ns.Every(CHECK_SECONDS, ProfessionCooldowns.Check, enabled)
