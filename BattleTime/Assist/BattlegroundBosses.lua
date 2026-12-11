-- Gesundheit der Generäle und Hauptmänner im Alteractal (LT-626): Vanndar, Balinda (Allianz), Drek'Thar, Galvangar (Horde).
-- Technik wie Fojji (FojjiCore_Battlegrounds/Init.lua, Enemies.lua): der Boss wird über die NPC-ID in der GUID einer Einheit
-- erkannt, die der Spieler gerade hat (Ziel, Fokus, Maus, sichtbare Namensplaketten; Mitspieler-Ziele fehlen bewusst).
-- Forever: UnitHealth/UnitHealthMax sind bei geschützten Einheiten geheim, auch GUID und Name können es sein. Geheime Werte
-- werden deshalb nie gelesen, nur unverändert gemerkt und an StatusBar:SetValue und SetFormattedText gereicht (beides
-- erlaubt geheime Werte, UI/BossBar.lua); jeder Zugriff läuft in pcall. Ist die GUID geheim, bleibt der Boss unerkannt.
-- Gezeigt werden nur gesehene Bosse; der letzte Wert bleibt gedimmt stehen (live = false), solange keine Einheit mehr da ist.
-- Abfrage alle SCAN_SECONDS im Alteractal, solange Fenster und Einstellung bgDisplayBosses an sind (ns.Every).
local _, ns = ...
if ns.INERT then return end

ns.RegisterDefaults({ settings = { bgDisplayBosses = true } })

local BattlegroundBosses = {}
ns.BattlegroundBosses = BattlegroundBosses

local SCAN_SECONDS = 0.5
local FIXED_UNITS = { "target", "focus", "mouseover" }
-- Eigennamen, in allen Sprachen gleich; npc = Kreatur-ID in der GUID; name zum Suchen im Einheitennamen (englisch)
local BOSSES = {
  { key = "vanndar", npc = 11948, name = "Vanndar", faction = "Alliance" },
  { key = "balinda", npc = 11949, name = "Balinda", faction = "Alliance" },
  { key = "drekthar", npc = 11946, name = "Drek'Thar", faction = "Horde" },
  { key = "galvangar", npc = 11947, name = "Galvangar", faction = "Horde" },
}
local BY_NPC = {}
for _, boss in ipairs(BOSSES) do BY_NPC[boss.npc] = boss end
BattlegroundBosses.BOSSES = BOSSES

local seen = {}  -- [key] = { boss, live, hp, max, pct, havePct } (hp, max, pct dürfen geheim sein)
local plates = {}  -- [Einheit] = true: sichtbare Namensplaketten
local PREVIEW_SEEN = {
  { boss = BOSSES[1], live = true, hp = 70, max = 100, pct = 70, havePct = true },
  { boss = BOSSES[3], live = false, hp = 35, max = 100, pct = 35, havePct = true },
}

-- Boss-Eintrag der Einheit oder nil (nicht lesbar, kein Boss); zweiter Wert: warum nicht ("secret", "none")
local function identify(unit)
  local okExists, exists = pcall(UnitExists, unit)
  if not okExists or ns.IsSecret(exists) or not exists then return nil, "none" end
  local okGuid, guid = pcall(UnitGUID, unit)
  if okGuid and not ns.IsSecret(guid) and type(guid) == "string" then
    local kind, npc = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)")
    return kind == "Creature" and BY_NPC[tonumber(npc)] or nil, "none"
  end
  local okName, name = pcall(UnitName, unit)
  if okName and not ns.IsSecret(name) and type(name) == "string" then
    local lower = name:lower()
    for _, boss in ipairs(BOSSES) do
      if lower:find(boss.name:lower(), 1, true) then return boss, "none" end
    end
    return nil, "none"
  end
  return nil, "secret"
end
BattlegroundBosses.Identify = identify

