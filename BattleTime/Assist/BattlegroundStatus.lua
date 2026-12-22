-- Schlachtfeld-Daten für die Anzeige (UI/BattlegroundDisplay.lua, Einstellung bgDisplay, Standard aus): nur Getter,
-- keine Rahmen.
--   Warteschlange  GetBattlefieldStatus(i) == "queued" (ohne Sperre): GetBattlefieldTimeWaited und
--                  GetBattlefieldEstimatedWaitTime in Millisekunden, wie Blizzards QueueStatusEntry_SetUpBattlefield.
--                  "confirm" (Einlass bereit): GetBattlefieldPortExpiration in Sekunden (nicht in Retail), als Eintrag mit
--                  ready = true; total = größte gesehene Restzeit der Einladung.
--   Geistheiler    GetAreaSpiritHealerTime (Sekunden bis zur nächsten Welle), nur solange der Spieler tot ist.
--   Spielstand     C_PvP.GetActiveMatchState/-Duration (nicht in Classic Era) und START_TIMER (timerType 0 = Beginn).
--   Ziele          C_AreaPoiInfo: Punkte der Karte mit Zeit (IsAreaPOITimed); ob Forever-Schlachtfelder sie melden,
--                  ist ungeprüft (Prüfung LT592.bg.status). Ersatz: Beginn aus den Ansagen des Schlachtfelds
--                  (BattlegroundAnnounce, LT-618) und gelernte Eroberungszeiten (BattlegroundLearned, LT-621); gleiches
--                  Lernen für die Punkte-Rate je gehaltener Basis (Arathibecken, Darkspear Islands LT-617).
--   Teamstand      TeamScores (Widgets oben mittig, auch für den Verlauf), Reinforcements (Alteractal, Verstärkung) und
--                  ShownScores (mit Vorschau) für Fenster und Übersicht (LT-595); BaseState: gehaltene Basen und laufende
--                  Eroberungen für die Siegprognose (Assist/BattlegroundForecast.lua, LT-619).
--   Besitzer       Holder(point): haltende Fraktion eines Punkts; OnAssault(fn): Beobachter beginnender Angriffe (Alarm,
--                  Assist/BattlegroundAlarm.lua, LT-602); Karte und Flaggen zeichnet UI/BattlegroundMap.lua (LT-630, LT-599).
-- Ereignisse nur, solange die Einstellung an ist (ns.NewEventGroup).
local _, ns = ...
if ns.INERT then return end  -- veraltete Basis oder Level Time: Platzhalter-Namespace, keine Rahmen anlegen
local L = ns.L

ns.RegisterDefaults({
  settings = {
    bgDisplay = false,
    bgDisplayCollapsed = false,  -- Einklappen im Schlachtfeld (Klick auf den Kopf)
    bgDisplayQueue = true,
    bgDisplayObjectives = true,
    bgDisplayScore = true,  -- Spielstand der Teams im Fenster und in der Übersicht (LT-595)
    bgDisplayForecast = true,  -- Siegprognose im Fenster (LT-619)
    bgReadySound = true,
  },
})

local BattlegroundStatus = {}
ns.BattlegroundStatus = BattlegroundStatus

local QUEUED = "queued"
local CONFIRM = "confirm"
local BEGIN_TIMER = 0  -- Enum.StartTimerType.PvPBeginTimer
local MS_PER_SECOND = 1000
local WINNER_HORDE, WINNER_ALLIANCE = 0, 1
-- Enum.PvPMatchState (Forever/Retail)
local MATCH_WAITING, MATCH_STARTUP, MATCH_ENGAGED, MATCH_POST_ROUND, MATCH_COMPLETE = 1, 2, 3, 4, 5

local SPIRIT_WAVE_SECONDS = 30  -- Abstand der Wiederbelebungswellen (Fülllänge des Balkens)
local readyTotal = {}  -- [Warteschlangen-Index] = größte gesehene Restzeit der Einladung
local startEndsAt  -- GetTime() am Ende des Start-Countdowns, nil = keiner

-- Zahl oder nil (geheime Werte und Nicht-Zahlen zählen als nicht vorhanden)
local function number(value)
  if ns.IsSecret(value) or type(value) ~= "number" then return nil end
  return value
end

-- Vorschau mit Beispieldaten (/bt preview av|ab|wsg|ds): die Getter unten liefern dann einen laufenden Beispielstand
-- statt der Spieldaten. Nur das Schlachtfeld-Fenster nutzt sie (ShowsBattleground); Übersicht, Kartenzeiten und
-- Verlauf bleiben bei den echten Daten. Nicht gespeichert, endet beim Laden einer Zone.
local PREVIEW_KEYS = { "av", "ab", "wsg", "ds" }
BattlegroundStatus.PREVIEW_KEYS = PREVIEW_KEYS
local PREVIEW_ENGAGED_SECONDS = 449  -- Spielzeit zu Beginn der Vorschau
local previewKey, previewStart

function BattlegroundStatus.IsEnabled()
  return ns.db ~= nil and (ns.db.bgDisplay == true or previewKey ~= nil)
end

function BattlegroundStatus.IsInBattleground()
  return ns.Client.IsInBattleground()
end

function BattlegroundStatus.IsPreviewKey(key)
  for _, known in ipairs(PREVIEW_KEYS) do
    if known == key then return true end
  end
  return false
end

function BattlegroundStatus.PreviewKey() return previewKey end

-- Schlachtfeld für die Einstellungen je Schlachtfeld (Lib/BattlegroundSettings.lua, LT-632): "av", "ab", "wsg", "ds"
-- (wie PREVIEW_KEYS), in der Vorschau deren Schlüssel; nil in anderen Schlachtfeldern und außerhalb
local SETTINGS_KEYS = { alterac = "av", arathi = "ab", warsong = "wsg", darkspear = "ds" }  -- QueueMessage.KeyFor
function BattlegroundStatus.SettingsKey()
  if previewKey then return previewKey end
  if not (GetInstanceInfo and ns.Client.IsInBattleground()) then return nil end
  return SETTINGS_KEYS[ns.QueueMessage.KeyFor((GetInstanceInfo()))]
end
ns.BattlegroundSettings.SetKeyProvider(BattlegroundStatus.SettingsKey)

