-- Nachgebaute WoW-API für die Addon-Tests (ausgeführt von tools/addontest).
-- Lädt das Addon in .toc-Reihenfolge. Jede *_test.lua läuft danach in einem frischen Lua-Zustand.
-- Die WoW-Globals stehen nach API-Bereichen in tests/stub/*.lua (Oberfläche, Chat, Einheiten, Addons, Spieler,
-- Komfort, Geld/Händler/Quests, Sozial/NPCs); neue API-Funktionen in den passenden Bereich.
--
-- Für Tests verfügbar:
--   addon                  Namespace des Addons (ns)
--   wow.state              Spielzustand, den die API-Funktionen zurückgeben
--   wow.login(options)     Login simulieren (options überschreiben wow.state, playedSeconds = /played-Antwort)
--   wow.logout()           Logout oder /reload simulieren (PLAYER_LOGOUT)
--   wow.levelUp(level, xpMax, gains)  Level-Up wie im Client; gains = { health, power, talents, strength, agility, stamina, intellect }
--   wow.fire(event, ...)   Event an alle registrierten Frames senden
--   wow.advance(seconds)   Spielzeit (GetTime) und Uhrzeit (time) vorstellen
--   wow.runTimers()        geplante C_Timer.After-Callbacks ausführen
--   wow.printed            alle Chat-Ausgaben (print)
--   expect, expectNear, expectTrue   Prüfungen; Fehlschläge landen in TEST_FAILURES

local ADDON_DIR = ADDON_DIR  -- von tools/addontest gesetzt
local UNKNOWN_EVENT = "EVENT_NOT_IN_THIS_CLIENT"

wow = {
  state = {
    name = "Testchar",
    realm = "Testrealm",
    class = "WARRIOR",
    race = { "Orc", "Orc", 2 },  -- UnitRace: Name, Kürzel, Rassen-ID
    level = 10,
    xp = 0,
    xpMax = 1000,
    maxLevel = 60,
    rested = 0,
    money = 0,
    now = 1000,             -- GetTime()
    clock = 1700000000,     -- time()
    dead = false,
    honorableKills = 0,
    shiftDown = false,
    cursorX = 0,
    cursorY = 0,
    guid = "Player-1-0001",
    zone = "Wald von Elwynn",
    combatLog = {},          -- Rückgabewerte von C_CombatLog.GetCurrentEventInfo
    questTitle = nil,        -- Titel im offenen Quest-Abgabe-Dialog (GetTitleText)
    questTitles = {},        -- C_QuestLog.GetTitleForQuestID je Quest-ID
    instance = nil,          -- { name, type } wenn in einer Instanz (IsInInstance)
    faction = "Alliance",    -- UnitFactionGroup("player")
    battlefieldWinner = nil, -- GetBattlefieldWinner: nil = läuft noch, 0 Horde, 1 Allianz, 255 Unentschieden
    uiWidgets = nil,         -- C_UIWidgetManager: Punktestand-Widgets (tests/stub/economy.lua)
    units = {},              -- weitere Einheiten: units.target = { name, classification, isPlayer }
    inGuild = false,
    inGroup = false,         -- Gruppe (IsInGroup)
    chatLockdown = false,    -- C_ChatInfo.InChatMessagingLockdown
    inCombat = false,
    onTaxi = false,          -- UnitOnTaxi
    afk = false,             -- UnitIsAFK
    resting = false,
    buffs = {},              -- aktive Buffs: Name oder { name, spellId } (C_UnitAuras.GetAuraDataByIndex)
    spellNames = { [433] = "Essen", [19705] = "Satt", [1229741] = "Lagervorteile" },  -- C_Spell.GetSpellName
    spellSubtexts = {},      -- C_Spell.GetSpellSubtext je Spell-ID (z.B. "Rang 2")
    -- Interface-Version (GetBuildInfo): Szenarien forever_* laden als WoW Forever (16001), era_* als Classic Era
    -- (11509), alle anderen als Retail
    interface = (SCENARIO or ""):match("^forever_") and 16001 or (SCENARIO or ""):match("^era_") and 11509 or 120105,
    health = 1000,
    healthMax = 1000,
    powerMax = 0,
    trainer = { services = {} },  -- Klassenlehrer (GetTrainerServiceInfo)
    statBuffs = {},          -- UnitStat: Buff (+) oder Debuff (-) je Wert
    stats = {},              -- UnitStat: Gesamtwerte 1 = Stärke, 2 = Beweglichkeit, 3 = Ausdauer, 4 = Intelligenz
    -- Händler: Reparatur (CanMerchantRepair, GetRepairAllCost) und Gildenbank
    merchant = { canRepair = false, repairCost = 0, guildRepair = false, guildFunds = 0 },
    -- Taschen: bags[bag][slot] = { itemID, quality, stackCount, hasNoValue, isLocked } (C_Container)
    bags = { [0] = {} },
    bagSlots = 16,
    freeSlots = { [0] = { 16, 0 } },  -- je Tasche { frei, bagFamily } (GetContainerNumFreeSlots)
    durability = {},         -- je Ausrüstungsplatz { aktuell, max } (GetInventoryItemDurability)
    inventoryCounts = {},    -- Anzahl je Ausrüstungsplatz (GetInventoryItemCount), 0 = Munition
    sellPrices = {},         -- Verkaufspreis je itemID (C_Item.GetItemInfo)
    itemIcons = {},          -- Symbol (Datei-ID) je itemID (C_Item.GetItemInfoInstant); fehlt = unbekanntes Item
    -- Quest-NPC: Listen im Gespräch (GossipQuestUIInfo) und in der alten Quest-Liste (QUEST_GREETING)
    gossip = { available = {}, active = {}, options = {} },
    greeting = { available = {}, active = {} },  -- { title, isTrivial } bzw. { title, isComplete }
    questPvp = false,        -- QuestFlagsPVP
    questID = nil,           -- GetQuestID im offenen Quest-Text
    trivialQuests = {},      -- C_QuestLog.IsQuestTrivial je Quest-ID
    questAutoAccept = false, -- QuestGetAutoAccept
    questCompletable = true, -- IsQuestCompletable
    questMoney = 0,          -- GetQuestMoneyToGet
    questChoices = {},       -- Belohnungen zur Auswahl: Item-Links (GetQuestItemLink("choice", i))
    -- Sozial: Charakter-Freunde (Name oder GUID), Battle.net-Freunde (GUID), Gildenmitglieder (Name),
    -- offene Battle.net-Freundschaftsanfragen { inviteID, accountName }, Battle.net-Konten je ID (accountInfo)
    friends = {}, bnetFriends = {}, guildMembers = {}, friendInvites = {}, bnetAccounts = {},
    clubs = {},              -- Communities { clubId, clubType, members = { { name, guid, isSelf } } }
    groupLeader = false,     -- UnitIsGroupLeader("player")
  },
  printed = {},
  UNKNOWN_EVENT = UNKNOWN_EVENT,
  ADDON_DIR = ADDON_DIR,
}

---------------------------------------------------------------------------
-- Prüfungen
---------------------------------------------------------------------------
TEST_FAILURES = {}

local function fail(message)
  table.insert(TEST_FAILURES, message)
end

function expect(description, actual, expected)
  if actual ~= expected then
    fail(string.format("%s: erwartet %s, bekommen %s", description, tostring(expected), tostring(actual)))
  end
end

function expectNear(description, actual, expected, tolerance)
  if type(actual) ~= "number" or math.abs(actual - expected) > (tolerance or 0.01) then
    fail(string.format("%s: erwartet ~%s, bekommen %s", description, tostring(expected), tostring(actual)))
  end
end

function expectTrue(description, value)
  if not value then
    fail(description .. ": Bedingung nicht erfüllt")
  end
end

---------------------------------------------------------------------------
-- Frames: unbekannte Methoden sind No-Ops, damit nur das Nötige nachgebaut werden muss
---------------------------------------------------------------------------
local frames = {}

local frameMethods = {
  GetFont = function() return "Fonts\\FRIZQT__.TTF", 12, "" end,
  GetStringWidth = function(self) return #self._text * 6 end,
  GetStringHeight = function() return 12 end,
  -- Umbruch nur, wenn der Test _wrapWidth setzt (6 px je Zeichen)
  GetNumLines = function(self) return math.max(1, math.ceil(#self._text * 6 / (rawget(self, "_wrapWidth") or 1e9))) end,
  GetTextWidth = function(self) return #self._text * 6 end,
  GetWidth = function(self) return self._width end,
  SetWidth = function(self, width) self._width = width end,
  SetSize = function(self, width, height) self._width, self._height = width, height or self._height end,
  GetHeight = function(self) return self._height end,
  SetHeight = function(self, height) self._height = height end,
  GetFrameLevel = function(self) return rawget(self, "_level") or 1 end,
  -- Feste Ebene (LibDBIcon SetFixedFrameLevel(true)): SetFrameLevel wirkt nicht (Blizzard löst sie dafür kurz)
  SetFrameLevel = function(self, level)
    if rawget(self, "_fixedLevel") then return end
    self._level = level
  end,
  SetFixedFrameLevel = function(self, fixed) self._fixedLevel = fixed and true or false end,
  HasFixedFrameLevel = function(self) return rawget(self, "_fixedLevel") == true end,
  -- Scrollbereiche: Position wird gemerkt; Bereich = frame._scrollRange (Standard groß genug für jede Seite)
  SetVerticalScroll = function(self, offset) self._verticalScroll = offset end,
  GetVerticalScroll = function(self) return rawget(self, "_verticalScroll") or 0 end,
  GetVerticalScrollRange = function(self) return rawget(self, "_scrollRange") or 10000 end,
  GetAlpha = function(self) return rawget(self, "_alpha") or 1 end,
  SetAlpha = function(self, alpha) self._alpha = alpha end,
  GetScale = function(self) return self._scale end,
  SetScale = function(self, scale) self._scale = scale end,
  GetLeft = function() return 100 end,
  GetTop = function() return 500 end,
  SetNormalTexture = function(self, texture) self._normalTexture = texture end,
  -- Mit Nummer: gemerkter Anker (SetPoint), ohne wie bisher ein fester Mittelpunkt
  GetPoint = function(self, index)
    if index then return unpack(self._points[index] or {}) end
    return "CENTER", nil, "CENTER", 0, 0
  end,
  GetNumPoints = function(self) return #self._points end,
  SetParent = function(self, parent) self._parent = parent end,
  GetName = function(self) return rawget(self, "_name") end,
  GetObjectType = function(self) return rawget(self, "_type") or "Frame" end,
  IsObjectType = function(self, kind) return (rawget(self, "_type") or "Frame"):lower() == tostring(kind):lower() end,
  GetChildren = function(self)
    local children = {}
    for _, f in ipairs(frames) do
      if rawget(f, "_parent") == self then
        table.insert(children, f)
      end
    end
    return unpack(children)
  end,
  EnableMouse = function(self, enabled) self._mouse = enabled and true or false end,
  IsMouseEnabled = function(self) return rawget(self, "_mouse") == true end,
  EnableMouseWheel = function(self, enabled) self._mouseWheel = enabled and true or false end,
  IsMouseWheelEnabled = function(self) return rawget(self, "_mouseWheel") == true end,
  -- Chatfenster und Eingabezeilen: Standard wie im Client an (Verblassen, Alt für Pfeiltasten)
  GetFading = function(self) return rawget(self, "_fading") ~= false end,
  SetFading = function(self, fading) self._fading = fading and true or false end,
  GetAltArrowKeyMode = function(self) return rawget(self, "_altArrows") ~= false end,
  SetAltArrowKeyMode = function(self, mode) self._altArrows = mode and true or false end,
  -- Texturfarbe (z.B. Symbole der Aktionsknöpfe); Standard weiß
  SetVertexColor = function(self, r, g, b, a) self._vertexColor = { r, g, b, a or 1 } end,
  GetVertexColor = function(self) return unpack(rawget(self, "_vertexColor") or { 1, 1, 1, 1 }) end,
  SetStatusBarColor = function(self, r, g, b, a) self._statusBarColor = { r, g, b, a or 1 } end,
  GetStatusBarColor = function(self) return unpack(rawget(self, "_statusBarColor") or { 1, 1, 1, 1 }) end,
  SetBackdropColor = function(self, r, g, b, a) self._backdropColor = { r, g, b, a } end,
  SetBackdropBorderColor = function(self, r, g, b, a) self._borderColor = { r, g, b, a } end,
  SetColorTexture = function(self, r, g, b, a) self._colorTexture = { r, g, b, a or 1 } end,
  -- Wie im Client: drei Zahlen (oder ein Farbobjekt), sonst Fehler (z.B. "x and RGB() or RGB()" liefert nur eine Zahl)
  SetTextColor = function(self, r, g, b, a)
    if type(r) ~= "table" and not (type(r) == "number" and type(g) == "number" and type(b) == "number") then
      error("bad argument #1 to 'SetTextColor' (Usage: self:SetTextColor(color [, a]))", 2)
    end
    self._textColor = { r, g, b, a or 1 }
  end,
  -- Anker werden nur gemerkt (frame._points), nicht ausgewertet
  SetPoint = function(self, ...) table.insert(self._points, { ... }) end,
  ClearAllPoints = function(self) self._points = {} end,
  GetCenter = function() return 0, 0 end,
  -- eigene Skalierung mal die der Eltern (Kartenaddons skalieren Leinwand oder Kartenfenster)
  GetEffectiveScale = function(self)
    local parent = rawget(self, "_parent")
    local own = rawget(self, "_scale") or 1
    return own * (parent and parent.GetEffectiveScale and parent:GetEffectiveScale() or 1)
  end,
  IsShown = function(self) return self._shown end,
  -- Sichtbar = gezeigt samt aller Eltern (UIParent gilt als sichtbar)
  IsVisible = function(self)
    local parent = rawget(self, "_parent")
    return self._shown and (parent == nil or parent == UIParent or parent:IsVisible()) or false
  end,
  GetParent = function(self) return rawget(self, "_parent") end,
  -- Wie im Client: OnShow beim Wechsel von versteckt zu gezeigt
  Show = function(self)
    local wasShown = self._shown
    self._shown = true
    local onShow = self._scripts and self._scripts.OnShow
    if not wasShown and onShow then onShow(self) end
  end,
  Hide = function(self)
    local wasShown = self._shown
    self._shown = false
    local onHide = self._scripts and self._scripts.OnHide
    if wasShown and onHide then onHide(self) end
  end,
  SetShown = function(self, shown) self._shown = shown and true or false end,
  -- geheimer Text bleibt geheim (wie im Client); Breite und Lesen davon wirft im Stub
  SetText = function(self, text) self._text = text == wow.SECRET and text or tostring(text) end,
  SetFontObject = function(self, font) self._fontObject = font end,
  GetText = function(self) return self._text end,
  SetID = function(self, id) self._id = id end,
  GetID = function(self) return rawget(self, "_id") or 0 end,
  -- EditBox:Insert fügt an der Schreibmarke ein; der Stub hängt hinten an
  Insert = function(self, text) self._text = (rawget(self, "_text") or "") .. tostring(text) end,
  SetFocus = function(self) wow.focus = self end,
  ClearFocus = function(self) if wow.focus == self then wow.focus = nil end end,
  HasFocus = function(self) return wow.focus == self end,
  -- Bedienbar (Button:SetEnabled/Enable/Disable); Standard an
  SetEnabled = function(self, enabled) self._disabled = not enabled end,
  Enable = function(self) self._disabled = false end,
  Disable = function(self) self._disabled = true end,
  IsEnabled = function(self) return rawget(self, "_disabled") ~= true end,
  GetChecked = function(self) return self._checked end,
  SetChecked = function(self, checked) self._checked = checked end,
  SetScript = function(self, name, handler) self._scripts[name] = handler end,
  GetScript = function(self, name) return self._scripts[name] end,
  -- Attribute sicherer Knöpfe; im Kampf wie im Client verboten (Fehler), Tests prüfen so die Kampfsperre
  SetAttribute = function(self, name, value)
    if wow.state.combatLockdown then error("ADDON_ACTION_BLOCKED: SetAttribute in combat") end
    self._attributes = rawget(self, "_attributes") or {}
    self._attributes[name] = value
  end,
  GetAttribute = function(self, name) return (rawget(self, "_attributes") or {})[name] end,
  -- Wie im Client: vorhandenen Handler behalten und den neuen danach aufrufen
  HookScript = function(self, name, handler)
    local previous = self._scripts[name]
    self._scripts[name] = previous and function(...) previous(...); handler(...) end or handler
  end,
  AddLine = function(self, text) self._lines = rawget(self, "_lines") or {}; table.insert(self._lines, text) end,
  AddDoubleLine = function(self, left, right) self:AddLine(left .. " = " .. right) end,
  ClearLines = function(self) self._lines = {} end,
  SetOwner = function(self, owner) self._lines = {}; self._owner = owner end,
  IsOwned = function(self, frame) return rawget(self, "_owner") == frame end,
  GetOwner = function(self) return rawget(self, "_owner") end,
  SetHyperlink = function(self, link) self._hyperlink = link end,
  RegisterEvent = function(self, event)
    if event == UNKNOWN_EVENT then error("Attempt to register unknown event") end
    self._events[event] = true
  end,
  -- Wie im Client: das Event kommt nur noch für diese Einheiten (wow.fire prüft das erste Argument)
  RegisterUnitEvent = function(self, event, ...)
    if event == UNKNOWN_EVENT then error("Attempt to register unknown event") end
    self._events[event] = true
    self._unitEvents = rawget(self, "_unitEvents") or {}
    self._unitEvents[event] = { ... }
    wow.unitEventRegistrations = (wow.unitEventRegistrations or 0) + 1
    return true
  end,
  UnregisterEvent = function(self, event)
    self._events[event] = nil
    if rawget(self, "_unitEvents") then self._unitEvents[event] = nil end
  end,
  IsEventRegistered = function(self, event) return self._events[event] == true end,
}

local function noop() end

-- Texturen merken Datei oder Atlas (SetUnitCursorTexture im Test schreibt so das Zeiger-Symbol)
frameMethods.SetTexture = function(self, texture) self._texture = texture end
frameMethods.GetTexture = function(self) return rawget(self, "_texture") end
frameMethods.GetAtlas = function(self) return rawget(self, "_atlas") end
-- Modellrahmen (PlayerModel) merken die Kreatur
frameMethods.SetCreature = function(self, creatureID) self._creature = creatureID end
frameMethods.SetBlendMode = function(self, mode) self._blendMode = mode end
frameMethods.GetBlendMode = function(self) return rawget(self, "_blendMode") or "BLEND" end
frameMethods.AddMaskTexture = function(self, mask)
  self._masks = rawget(self, "_masks") or {}
  table.insert(self._masks, mask)
end
frameMethods.RemoveMaskTexture = function(self, mask)
  local masks = rawget(self, "_masks")
  if not masks then return end
  for i, m in ipairs(masks) do
    if m == mask then
      table.remove(masks, i)
      break
    end
  end
end
frameMethods.GetMaskTexture = function(self, index)
  local masks = rawget(self, "_masks")
  return masks and masks[index or 1]
end

-- Animationen: nur Abspielzustand (group:IsPlaying) und Skripte (OnLoop, OnFinished); Werte werden nicht ausgewertet.
-- frame._animationGroups listet die Gruppen eines Frames bzw. einer Textur für Prüfungen.
local function newAnimationGroup()
  local group = { _playing = false, _scripts = {}, _animations = {} }
  group.Play = function(self) self._playing = true end
  group.Stop = function(self) self._playing = false end
  group.IsPlaying = function(self) return self._playing end
  group.SetScript = function(self, name, handler) self._scripts[name] = handler end
  group.GetScript = function(self, name) return self._scripts[name] end
  group.CreateAnimation = function(self, kind)
    local animation = setmetatable({ _kind = kind }, { __index = function() return noop end })
    table.insert(self._animations, animation)
    return animation
  end
  return setmetatable(group, { __index = function() return noop end })
end

frameMethods.CreateAnimationGroup = function(self)
  local group = newAnimationGroup()
  self._animationGroups = rawget(self, "_animationGroups") or {}
  table.insert(self._animationGroups, group)
  return group
end

local function newFrame()
  local frame = {
    _shown = true, _scripts = {}, _events = {}, _text = "",
    _width = 200, _height = 100, _scale = 1, _checked = false, _normalTexture = "", _points = {},
  }
  -- Font-Objekt (Name) gemerkt: frame._fontObject, auch nach SetFontObject
  frame.CreateFontString = function(_, _, _, font)
    local fontString = newFrame()
    fontString._fontObject = font
    fontString._parent = frame  -- GetParent wie im Client (Tests prüfen, an welchem Rahmen eine Beschriftung hängt)
    return fontString
  end
  frame.CreateTexture = function() return newFrame() end
  frame.CreateMaskTexture = function()
    local mask = newFrame()
    frame._maskTextures = rawget(frame, "_maskTextures") or {}
    table.insert(frame._maskTextures, mask)
    return mask
  end
  frame.CreateLine = function() return newFrame() end
  table.insert(frames, frame)
  return setmetatable(frame, {
    -- false in frameMethods = Methode fehlt in diesem Client (nil statt No-Op)
    __index = function(_, key)
      local method = frameMethods[key]
      if method == false then return nil end
      return method or noop
    end,
  })
end

-- Szenarien no_unit_events*: Client ohne Frame:RegisterUnitEvent (Rückfall: selbst nach Einheit filtern)
if (SCENARIO or ""):match("^no_unit_events") then frameMethods.RegisterUnitEvent = false end

-- Unit-Event für eine andere Einheit als angemeldet?
local function filteredUnitEvent(frame, event, unit)
  local unitEvents = rawget(frame, "_unitEvents")
  local units = unitEvents and unitEvents[event]
  if not units then return false end
  for _, wanted in ipairs(units) do
    if wanted == unit then return false end
  end
  return true
end

function wow.fire(event, ...)
  for _, frame in ipairs(frames) do
    if frame._events[event] and frame._scripts.OnEvent and not filteredUnitEvent(frame, event, ...) then
      frame._scripts.OnEvent(frame, event, ...)
    end
  end
end

function wow.advance(seconds)
  wow.state.now = wow.state.now + seconds
  wow.state.clock = wow.state.clock + seconds
end

function wow.login(options)
  -- Wie im Client hat jeder Charakter seine eigene GUID: ein anderer Name ohne eigene guid bekommt eine abgeleitete
  -- (dieselbe GUID unter neuem Namen = umbenannter Charakter, nur mit ausdrücklicher guid)
  if options and options.name and options.name ~= wow.state.name and options.guid == nil then
    wow.state.guid = "Player-1-" .. options.name
  end
  for key, value in pairs(options or {}) do
    wow.state[key] = value
  end
  wow.fire("PLAYER_LOGIN")
  if wow.state.playedSeconds then
    wow.fire("TIME_PLAYED_MSG", wow.state.playedSeconds + 100000, wow.state.playedSeconds)
  end
end

-- Klickt den Button/Reiter mit dieser Beschriftung (Text-Buttons aus Widgets.CreateTab/CreateButton);
-- gleiche Beschriftungen auf mehreren Seiten: der erste Treffer, mit last = true der letzte
function wow.click(text, last)
  for i = 1, #frames do
    local frame = frames[last and #frames - i + 1 or i]
    local label = rawget(frame, "label")
    local caption = label and label._text or frame._text
    if caption == text and frame._scripts.OnClick then
      frame._scripts.OnClick(frame, "LeftButton")
      return true
    end
  end
  return false
end

-- Auswahlknopf mit Liste (ns.Dropdown) bedienen: Knopf klicken, dann den Eintrag mit dem Text text wählen; ohne text den
-- Eintrag nach der aktuellen Wahl (am Ende der erste). Rückgabe: true, wenn ein Eintrag gewählt wurde
function wow.dropdownPick(button, text, mouseButton)
  button._scripts.OnClick(button, mouseButton or "LeftButton")
  local rows = addon.Dropdown.State().rows
  if not text then
    for index, row in ipairs(rows) do
      if row.selected then
        local following = rows[index + 1] or rows[1]
        text = following.text
      end
    end
  end
  local row = wow.findFrame(function(frame)
    local label = rawget(frame, "label")
    return rawget(frame, "index") ~= nil and label ~= nil and label._text == text and frame:IsShown()
  end)
  if not row then return false end
  row._scripts.OnClick(row, "LeftButton")
  return true
end

-- Steuerelement der Einstellungen zu einem Locale-Key klicken, eindeutig über den Suchindex (Tooltip <KEY>_TIP),
-- auch wenn mehrere Buttons denselben Text haben (z.B. "Vorschau")
function wow.clickOption(labelKey)
  for _, entry in ipairs(addon.OptionsWindow.Search(addon.L[labelKey])) do
    local onClick = entry.tipKey == labelKey .. "_TIP" and entry.left._scripts.OnClick
    if onClick then
      onClick(entry.left, "LeftButton")
      return true
    end
  end
  return false
end

-- Erster Frame, für den predicate(frame) true liefert (z.B. ein Ziehgriff ohne Namen)
function wow.findFrame(predicate)
  for _, frame in ipairs(frames) do
    if predicate(frame) then return frame end
  end
end

-- Kampflog-Event in der Feldreihenfolge von C_CombatLog.GetCurrentEventInfo senden
-- (Zeit, Event, hideCaster, Quelle GUID/Name/Flags/RaidFlags, Ziel GUID/Name/Flags/RaidFlags, Zusatzfelder)
function wow.combatLog(subevent, sourceName, destGUID, ...)
  wow.state.combatLog = { wow.state.now, subevent, false, "Creature-1", sourceName, 0, 0, destGUID, "Ziel", 0, 0, ... }
  wow.fire("COMBAT_LOG_EVENT_UNFILTERED")
end

-- Die gerade sichtbare Tabellen-Ansicht der Historie (TableView.lua)
function wow.shownTable()
  return wow.findFrame(function(frame)
    return rawget(frame, "GetVisibleRecords") ~= nil and frame:IsShown()
  end)
end

-- Alle bisher mit C_Timer.After geplanten Callbacks ausführen (Verzögerung egal)
function wow.runTimers()
  local due = wow.timers
  wow.timers = {}
  for _, callback in ipairs(due) do callback() end
end

-- Ein Bild weiter: OnUpdate aller sichtbaren Frames mit elapsed Sekunden (ns.Every, Fenster, ...)
function wow.update(elapsed)
  for _, frame in ipairs(frames) do
    if frame._scripts.OnUpdate and frame._shown then frame._scripts.OnUpdate(frame, elapsed) end
  end
end

function wow.logout()
  wow.fire("PLAYER_LOGOUT")
end

-- Level-Up wie im Client: Event mit neuem Level, danach neue XP-Werte
function wow.levelUp(newLevel, newXpMax, gains)
  gains = gains or {}
  wow.fire("PLAYER_LEVEL_UP", newLevel, gains.health, gains.power, gains.talents, gains.pvpSlots,
    gains.strength, gains.agility, gains.stamina, gains.intellect)
  wow.state.level = newLevel
  wow.state.xp = 0
  wow.state.xpMax = newXpMax or wow.state.xpMax
end

-- Item-Links in den echten Formaten: Forever |cnIQ<q>:...|r, älter |cffRRGGBB...|r (Stufe fest 70)
local QUALITY_HEX = { [0] = "9d9d9d", "ffffff", "1eff00", "0070dd", "a335ee", "ff8000", "e6cc80", "00ccff" }
function wow.itemLink(itemId, name, quality)
  return string.format("|cnIQ%d:|Hitem:%d::::::::70:::::|h[%s]|h|r", quality or 2, itemId, name)
end
function wow.hexItemLink(itemId, name, quality)
  return string.format("|cff%s|Hitem:%d::::::::70:::::|h[%s]|h|r", QUALITY_HEX[quality or 2], itemId, name)
end

-- Bosskampf wie im Client: Chat-Sperre während des Kampfs (ENCOUNTER_START/END: id, name, difficultyID, groupSize[, success])
function wow.startEncounter(id, name)
  wow.state.chatLockdown = true
  wow.fire("ENCOUNTER_START", id, name, 1, 5)
end
function wow.endEncounter(id, name, success)
  wow.state.chatLockdown = false
  wow.fire("ENCOUNTER_END", id, name, 1, 5, success == false and 0 or 1)
end

---------------------------------------------------------------------------
-- WoW-Globals
---------------------------------------------------------------------------
local state = wow.state

-- Nachgebaute API nach Bereichen (tests/stub/*.lua), in dieser Reihenfolge wie zuvor in einer Datei
local stub = { state = state, newFrame = newFrame, ADDON_DIR = ADDON_DIR }
for _, part in ipairs({ "ui", "chat", "units", "addons", "player", "comfort", "economy", "social", "damagemeter", "cooldowns" }) do
  local chunk, err = loadfile(ADDON_DIR .. "/tests/stub/" .. part .. ".lua")
  if not chunk then error(err, 0) end
  chunk(stub)
end

---------------------------------------------------------------------------
-- Addon laden
---------------------------------------------------------------------------
addon = {}
-- Basis-Addon zuerst: nur Define, gebaut wird es von Core/Bootstrap.lua (Embed)
for line in io.lines(ADDON_DIR .. "/LevelTimer_Core/LevelTimer_Core.toc") do
  line = line:gsub("\r", ""):gsub("\\", "/")
  if line ~= "" and not line:match("^#") then
    local chunk, err = loadfile(ADDON_DIR .. "/LevelTimer_Core/" .. line)
    if not chunk then error(err, 0) end
    chunk("LevelTimer_Core", {})
  end
end
-- Szenarien "*outdated_core*": installierte Basis ist um einen Schnittstellenstand älter als die Addons. Genau einen,
-- damit ein Addon auffällt, dessen Bootstrap nach einer Erweiterung der Basis noch die alte Nummer verlangt
if (SCENARIO or ""):find("outdated_core", 1, true) then LevelTimerCore.API = LevelTimerCore.API - 1 end
-- Szenarien mit "battletime_only" im Namen: Battle Time allein (ohne Level Time); "without_battletime": Level Time allein
local battleTimeOnly = (SCENARIO or ""):find("battletime_only", 1, true) ~= nil
local withoutBattleTime = (SCENARIO or ""):find("without_battletime", 1, true) ~= nil
-- Szenarien mit "cooldowntime" im Namen laden Cooldown Time (global `cooldownTime`); mit "cooldowntime_only" allein:
-- weder Level Time noch Battle Time
local cooldownTimeLoaded = (SCENARIO or ""):find("cooldowntime", 1, true) ~= nil
-- Szenarien mit "shamantimeforever" laden Shaman Time Forever (global `shamanTime`) samt Engine; "shamantimeforever_claim" und
-- "shamantimeforever_hosted" laden zusätzlich Cooldown Time; "shamantimeforever_hosted" zeigt beide Reiter in Level Time
local shamanScenario = SCENARIO or ""
local shamanTimeLoaded = shamanScenario:find("shamantimeforever", 1, true) ~= nil
local shamanTimeHosted = shamanScenario:find("shamantimeforever_hosted", 1, true) ~= nil
if shamanTimeLoaded and (shamanTimeHosted or shamanScenario:find("shamantimeforever_claim", 1, true)) then cooldownTimeLoaded = true end
-- "paladintimeforever" lädt Paladin Time Forever (global `paladinTime`), "_claim"/"_hosted" wie beim Schamanen
local paladinTimeLoaded = shamanScenario:find("paladintimeforever", 1, true) ~= nil
local paladinTimeHosted = shamanScenario:find("paladintimeforever_hosted", 1, true) ~= nil
if paladinTimeLoaded and (paladinTimeHosted or shamanScenario:find("paladintimeforever_claim", 1, true)) then cooldownTimeLoaded = true end
local cooldownTimeOnly = (SCENARIO or ""):find("cooldowntime_only", 1, true) ~= nil
if withoutBattleTime then state.addOnsUnavailable = { BattleTime = true } end
local cooldownTimeHosted = (SCENARIO or ""):find("cooldowntime_hosted", 1, true) ~= nil or shamanTimeHosted or paladinTimeHosted
if cooldownTimeLoaded and not cooldownTimeHosted then
  state.addOnsUnavailable = state.addOnsUnavailable or {}
  state.addOnsUnavailable.CooldownTime = true
end
-- Schwester-Addon Cooldown Time (Szenarien *cooldowntime*): eigener Namespace, global `cooldownTime` (CooldownTimeAPI);
-- lädt im Client vor Level Time (dessen OptionalDeps), dessen Reiter baut daher mit. Nur Szenarien mit "cooldowntime_hosted"
-- zeigen den Reiter; in den übrigen ist Cooldown Time für Level Time nicht ladbar und läuft mit eigenem Fenster
if shamanTimeLoaded and not shamanTimeHosted then
  state.addOnsUnavailable = state.addOnsUnavailable or {}
  state.addOnsUnavailable.ShamanTimeForever = true
end
if paladinTimeLoaded and not paladinTimeHosted then
  state.addOnsUnavailable = state.addOnsUnavailable or {}
  state.addOnsUnavailable.PaladinTimeForever = true
end
if cooldownTimeLoaded or shamanTimeLoaded or paladinTimeLoaded then
  -- Engine zuerst (nur Define; gebaut von CooldownTime/Core/Bootstrap.lua)
  for line in io.lines(ADDON_DIR .. "/CooldownTime_Core/CooldownTime_Core.toc") do
    line = line:gsub("\r", ""):gsub("\\", "/")
    if line ~= "" and not line:match("^#") then
      local chunk, err = loadfile(ADDON_DIR .. "/CooldownTime_Core/" .. line)
      if not chunk then error(err, 0) end
      chunk("CooldownTime_Core", {})
    end
  end
  -- Szenarien "*outdated_engine*": wie "*outdated_core*", aber die Engine ist die ältere
  if (SCENARIO or ""):find("outdated_engine", 1, true) then CooldownTimeCore.API = CooldownTimeCore.API - 1 end
  -- Shaman Time Forever lädt vor Cooldown Time (dessen OptionalDeps): die Klassenanmeldung gilt dann schon
  local function loadAddon(folder, target)
    for line in io.lines(ADDON_DIR .. "/" .. folder .. "/" .. folder .. ".toc") do
      line = line:gsub("\r", ""):gsub("\\", "/")
      if line ~= "" and not line:match("^#") then
        local chunk, err = loadfile(ADDON_DIR .. "/" .. folder .. "/" .. line)
        if not chunk then error(err, 0) end
        chunk(folder, target)
      end
    end
  end
  if shamanTimeLoaded then
    shamanTime = {}
    loadAddon("ShamanTimeForever", shamanTime)
  end
  if paladinTimeLoaded then
    paladinTime = {}
    loadAddon("PaladinTimeForever", paladinTime)
  end
  if cooldownTimeLoaded then
    cooldownTime = {}
    loadAddon("CooldownTime", cooldownTime)
  end
end

for line in ((battleTimeOnly or cooldownTimeOnly) and function() end or io.lines(ADDON_DIR .. "/LevelTimer.toc")) do
  line = line:gsub("\r", ""):gsub("\\", "/")  -- .toc-Pfade mit \ wie bei Blizzard
  if line ~= "" and not line:match("^#") then
    local chunk, err = loadfile(ADDON_DIR .. "/" .. line)
    if not chunk then error(err, 0) end
    chunk("LevelTimer", addon)
    if line == "Core/Bootstrap.lua" and type(addon.ADDON_ID) == "string" then  -- nicht bei stillgelegtem Namespace
      -- Texte vor PLAYER_LOGIN kämen in der Client-Sprache (ns.db.language fehlt noch): Zugriffe merken
      wow.earlyTexts = {}
      local index = getmetatable(addon.L).__index
      getmetatable(addon.L).__index = function(t, key)
        if not addon.db then
          local info = debug.getinfo(2, "Sl")
          table.insert(wow.earlyTexts, key .. " @ " .. tostring(info.short_src) .. ":" .. tostring(info.currentline))
        end
        return index(t, key)
      end
    end
  end
end

-- Schwester-Addon Battle Time: lädt im Client nach Level Time (OptionalDeps) und hängt sich dort ein; global
-- `battleTime` = sein Namespace (BattleTimeAPI)
battleTime = {}
-- Szenarien "*old_level_time*": Level Time ohne Einhänge-Marke (Version vor 4.x mit eigenem LevelTimerAPI)
-- (dazu ohne die seit 4.0 vorhandene Einhängefunktion SetExternalView, bis Battle Time geladen ist)
local oldLevelTime = (SCENARIO or ""):find("old_level_time", 1, true)
local externalView = addon.WindowModel and addon.WindowModel.SetExternalView
if oldLevelTime then addon.BATTLETIME_HOST, addon.WindowModel.SetExternalView = nil, nil end
-- Szenarien "*level_time_41*": Level Time 4.0/4.1 (Einhängepunkte vorhanden, aber noch ohne Marke)
if (SCENARIO or ""):find("level_time_41", 1, true) then addon.BATTLETIME_HOST = nil end
for line in ((withoutBattleTime or cooldownTimeOnly) and function() end or io.lines(ADDON_DIR .. "/BattleTime/BattleTime.toc")) do
  line = line:gsub("\r", ""):gsub("\\", "/")
  if line ~= "" and not line:match("^#") then
    local chunk, err = loadfile(ADDON_DIR .. "/BattleTime/" .. line)
    if not chunk then error(err, 0) end
    chunk("BattleTime", battleTime)
  end
end
if oldLevelTime then addon.WindowModel.SetExternalView = externalView end


-- Alerts.Notify schreibt nur noch eine Chatzeile, wenn die Karte nie erscheint (Karte oder Hinweisfenster genügen).
-- Die vielen Szenarien, die an den Hinweisen "Hinweis kam / kam nicht" prüfen, zählen weiter über wow.printed: jeder
-- nicht ausgeblendete Hinweis landet hier zusätzlich. wow.mirrorNotices = false prüft die echte Chatausgabe.
wow.mirrorNotices = true
if addon.Alerts then
  local notify = addon.Alerts.Notify
  addon.Alerts.Notify = function(notices, color, options)
    local list = (type(notices) == "string" or notices.text) and { notices } or notices
    for _, entry in ipairs(list) do
      if type(entry) == "string" then entry = { text = entry } end
      local text = addon.Alerts.Resolve(entry.text)
      local hidden = options and options.collect and addon.Hints.IsHidden(entry.hideKey or entry.key or text)
      if wow.mirrorNotices and not hidden then
        table.insert(wow.printed, text)
      end
    end
    return notify(notices, color, options)
  end
end

-- Lokales Entwickler-Addon LevelTimer_DataExtractor (Datensammler und Debug-Werkzeug von Level Time): eigener Namespace
-- (global `extractor`), hängt sich über LevelTimerAPI an. Szenarien mit "debug", "profiler" oder "extractor" im Namen
-- laden es automatisch (vor StreamGoal, wie im Client über OptionalDeps), andere rufen wow.loadExtractor() vor dem Login.
function wow.loadExtractor()
  if extractor then return extractor end
  extractor = {}
  for line in io.lines(ADDON_DIR .. "/LevelTimer_DataExtractor/LevelTimer_DataExtractor.toc") do
    line = line:gsub("\r", ""):gsub("\\", "/")
    if line ~= "" and not line:match("^#") then
      local chunk, err = loadfile(ADDON_DIR .. "/LevelTimer_DataExtractor/" .. line)
      if not chunk then error(err, 0) end
      chunk("LevelTimer_DataExtractor", extractor)
    end
  end
  return extractor
end
local scenarioName = SCENARIO or ""
if scenarioName:find("debug", 1, true) or scenarioName:find("profiler", 1, true)
  or scenarioName:find("extractor", 1, true) then
  wow.loadExtractor()
end

-- Schwester-Addon StreamGoal (Szenarien streamgoal_*, in Classic Era era_streamgoal_*): eigener Namespace, hängt wie
-- im Client von LevelTimer ab
if (SCENARIO or ""):match("^streamgoal_") or (SCENARIO or ""):match("^era_streamgoal_") then
  streamGoal = {}
  for line in io.lines(ADDON_DIR .. "/StreamGoal/StreamGoal.toc") do
    line = line:gsub("\r", ""):gsub("\\", "/")
    if line ~= "" and not line:match("^#") then
      local chunk, err = loadfile(ADDON_DIR .. "/StreamGoal/" .. line)
      if not chunk then error(err, 0) end
      chunk("StreamGoal", streamGoal)
    end
  end
end