-- Gesundheit der Einheit in den Eintrag legen, ohne einen Wert zu lesen oder zu vergleichen (auch für die Flaggenträger,
-- Assist/BattlegroundFlags.lua)
local function remember(entry, unit)
  local okHp, hp = pcall(UnitHealth, unit)
  local okMax, max = pcall(UnitHealthMax, unit)
  if not (okHp and okMax) then return end
  entry.hp, entry.max, entry.havePct, entry.pct = hp, max, false, nil
  if UnitHealthPercent then
    local curve = CurveConstants and CurveConstants.ScaleTo100
    local ok, value = pcall(UnitHealthPercent, unit, false, curve)
    if ok then entry.pct, entry.havePct = value, true end
  end
  if not entry.havePct and not ns.IsSecret(hp) and not ns.IsSecret(max) and type(hp) == "number" and type(max) == "number"
    and max > 0 then
    entry.pct, entry.havePct = math.floor(hp / max * 100 + 0.5), true
  end
end

BattlegroundBosses.Remember = remember

local function scanUnit(unit, live)
  local boss = identify(unit)
  if not boss then return end
  local entry = seen[boss.key] or { boss = boss }
  seen[boss.key] = entry
  entry.live = true
  live[boss.key] = true
  remember(entry, unit)
end

local function scan()
  local live = {}
  for _, unit in ipairs(FIXED_UNITS) do scanUnit(unit, live) end
  for unit in pairs(plates) do scanUnit(unit, live) end
  for key, entry in pairs(seen) do
    if not live[key] then entry.live = false end
  end
end

-- Gesehene Bosse in fester Reihenfolge (Allianz zuerst): { boss = { key, name, faction }, live, hp, max, pct, havePct };
-- hp, max und pct nur an StatusBar/SetFormattedText reichen. In der Vorschau (Alteractal) zwei Beispiele.
function BattlegroundBosses.Seen()
  if ns.BattlegroundStatus.PreviewKey() == "av" then return { unpack(PREVIEW_SEEN) } end  -- Kopie: Aufrufer hängen Träger an
  local list = {}
  if ns.BattlegroundStatus.SettingsKey() ~= "av" then return list end
  for _, boss in ipairs(BOSSES) do
    if seen[boss.key] then table.insert(list, seen[boss.key]) end
  end
  return list
end

-- Zustand je Einheit für die Prüfung LT626.bg.generalUnit: gemerkte Bosse mit der Angabe, ob die Werte geheim sind
function BattlegroundBosses.Dump()
  local list = {}
  for _, boss in ipairs(BOSSES) do
    local entry = seen[boss.key]
    if entry then
      table.insert(list, { key = boss.key, live = entry.live, hpSecret = ns.IsSecret(entry.hp), maxSecret = ns.IsSecret(entry.max),
        pctSecret = ns.IsSecret(entry.pct), havePct = entry.havePct })
    end
  end
  return list
end

local events = ns.NewEventGroup()
events.Add("NAME_PLATE_UNIT_ADDED", nil, function(unit)
  if unit and not ns.IsSecret(unit) then plates[unit] = true end
end)
events.Add("NAME_PLATE_UNIT_REMOVED", nil, function(unit)
  if unit and not ns.IsSecret(unit) then plates[unit] = nil end
end)
-- Bereits sichtbare Plaketten aufnehmen (nach /reload kommt kein NAME_PLATE_UNIT_ADDED dafür)
local MAX_PLATES = 40
local function seedPlates()
  for index = 1, MAX_PLATES do
    local unit = "nameplate" .. index
    local ok, exists = pcall(UnitExists, unit)
    if ok and not ns.IsSecret(exists) and exists then plates[unit] = true end
  end
end

ns.RegisterEvent("PLAYER_ENTERING_WORLD", function()
  seen, plates = {}, {}
  seedPlates()
end)

local function isWanted()
  return ns.db ~= nil and (ns.db.bgDisplay == true or ns.BattlegroundSettings.Get("bgDisplayMap") == true)
    and ns.BattlegroundSettings.Get("bgDisplayBosses") == true
    and ns.BattlegroundStatus.SettingsKey() == "av" and not ns.BattlegroundStatus.PreviewKey()
end

ns.RegisterApply(function()
  local wanted = isWanted()
  if wanted then seedPlates() end
  events.SetActive(wanted)
end)
ns.Every(SCAN_SECONDS, scan, isWanted)