-- Im Schlachtfeld oder in der Vorschau: das Fenster zeigt dann den Schlachtfeld-Inhalt
function BattlegroundStatus.ShowsBattleground()
  return previewKey ~= nil or ns.Client.IsInBattleground()
end

-- Name des Schlachtfelds, wie der Client es nennt (Schlachtfeld-Liste von Blizzard, je Sprache korrekt); key wie in
-- QueueMessage.KeyFor ("alterac", "arathi", "warsong", "darkspear"); nil, solange die Liste leer ist oder der Name fehlt
local clientNames  -- Schlüssel -> Name aus GetBattlegroundInfo; einmal gelesen, sobald die Liste Einträge hat
local function readClientNames()
  if not GetNumBattlegroundTypes then return nil end
  local count = GetNumBattlegroundTypes() or 0
  if ns.IsSecret(count) or count == 0 then return nil end
  local names = {}
  for index = 1, count do
    local name
    if C_PvP and C_PvP.GetBattlegroundInfo then
      local info = C_PvP.GetBattlegroundInfo(index)
      name = type(info) == "table" and info.name
    elseif GetBattlegroundInfo then
      name = GetBattlegroundInfo(index)
    end
    local key = type(name) == "string" and not ns.IsSecret(name) and ns.QueueMessage.KeyFor(name)
    if key and not names[key] then names[key] = name end
  end
  return names
end

function BattlegroundStatus.ClientName(key)
  clientNames = clientNames or readClientNames()
  return clientNames and clientNames[key]
end

-- Vorschau-Schlüssel -> Schlüssel der Warteschlangen-Nachricht
local PREVIEW_QUEUE_KEYS = { av = "alterac", ab = "arathi", wsg = "warsong", ds = "darkspear" }

-- Kartenname für den Fenstertitel: in der Vorschau der Beispielname, im Schlachtfeld GetInstanceInfo (nie geheim);
-- nil, wenn unbekannt
function BattlegroundStatus.MapName()
  if previewKey then return string.format(L.BG_PREVIEW_TITLE, BattlegroundStatus.PreviewName(previewKey)) end
  if not (GetInstanceInfo and ns.Client.IsInBattleground()) then return nil end
  local name = GetInstanceInfo()
  if ns.IsSecret(name) or type(name) ~= "string" or name == "" then return nil end
  return name
end

-- Name des Beispiel-Schlachtfelds: der des Clients, sonst unser Text
function BattlegroundStatus.PreviewName(key)
  return BattlegroundStatus.ClientName(PREVIEW_QUEUE_KEYS[key]) or L["BT_PREVIEW_NAME_" .. key:upper()]
end

-- Mit Level Time liegt dessen Einstellungsseite in einem anderen Namensraum: der Knopf dort ruft diesen Haken
if ns.HOSTED then
  LevelTimerAPI.CycleBattlegroundPreview = function() return BattlegroundStatus.CyclePreview() end
  LevelTimerAPI.StopBattlegroundPreview = function() return BattlegroundStatus.StopPreview() end
  LevelTimerAPI.BattlegroundPreviewKey = function() return BattlegroundStatus.PreviewKey() end
  LevelTimerAPI.BattlegroundPreviewButtonText = function() return BattlegroundStatus.PreviewButtonText() end
end

-- Beispielziele je Schlachtfeld; Texte erst beim Aufruf, damit die Sprache stimmt. Symbole wie CONTESTED_ICONS und
-- TOWER_ICONS weiter unten (umkämpft: Angreifer, Zeit läuft; sonst ein gehaltener Turm bzw. Friedhof).
local function previewPoints(key)
  if key == "av" then
    return {
      { id = 1, name = L.BG_PREVIEW_AV_TOWER, textureIndex = 9, attacker = "Alliance", seconds = 210, total = 300 },
      { id = 2, name = L.BG_PREVIEW_AV_GRAVEYARD, textureIndex = 14, attacker = "Horde", seconds = 95, total = 300 },
      { id = 3, name = L.BG_PREVIEW_AV_TOWER, textureIndex = 10 },
      { id = 4, name = L.BG_PREVIEW_AV_TOWER, textureIndex = 10 },
      { id = 5, name = L.BG_PREVIEW_AV_TOWER, textureIndex = 11 },
      { id = 6, name = L.BG_PREVIEW_AV_GRAVEYARD, textureIndex = 13 },
      { id = 7, name = L.BG_PREVIEW_AV_GRAVEYARD, textureIndex = 15 },
    }
  elseif key == "ab" then
    return {
      { id = 1, name = L.BG_PREVIEW_STABLES, textureIndex = 37, attacker = "Alliance", seconds = 12, total = 60 },
      { id = 2, name = L.BG_PREVIEW_FORGE, textureIndex = 27, attacker = "Horde", seconds = 41, total = 60 },
    }
  elseif key == "ds" then
    return { { id = 1, name = L.BG_PREVIEW_MINE, textureIndex = 17, attacker = "Horde", seconds = 33, total = 60 } }
  end
  return {}  -- Warsongschlucht: Flaggen haben keine Eroberungszeit, es bleibt der Spielstand
end

-- key = "av", "ab", "wsg", "ds" oder nil (aus); gibt zurück, ob die Vorschau danach an ist
function BattlegroundStatus.SetPreview(key)
  -- im echten Schlachtfeld keine Vorschau: sie ersetzte Ziele, Spielstand und Dauer für Fenster, Teilen und Verlauf
  if key and BattlegroundStatus.IsInBattleground() then
    ns.Print(L.BT_PREVIEW_UNAVAILABLE)
    key = nil
  end
  previewKey, previewStart = key, key and GetTime() or nil
  if ns.db then ns.ApplySettings() end
  return previewKey ~= nil
end

-- Chatzeile zum Stand der Vorschau (/bt preview und Knöpfe); nach einer abgelehnten Vorschau im Schlachtfeld still
function BattlegroundStatus.AnnouncePreview(active)
  if not active and BattlegroundStatus.IsInBattleground() then return end
  ns.Print(active and string.format(L.BT_PREVIEW_ON, BattlegroundStatus.PreviewName(previewKey)) or L.BT_PREVIEW_OFF)
end

-- Vorschau beenden (Einstellungen: Seitenwechsel, Schließen); meldet es im Chat, wenn eine lief
function BattlegroundStatus.StopPreview()
  if not previewKey then return end
  BattlegroundStatus.SetPreview(nil)
  BattlegroundStatus.AnnouncePreview(false)
end

-- Nächstes Schlachtfeld der Reihe, nach dem letzten aus; meldet den neuen Stand im Chat
-- Beschriftung des Vorschau-Knopfs während der Vorschau: nächstes Schlachtfeld oder "Vorschau beenden" beim letzten
function BattlegroundStatus.PreviewButtonText()
  for index, key in ipairs(PREVIEW_KEYS) do
    if key == previewKey then
      local nextKey = PREVIEW_KEYS[index + 1]
      return nextKey and string.format(L.BT_PREVIEW_NEXT, BattlegroundStatus.PreviewName(nextKey)) or L.OPTIONS_PREVIEW_STOP
    end
  end
end

function BattlegroundStatus.CyclePreview()
  local nextIndex = 1
  for index, key in ipairs(PREVIEW_KEYS) do
    if key == previewKey then nextIndex = index + 1 end
  end
  local active = BattlegroundStatus.SetPreview(PREVIEW_KEYS[nextIndex])
  BattlegroundStatus.AnnouncePreview(active)
  return active
end

-- Wartende Schlachtfelder: { { name, waited, estimated } } in Sekunden; estimated nil = unbekannt. Einladungen mit
-- Restzeit (Einlass bereit) stehen vorn als { name, ready = true, seconds, total }.
function BattlegroundStatus.Queues()
  local queues, ready = {}, {}
  if not (GetBattlefieldStatus and GetMaxBattlefieldID and GetBattlefieldTimeWaited) then return queues end
  local confirming = {}
  for index = 1, GetMaxBattlefieldID() or 0 do
    local status, mapName, _, _, suspend = GetBattlefieldStatus(index)
    if not ns.IsSecret(status) and not ns.IsSecret(mapName) and mapName then
      if status == CONFIRM then
        local seconds = GetBattlefieldPortExpiration and number(GetBattlefieldPortExpiration(index))
        if seconds and seconds > 0 then
          confirming[index] = true
          readyTotal[index] = math.max(readyTotal[index] or 0, seconds)
          table.insert(ready, { name = mapName, ready = true, seconds = seconds, total = readyTotal[index] })
        end
      elseif status == QUEUED and not ns.IsSecret(suspend) and not suspend then
        local waited = number(GetBattlefieldTimeWaited(index))
        local estimated = GetBattlefieldEstimatedWaitTime and number(GetBattlefieldEstimatedWaitTime(index))
        if waited then
          table.insert(queues, {
            name = mapName, waited = waited / MS_PER_SECOND,
            estimated = estimated and estimated > 0 and estimated / MS_PER_SECOND or nil,
          })
        end
      end
    end
  end
  for index in pairs(readyTotal) do
    if not confirming[index] then readyTotal[index] = nil end
  end
  for _, entry in ipairs(queues) do table.insert(ready, entry) end
  return ready
end

-- Sekunden bis zur nächsten Geistheiler-Welle, nil wenn der Spieler lebt, nicht im Schlachtfeld ist oder es keine
-- Angabe gibt
function BattlegroundStatus.SpiritHealerSeconds()
  if previewKey then return nil end
  if not GetAreaSpiritHealerTime or not BattlegroundStatus.IsInBattleground() then return nil end
  local dead = UnitIsDeadOrGhost("player")
  if ns.IsSecret(dead) or not dead then return nil end
  local seconds = number(GetAreaSpiritHealerTime())
  return seconds and seconds > 0 and seconds or nil
end

BattlegroundStatus.SPIRIT_WAVE_SECONDS = SPIRIT_WAVE_SECONDS

-- Enum.PvPMatchState, nil ohne die Funktion (Classic Era) oder außerhalb eines Schlachtfelds
function BattlegroundStatus.MatchState()
  if previewKey then return MATCH_ENGAGED end
  if not (C_PvP and C_PvP.GetActiveMatchState) or not BattlegroundStatus.IsInBattleground() then return nil end
  return number(C_PvP.GetActiveMatchState())
end

function BattlegroundStatus.IsPreparing()
  local state = BattlegroundStatus.MatchState()
  -- Classic Era kennt keinen Spielstand: dort zeigt nur der laufende Start-Countdown die Vorbereitung an
  if state == nil then return BattlegroundStatus.IsInBattleground() and BattlegroundStatus.StartSecondsLeft() ~= nil end
  return state == MATCH_WAITING or state == MATCH_STARTUP
end

function BattlegroundStatus.IsEngaged()
  return BattlegroundStatus.MatchState() == MATCH_ENGAGED
end

function BattlegroundStatus.IsEnded()
  local state = BattlegroundStatus.MatchState()
  return state == MATCH_POST_ROUND or state == MATCH_COMPLETE
end

-- Spielzeit in Sekunden, nil ohne Angabe
function BattlegroundStatus.Duration()
  if previewKey then return PREVIEW_ENGAGED_SECONDS + GetTime() - previewStart end
  if not (C_PvP and C_PvP.GetActiveMatchDuration) then return nil end
  return number(C_PvP.GetActiveMatchDuration())
end

-- "Horde" oder "Alliance"; nil bei Unentschieden, unbekannt oder ohne Angabe
function BattlegroundStatus.Winner()
  if not GetBattlefieldWinner then return nil end
  local winner = number(GetBattlefieldWinner())
  if winner == WINNER_HORDE then return "Horde" end
  if winner == WINNER_ALLIANCE then return "Alliance" end
  return nil
end

-- Punktestand der Teams aus den Widgets oben mittig (wie Fojji: Doppelbalken links = Allianz, rechts = Horde; sonst
-- die ersten beiden Textwidgets "n/max" in Reihenfolge): { Alliance = n, Horde = n, goal = max oder nil }; nil ohne
-- lesbare Werte. Die Widget-Funktionen haben keine geheimen Rückgabewerte (UIWidgetManagerDocumentation), geprüft wird
-- trotzdem. Bei Textwidgets zusätzlich carrying = { Alliance = bool, Horde = bool }: das Widget zeigt das blinkende
-- Flaggen-Symbol (state ShownWithDynamicIconFlashing, Technik von Forever BG; Prüfung LT671.bg.flagState).
local WIDGET_ICON_AND_TEXT, WIDGET_DOUBLE_STATUS_BAR = 0, 3  -- Enum.UIWidgetVisualizationType
local ICON_FLASHING = 2  -- Enum.IconAndTextWidgetState.ShownWithDynamicIconFlashing
local MIN_GOAL = 100  -- kleinere Höchstwerte sind kein Siegpunktestand (Flaggen "n/3" ausgenommen: dort ist es das Ziel)

local function topCenterWidgets()
  local widgets = C_UIWidgetManager
  if not (widgets and widgets.GetTopCenterWidgetSetID and widgets.GetAllWidgetsBySetID) then return nil end
  local list = widgets.GetAllWidgetsBySetID(widgets.GetTopCenterWidgetSetID())
  return type(list) == "table" and list or nil
end

function BattlegroundStatus.TeamScores()
  local list = topCenterWidgets()
  if not list then return nil end
  local widgets = C_UIWidgetManager
  local singles = {}
  for _, widget in ipairs(list) do
    local id, kind = number(widget.widgetID), number(widget.widgetType)
    if id and kind == WIDGET_DOUBLE_STATUS_BAR and widgets.GetDoubleStatusBarWidgetVisualizationInfo then
      local info = widgets.GetDoubleStatusBarWidgetVisualizationInfo(id)
      local alliance, horde = type(info) == "table" and number(info.leftBarValue), type(info) == "table" and number(info.rightBarValue)
      if alliance and horde then
        local goal = number(info.leftBarMax)
        return { Alliance = alliance, Horde = horde, goal = goal and goal >= MIN_GOAL and goal or nil }
      end
    elseif id and kind == WIDGET_ICON_AND_TEXT and widgets.GetIconAndTextWidgetVisualizationInfo then
      local info = widgets.GetIconAndTextWidgetVisualizationInfo(id)
      local text = type(info) == "table" and info.text
      local score, goal = false, nil
      if type(text) == "string" and not ns.IsSecret(text) then score, goal = text:match("(%d+)%s*/%s*(%d+)") end
      if score then
        table.insert(singles, { score = tonumber(score), goal = tonumber(goal), order = number(widget.orderIndex) or #singles,
          carrying = number(info.state) == ICON_FLASHING })
      end
    end
  end
  if #singles < 2 then return nil end
  table.sort(singles, function(a, b) return a.order < b.order end)
  return { Alliance = singles[1].score, Horde = singles[2].score, goal = singles[1].goal,
    carrying = { Alliance = singles[1].carrying, Horde = singles[2].carrying } }
end

-- Verstärkung der Teams im Alteractal (Textwidgets oben mittig in Reihenfolge, jeweils die erste Zahl): { Alliance = n,
-- Horde = n }; nil ohne zwei lesbare Texte. Wortlaut und Reihenfolge in Forever sind ungeprüft (Prüfung LT595.bg.widgets),
-- deshalb getrennt von TeamScores (das den Verlauf füllt).
function BattlegroundStatus.Reinforcements()
  local list = topCenterWidgets()
  local widgets = C_UIWidgetManager
  if not (list and widgets.GetIconAndTextWidgetVisualizationInfo) then return nil end
  local singles = {}
  for _, widget in ipairs(list) do
    local id = number(widget.widgetID)
    if id and number(widget.widgetType) == WIDGET_ICON_AND_TEXT then
      local info = widgets.GetIconAndTextWidgetVisualizationInfo(id)
      local text = type(info) == "table" and info.text
      local value = type(text) == "string" and not ns.IsSecret(text) and text:match("(%d+)")
      if value then table.insert(singles, { score = tonumber(value), order = number(widget.orderIndex) or #singles }) end
    end
  end
  if #singles < 2 then return nil end
  table.sort(singles, function(a, b) return a.order < b.order end)
  return { Alliance = singles[1].score, Horde = singles[2].score }
end

-- Beispielstände der Vorschau (Fenster-Zeilen und Prognose)
local PREVIEW_SCORES = {
  av = { Alliance = 380, Horde = 410 },
  ab = { Alliance = 1130, Horde = 960, goal = 2000 },
  wsg = { Alliance = 1, Horde = 2, goal = 3 },
  ds = { Alliance = 1210, Horde = 1480, goal = 2000 },
}
local PREVIEW_HELD = { Alliance = 3, Horde = 2 }  -- gehaltene Basen der Vorschau

-- Stand fürs Fenster: Beispiel in der Vorschau, im Alteractal die Verstärkung (zweiter Wert true), sonst TeamScores
function BattlegroundStatus.ShownScores()
  if previewKey then return PREVIEW_SCORES[previewKey], previewKey == "av" end
  if BattlegroundStatus.SettingsKey() == "av" then return BattlegroundStatus.Reinforcements(), true end
  return BattlegroundStatus.TeamScores(), false
end

-- "Horde"/"Alliance" einer Einheit für die laufende Partie, nil ohne lesbaren Wert. Söldner (Forever/Retail) kämpfen
-- für die Gegenseite, UnitFactionGroup bleibt die Heimatfraktion (Blizzard_UnitFrame/Shared/UnitFrameUtil.lua)
local OPPOSITE = { Horde = "Alliance", Alliance = "Horde" }
function BattlegroundStatus.Faction(unit)
  local faction = UnitFactionGroup and UnitFactionGroup(unit)
  if ns.IsSecret(faction) then return nil end
  if UnitIsMercenary then
    local mercenary = UnitIsMercenary(unit)
    if not ns.IsSecret(mercenary) and mercenary then return OPPOSITE[faction] end
  end
  return faction
end

-- Eigene Rangliste-Zeile. Zuerst über die eigene GUID (C_PvP.GetScoreInfoByPlayerGuid, Forever/Retail): deren Name
-- ist genau der Name der Rangliste. Sonst Vorname ohne Realm (umbenannte Realms passen nicht zu GetRealmName), Klasse
-- und Fraktion (Forever erlaubt gleiche Vornamen).
local function shortName(name)
  return name:match("^([^%-]+)") or name
end

function BattlegroundStatus.OwnIdentity()
  local faction = BattlegroundStatus.Faction("player")
  local own = {
    name = UnitName("player"),
    classToken = select(2, UnitClass("player")),
    faction = faction == "Horde" and WINNER_HORDE or faction == "Alliance" and WINNER_ALLIANCE or nil,
  }
  local guid = UnitGUID and UnitGUID("player")
  if C_PvP and C_PvP.GetScoreInfoByPlayerGuid and guid and not ns.IsSecret(guid) then
    local info = C_PvP.GetScoreInfoByPlayerGuid(guid)
    if type(info) == "table" and type(info.name) == "string" and not ns.IsSecret(info.name) then
      own.scoreName = info.name
    end
  end
  return own
end

function BattlegroundStatus.IsOwn(info, own)
  local name = info.name
  if ns.IsSecret(name) or type(name) ~= "string" or info.classToken ~= own.classToken then return false end
  if own.scoreName then return name == own.scoreName end
  return shortName(name) == own.name and info.faction == own.faction
end

-- Eigene Werte als Tabelle der Übersicht-Felder (killingBlows, deaths, honorableKills, honorGained, damageDone,
-- healingDone), nil ohne eigene Zeile. Die Zahlen sind im Spiel während der Partie geheim (Forever): nur durchreichen.
-- Zuerst über die eigene GUID (Forever/Retail), sonst die Rangliste durchsuchen (Era: GetBattlefieldScore).
function BattlegroundStatus.OwnScore()
  local guid = UnitGUID and UnitGUID("player")
  if C_PvP and C_PvP.GetScoreInfoByPlayerGuid and guid and not ns.IsSecret(guid) then
    local info = C_PvP.GetScoreInfoByPlayerGuid(guid)
    if type(info) == "table" then return info end
  end
  local count = number(GetNumBattlefieldScores and GetNumBattlefieldScores())
  if not count then return nil end
  local own = BattlegroundStatus.OwnIdentity()
  for index = 1, count do
    local info
    if C_PvP and C_PvP.GetScoreInfo then
      info = C_PvP.GetScoreInfo(index)
    elseif GetBattlefieldScore then
      local name, kb, hk, deaths, honor, faction, _, _, _, classToken, damage, healing = GetBattlefieldScore(index)
      info = { name = name, killingBlows = kb, honorableKills = hk, deaths = deaths, honorGained = honor,
        faction = faction, classToken = classToken, damageDone = damage, healingDone = healing }
    end
    if type(info) == "table" and BattlegroundStatus.IsOwn(info, own) then return info end
  end
  return nil
end

-- Restsekunden bis zum Start (START_TIMER), nil ohne laufenden Countdown
function BattlegroundStatus.StartSecondsLeft()
  if not startEndsAt then return nil end
  local left = startEndsAt - GetTime()
  if left <= 0 then
    startEndsAt = nil
    return nil
  end
  return left
end

-- Eroberungszeit: Forever liefert für umkämpfte Punkte keine Restzeit (GetAreaPOISecondsLeft bleibt nil, Debug-Log AV
-- 06.12.2026). Jeder Zustand ist ein eigener Kartenpunkt mit eigener ID; ein umkämpfter erscheint beim Angriff und
-- verschwindet nach der Eroberungszeit. Restzeit = Dauer - Zeit seit dem Beginn des Angriffs. Beginn, in dieser
-- Reihenfolge: Ansage des Schlachtfelds (Assist/BattlegroundAnnounce.lua, exakt), gemerkter exakter Beginn vor einem
-- /reload (db.bgAssaultStarts), sonst das erste Sehen des Symbols (beim Betreten oder nach einem /reload mitten im
-- Angriff nur eine obere Grenze: "ungefähr", mit "~"). Dauer: gelernter Wert (Tracking/BattlegroundLearned.lua, aus
-- exakten Angriffen: Beginn bis Besitzwechsel), sonst Standard. Umkämpft-Symbole und Dauern wie im Addon Capping
-- (Core.lua, Forever/Retail-Symbole; AV 300 s, AB 60 s), AV im Debug-Log nachgemessen (5:01).
-- textureIndex des umkämpften Symbols -> angreifende Fraktion
local CONTESTED_ICONS = {
  [4] = "Alliance", [14] = "Horde",     -- Friedhof
  [9] = "Alliance", [12] = "Horde",     -- Turm/Bunker
  [17] = "Alliance", [19] = "Horde",    -- Mine
  [22] = "Alliance", [24] = "Horde",    -- Sägewerk
  [27] = "Alliance", [29] = "Horde",    -- Schmiede
  [32] = "Alliance", [34] = "Horde",    -- Hof
  [37] = "Alliance", [39] = "Horde",    -- Ställe
}
-- textureIndex des gehaltenen Symbols -> haltende Fraktion: Basen (Mine, Sägewerk, Schmiede, Hof, Ställe; Punkte-Rate)
-- und Friedhöfe (Ende einer Eroberung); Türme zählen nicht (nach dem Angriff zerstört)
local BASE_HELD_ICONS = {
  Alliance = { [18] = true, [23] = true, [28] = true, [33] = true, [38] = true },
  Horde = { [20] = true, [25] = true, [30] = true, [35] = true, [40] = true },
}
local HELD_ICONS = {
  Alliance = { [15] = true },
  Horde = { [13] = true },
}
for faction, icons in pairs(BASE_HELD_ICONS) do
  for index in pairs(icons) do HELD_ICONS[faction][index] = true end
end
-- Schlachtfeld-Schlüssel (SettingsKey) nach Instanz-ID (GetInstanceInfo, 8. Wert); andere über den Namen
local INSTANCE_KEYS = { [30] = "av", [529] = "ab" }
-- Standard-Eroberungszeit in Sekunden je Schlachtfeld-Schlüssel
local DEFAULT_CAPTURE_SECONDS = { av = 300, ab = 60, ds = 60 }
-- Standardzeit nur angenommen (Fojji-Annahme, im Spiel nicht gemessen): "~", bis genug Angriffe gelernt sind (LT-617)
local ASSUMED_CAPTURE = { ds = true }
local BASE_POINT_KEYS = { ab = true, ds = true }  -- Punkte je gehaltener Basis (Punkte-Rate lernen)
local ANNOUNCE_WINDOW_SECONDS = 10  -- so nah müssen Ansage und umkämpftes Symbol beieinander liegen
local assaults = {}  -- [Kartenpunkt-ID] = { at, exact, approx, attacker, lname, mapID } je laufendem Angriff
local announced = {}  -- [kleingeschriebener Name] = { at, attacker }: Ansage, deren Symbol noch nicht gesehen wurde
local pointNames = {}  -- [kleingeschriebener Name] = true: Ziele der Karte beim letzten Points()
local baselineDone = false
local paceState = {}  -- [Fraktion] = { score, held, heldAt, tickAt } für die Punkte-Rate

ns.RegisterEvent("PLAYER_ENTERING_WORLD", function(_, isReloadingUi)
  assaults, announced, pointNames, paceState, baselineDone = {}, {}, {}, {}, false
  -- gemerkte Anfänge gelten nur über ein /reload: sonst gehörten sie zu einer anderen Partie
  if ns.db and not isReloadingUi then ns.db.bgAssaultStarts = {} end
end)

-- Unbekannte Schlachtfelder (neue Forever-Karten, Auge des Sturms u. a.): Standarddauer, in der Anzeige als "~"
-- (geschätzt) markiert. Wie bei Fojji die Rückfall-Definition, die Punkte kommen aus den gemeldeten Kartenpunkten.
local FALLBACK_CAPTURE_SECONDS = 60

-- Schlüssel des Schlachtfelds ("av", "ab", "wsg", "ds"), nil bei unbekannten
local function battlegroundKey()
  if not GetInstanceInfo then return nil end
  local instanceID = select(8, GetInstanceInfo())
  if not ns.IsSecret(instanceID) and INSTANCE_KEYS[instanceID] then return INSTANCE_KEYS[instanceID] end
  return BattlegroundStatus.SettingsKey()
end

-- Eroberungszeit des Schlachtfelds und ob sie nur geschätzt ist (angenommen oder unbekanntes Schlachtfeld)
local function captureInfo(key)
  local learned = ns.BattlegroundLearned.CaptureSeconds(key)
  if learned then return learned, false end
  local default = DEFAULT_CAPTURE_SECONDS[key]
  if default then return default, ASSUMED_CAPTURE[key] == true end
  return FALLBACK_CAPTURE_SECONDS, true
end

-- Gemerkte Anfänge laufender Angriffe (überleben /reload): [Punkt-ID] = { at = GetTime(), mapID }; nil vor dem Login
local function savedStarts()
  if not ns.db then return nil end
  if type(ns.db.bgAssaultStarts) ~= "table" then ns.db.bgAssaultStarts = {} end
  return ns.db.bgAssaultStarts
end

local function saveStart(id, record)
  local saved = savedStarts()
  if saved then saved[id] = record and { at = record.at, mapID = record.mapID } or nil end
end

-- Beobachter eines beginnenden Angriffs (Alarm, Assist/BattlegroundAlarm.lua, LT-602): fn(kleingeschriebener Name,
-- angreifende Fraktion oder nil). Gemeldet wird je Quelle (Ansage und Kartensymbol), das Entprellen macht der Beobachter.
local assaultListeners = {}
function BattlegroundStatus.OnAssault(fn) table.insert(assaultListeners, fn) end
local function notifyAssault(lname, attacker)
  for _, fn in ipairs(assaultListeners) do ns.SafeCall(fn, lname, attacker) end
end

-- Neuer umkämpfter Punkt: Beginn aus der Ansage, sonst aus dem gemerkten Beginn, sonst jetzt (ungefähr, wenn der Angriff
-- schon beim Betreten lief)
local function newAssault(id, name, attacker, mapID, capture)
  local now = GetTime()
  local record = { attacker = attacker, lname = name:lower(), mapID = mapID }
  local note = announced[record.lname]
  if note and now - note.at <= ANNOUNCE_WINDOW_SECONDS and (not note.attacker or note.attacker == attacker) then
    record.at, record.exact = note.at, true
    announced[record.lname] = nil
  end
  local saved = not record.exact and savedStarts() and savedStarts()[id]
  if type(saved) == "table" and type(saved.at) == "number" and saved.mapID == mapID
    and now - saved.at >= 0 and now - saved.at < capture then
    record.at, record.exact = saved.at, true
  end
  if not record.at then record.at, record.approx = now, not baselineDone end
  if record.exact then saveStart(id, record) end
  if not record.approx then notifyAssault(record.lname, attacker) end  -- beim Betreten laufende Angriffe sind keine neuen
  return record
end

-- Restzeit eines umkämpften Punkts; zweiter Wert = Beginn nur ungefähr bekannt
local function contestedSecondsLeft(id, name, attacker, mapID, capture)
  local record = assaults[id]
  if not record then
    record = newAssault(id, name, attacker, mapID, capture)
    assaults[id] = record
  end
  local left = capture - (GetTime() - record.at)
  return left > 0 and left or nil, record.approx
end

-- Ansage "X greift Y an" (Assist/BattlegroundAnnounce.lua): exakter Beginn des Angriffs auf das Ziel name. Das Symbol
-- erscheint kurz vor oder nach der Ansage; ist es schon da, wird sein Beginn korrigiert, sonst merkt sich die Ansage
-- den Zeitpunkt für das Symbol.
function BattlegroundStatus.NoteAnnouncedAssault(name, attacker)
  local lname, now = name:lower(), GetTime()
  notifyAssault(lname, attacker)
  for id, record in pairs(assaults) do
    if record.lname == lname and not record.exact and now - record.at <= ANNOUNCE_WINDOW_SECONDS
      and (not attacker or attacker == record.attacker) then
      record.at, record.exact, record.approx = now, true, false
      saveStart(id, record)
      return true
    end
  end
  announced[lname] = { at = now, attacker = attacker }
  return false
end

-- Namen (klein) der Ziele auf der Karte des Spielers beim letzten Points(), für das Erkennen in Ansagen
function BattlegroundStatus.PointNames() return pointNames end

-- Besitzwechsel eines genau beobachteten Angriffs: hält der Angreifer den Punkt jetzt, zählt Beginn bis jetzt als
-- gelernte Eroberungszeit (verteidigt oder zerstört: nichts lernen)
local function finishAssault(record, list, key, expected)
  if not (record.exact and key) then return end
  local held = HELD_ICONS[record.attacker]
  for _, point in ipairs(list) do
    if held and held[point.textureIndex] and point.name:lower() == record.lname then
      local took = GetTime() - record.at
      local stored = ns.BattlegroundLearned.RecordCapture(key, took, expected)
      ns.Debug("bgcapture", "%s captured by %s after %s s, learned: %s", record.lname, record.attacker, took, stored)
      return
    end
  end
end

-- Kartenpunkt-ID des Spielers (nil außerhalb eines Schlachtfelds)
function BattlegroundStatus.MapID()
  if not (C_Map and C_Map.GetBestMapForUnit) or not BattlegroundStatus.IsInBattleground() then return nil end
  return number(C_Map.GetBestMapForUnit("player"))
end

-- Normierte Kartenposition (0..1) eines Punkts, nil ohne Angabe
local function position(info)
  local vector = info.position
  if type(vector) ~= "table" or not vector.GetXY then return nil end
  local x, y = vector:GetXY()
  x, y = number(x), number(y)
  return x and y and { x = x, y = y } or nil
end

-- Alle Ziele der Karte des Spielers (Türme, Bunker, Friedhöfe, Basen): { { id, name, textureIndex, atlasName,
-- attacker, seconds, total, position } }, sortiert nach id (stabile Anordnung). attacker = angreifende Fraktion bei
-- umkämpften Punkten. seconds = Restzeit: vom Spiel, sonst aus der Eroberungszeit (oben); nil ohne laufende Zeit.
-- total = Eroberungszeit des Schlachtfelds (nur bei umkämpften Punkten, sonst nil); position = { x, y } auf der Karte.
function BattlegroundStatus.Points()
  local list = {}
  if previewKey then
    -- laufender Countdown: Restzeit zählt herunter und beginnt wieder bei voller Zeit
    for _, point in ipairs(previewPoints(previewKey)) do
      if point.seconds then point.seconds = (point.seconds - (GetTime() - previewStart)) % point.total end
      if point.seconds and point.seconds <= 0 then point.seconds = point.total end
      table.insert(list, point)
    end
    return list
  end
  local poi = C_AreaPoiInfo
  if not (poi and poi.GetAreaPOIForMap and poi.GetAreaPOIInfo and C_Map and C_Map.GetBestMapForUnit)
    or not BattlegroundStatus.IsInBattleground() then
    return list
  end
  local mapID = BattlegroundStatus.MapID()
  if not mapID then return list end
  local key = battlegroundKey()
  local capture, estimated = captureInfo(key)
  local contested = {}
  local names = {}
  for _, id in ipairs(poi.GetAreaPOIForMap(mapID) or {}) do
    local info = poi.GetAreaPOIInfo(mapID, id)
    local name = type(info) == "table" and info.name
    if name and not ns.IsSecret(name) and number(id) then
      name = name:gsub("%s+", " ")  -- Forever schreibt manche Namen mit doppeltem Leerzeichen ("Östlicher  Frostwolfturm")
      local seconds
      if poi.IsAreaPOITimed and poi.GetAreaPOISecondsLeft then
        local timed = poi.IsAreaPOITimed(id)
        if not ns.IsSecret(timed) and timed then seconds = number(poi.GetAreaPOISecondsLeft(id)) end
      end
      local atlasName = info.atlasName
      local textureIndex = number(info.textureIndex)
      local attacker = textureIndex and CONTESTED_ICONS[textureIndex]
      if attacker then contested[id] = true end
      local measured, approx = false, nil  -- measured: Zeit aus der Dauer statt vom Spiel; approx: Beginn unbekannt
      if attacker and not (seconds and seconds > 0) then
        seconds, approx = contestedSecondsLeft(id, name, attacker, mapID, capture)
        measured = true
      end
      names[name:lower()] = true
      table.insert(list, {
        id = id, name = name, textureIndex = textureIndex, attacker = attacker, total = attacker and capture or nil,
        position = position(info),
        atlasName = type(atlasName) == "string" and not ns.IsSecret(atlasName) and atlasName or nil,
        seconds = seconds and seconds > 0 and seconds or nil,
        estimated = (measured and (estimated or approx) and seconds ~= nil) or nil,
      })
    end
  end
  -- verteidigt oder erobert: Punkt-ID ist weg; ein neuer Angriff (gleiche ID) beginnt wieder bei voller Zeit. Ohne
  -- gemeldete Punkte (Karte noch nicht geladen) bleibt alles, wie es ist.
  if #list > 0 then
    local expected = not estimated and capture or nil
    for id, record in pairs(assaults) do
      if not contested[id] then
        finishAssault(record, list, key, expected)
        assaults[id] = nil
      end
    end
    for id in pairs(savedStarts() or {}) do
      if not contested[id] then saveStart(id, nil) end
    end
    pointNames, baselineDone = names, true
  end
  table.sort(list, function(a, b) return a.id < b.id end)
  return list
end

-- Der Beginn eines Angriffs wird nur beim Abfragen von Points() gemerkt: im Schlachtfeld einmal je Sekunde abfragen,
-- sobald ein Verbraucher (Fensterziele, Kartenbalken, Übersicht) an ist, sonst zeigt ein später geöffnetes Fenster
-- (Tab, Karte) für einen längst laufenden Angriff die volle Zeit.
local POLL_SECONDS = 1

-- Fragt jemand die Ziele ab (Fensterziele, Kartenbalken, Übersicht)? Dann liest auch die Ansage-Auswertung mit.
function BattlegroundStatus.PointsWanted(db)
  local settings = ns.BattlegroundSettings
  return settings.Get("bgMapTimers") == true or db.bgOverview == true or db.bgAlarm == true
    or settings.Get("bgDisplayMap") == true
    or (db.bgDisplay == true and settings.Get("bgDisplayObjectives") == true)
end

-- Gehaltene Basen je Fraktion aus den Punkten: { Alliance = n, Horde = n } (umkämpfte zählen für niemanden)
local function heldBases(points)
  local held = {}
  for faction, icons in pairs(BASE_HELD_ICONS) do
    held[faction] = 0
    for _, point in ipairs(points) do
      if icons[point.textureIndex] then held[faction] = held[faction] + 1 end
    end
  end
  return held
end

-- Für die Siegprognose (LT-619): gehaltene Basen und laufende Eroberungen { { seconds, attacker } } (Restzeit bis zur
-- Übernahme durch den Angreifer). In der Vorschau gehaltene Basen aus PREVIEW_HELD.
function BattlegroundStatus.BaseState()
  local points = BattlegroundStatus.Points()
  local running = {}
  for _, point in ipairs(points) do
    if point.attacker and point.seconds then table.insert(running, { seconds = point.seconds, attacker = point.attacker }) end
  end
  return { held = previewKey and PREVIEW_HELD or heldBases(points), assaults = running }
end

-- Punkte-Rate lernen (Basen-Schlachtfelder): steigt der Spielstand einer Fraktion, ist (Anstieg / Zeit seit dem letzten
-- Anstieg) die Rate bei der Zahl ihrer gehaltenen Basen, wenn sich diese Zahl seit dem letzten Anstieg nicht änderte.
local function observePace(key, points)
  local scores = BattlegroundStatus.TeamScores()
  if not scores then return end
  local now = GetTime()
  local heldAll = heldBases(points)
  for faction in pairs(BASE_HELD_ICONS) do
    local state = paceState[faction] or {}
    paceState[faction] = state
    local held = heldAll[faction]
    if state.held ~= held then state.held, state.heldAt = held, now end
    local score = scores[faction]
    if state.score and score > state.score then
      if state.tickAt and state.heldAt <= state.tickAt and held > 0 then
        ns.BattlegroundLearned.RecordRate(key, held, (score - state.score) / math.max(0.2, now - state.tickAt))
      end
      state.tickAt = now
    end
    state.score = score
  end
end

ns.Every(POLL_SECONDS, function()
  if not BattlegroundStatus.IsInBattleground() then return end
  local points = BattlegroundStatus.Points()
  local key = battlegroundKey()
  if BASE_POINT_KEYS[key] then observePace(key, points) end
end, BattlegroundStatus.PointsWanted)

-- Türme und Friedhöfe (Alteractal) nach Besitzer, textureIndex wie im Debug-Log und im Addon Capping: ein umkämpfter
-- Punkt gehört bis zur Eroberung noch dem Verteidiger (Symbol 9/4 = Allianz greift an, 12/14 = Horde greift an).
-- Zerstörte Türme (55) und Minen zählen nicht.
local TOWER_ICONS = { Horde = { [10] = true, [9] = true }, Alliance = { [11] = true, [12] = true } }
local GRAVEYARD_ICONS = { Horde = { [13] = true, [4] = true }, Alliance = { [15] = true, [14] = true } }
local AV_INSTANCE_ID = 30
local TOWER_TOTAL = { [AV_INSTANCE_ID] = 4 }  -- je Fraktion, nach Instanz-ID

-- { towers = { Horde = { standing, total }, Alliance = ... }, graveyards = { Horde = n, Alliance = n } }; nil, wo die
-- Karte keine Türme hat (nur Alteractal)
function BattlegroundStatus.Standing()
  local instanceID = GetInstanceInfo and select(8, GetInstanceInfo())
  if previewKey then instanceID = previewKey == "av" and AV_INSTANCE_ID or nil end
  local total = not ns.IsSecret(instanceID) and TOWER_TOTAL[instanceID]
  if not total then return nil end
  local result = { towers = {}, graveyards = {} }
  for faction in pairs(TOWER_ICONS) do
    result.towers[faction] = { standing = 0, total = total }
    result.graveyards[faction] = 0
  end
  local any = false
  for _, point in ipairs(BattlegroundStatus.Points()) do
    for faction in pairs(TOWER_ICONS) do
      if TOWER_ICONS[faction][point.textureIndex] then
        result.towers[faction].standing, any = result.towers[faction].standing + 1, true
      elseif GRAVEYARD_ICONS[faction][point.textureIndex] then
        result.graveyards[faction] = result.graveyards[faction] + 1
      end
    end
  end
  return any and result or nil
end

-- Fraktion ("Alliance"/"Horde"), die den Punkt hält; nil bei neutralen, zerstörten und umkämpften Basen. Umkämpfte Türme
-- und Friedhöfe (Alteractal) gehören bis zur Eroberung noch dem Verteidiger (Symbole wie bei Standing).
function BattlegroundStatus.Holder(point)
  for faction in pairs(TOWER_ICONS) do
    local index = point.textureIndex
    if HELD_ICONS[faction][index] or TOWER_ICONS[faction][index] or GRAVEYARD_ICONS[faction][index] then return faction end
  end
  return nil
end

-- Ziele mit Zeit auf der Karte des Spielers: { { name, seconds } }, kürzeste Restzeit zuerst
function BattlegroundStatus.Objectives()
  local list = {}
  for _, point in ipairs(BattlegroundStatus.Points()) do
    if point.seconds then table.insert(list, point) end
  end
  table.sort(list, function(a, b) return a.seconds < b.seconds end)
  return list
end

local events = ns.NewEventGroup()
events.Add("START_TIMER", nil, function(timerType, timeRemaining)
  if ns.IsSecret(timerType) or timerType ~= BEGIN_TIMER then return end
  timeRemaining = number(timeRemaining)
  startEndsAt = timeRemaining and GetTime() + timeRemaining or nil
end)
events.Add("PLAYER_ENTERING_WORLD", nil, function() startEndsAt = nil end)
-- Vorschau endet mit dem Zonenwechsel (auch ohne eingeschaltete Anzeige)
ns.RegisterEvent("PLAYER_ENTERING_WORLD", function()
  if previewKey then BattlegroundStatus.SetPreview(nil) end
end)

-- Zonenabhängige Ereignisgruppen und ns.Every-Prädikate (Generäle, Flaggen, Karte) hängen am Schlachtfeld; ein
-- Zonenwechsel löst kein ApplySettings aus, deshalb beim Betreten und Verlassen ausdrücklich neu anwenden
local appliedZone  -- nil = außerhalb (Login wendet ohnehin an), sonst Schlüssel ("other" = unbekanntes Schlachtfeld)
local function applyOnZoneChange()
  if not ns.db then return end
  local zone = BattlegroundStatus.IsInBattleground() and (BattlegroundStatus.SettingsKey() or "other") or nil
  if zone == appliedZone then return end
  appliedZone = zone
  ns.Debug("bg", "zone changed to %s, applying settings", tostring(zone))
  ns.ApplySettings()
end
ns.RegisterEvent("PLAYER_ENTERING_WORLD", applyOnZoneChange)
ns.RegisterEvent("ZONE_CHANGED_NEW_AREA", applyOnZoneChange)

-- auch für die Übersicht (Start-Countdown)
ns.RegisterApply(function() events.SetActive(BattlegroundStatus.IsEnabled() or ns.db.bgOverview == true) end)
