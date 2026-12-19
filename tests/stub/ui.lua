-- Teil der nachgebauten WoW-API (tests/wow_stub.lua):
-- Oberfläche: Buffs, benannte Frames, Schriften, Blizzard-Rahmen, Dialoge, Einstellungsmenü, Texte der Clients.
-- Gemeinsame Helfer kommen über stub (Spielzustand, Frames).
local stub = ...
local state = stub.state
local newFrame = stub.newFrame


-- Buffs ändern sich im Client nie ohne UNIT_AURA: wow.state.buffs = { ... } meldet das Event für den Spieler
-- (der Aura-Schnappschuss in Lib/Auras.lua liest erst danach neu)
do
  local buffs = state.buffs
  state.buffs = nil
  setmetatable(state, {
    __index = function(_, key) if key == "buffs" then return buffs end end,
    __newindex = function(self, key, value)
      if key ~= "buffs" then return rawset(self, key, value) end
      buffs = value
      wow.fire("UNIT_AURA", "player")
    end,
  })
end

-- Benannte Frames landen wie im Client als Global (z.B. LevelTimerFrame)
-- Text-Methoden gibt es im Client nur an FontStrings (und EditBox/SimpleHTML), nicht an Frame/Button: dort fehlen sie
-- (nil wie im Client, ein Aufruf bricht ab)
local TEXT_ONLY = { "SetJustifyH", "SetJustifyV", "SetWordWrap", "GetStringWidth" }
local WITHOUT_TEXT = { Frame = true, Button = true, CheckButton = true, StatusBar = true }

CreateFrame = function(kind, name, parent)
  local frame = newFrame()
  frame._type = kind or "Frame"
  if WITHOUT_TEXT[frame._type] then
    for _, method in ipairs(TEXT_ONLY) do
      rawset(frame, method, function() error("attempt to call a nil value (" .. method .. " on " .. frame._type .. ")", 2) end)
    end
  end
  frame._name = name
  frame._parent = parent
  if name then _G[name] = frame end
  return frame
end
-- Forever: Blizzards Aura-Container (Blizzard_AuraContainer). AddAuraGroup merkt Filter und Optionen in frame._groups
-- und ruft initializeFrame einmal mit einem Knopf auf; alle Container in state.auraContainers
if state.interface == 16001 then
  CustomAuraContainerGroupDefaultOptions = {}
  AnchorUtil = AnchorUtil or {}
  AnchorUtil.FlowDirection = { Left = -1, Right = 1, Up = 1, Down = -1 }
  local createPlain = CreateFrame
  -- Blizzard sperrt Knopf und alles darunter (DenyTaintedAccessWhenAurasAreSecret): Show/Hide/SetShown werfen, solange
  -- state.aurasSecret gilt; abgewiesene Aufrufe zählt state.auraButtonDenied
  local function restrict(frame)
    frame._auraRestricted = true
    local index = getmetatable(frame).__index
    for _, method in ipairs({ "Show", "Hide", "SetShown" }) do
      frame[method] = function(self, ...)
        if state.aurasSecret then
          state.auraButtonDenied = (state.auraButtonDenied or 0) + 1
          error("Aura button: " .. method .. "() denied while tainted and auras are secret")
        end
        return index(self, method)(self, ...)
      end
    end
  end
  CreateFrame = function(kind, name, parent, template)
    local frame = createPlain(kind, name, parent)
    if parent and rawget(parent, "_auraRestricted") then restrict(frame) end
    if kind == "AuraContainer" then
      frame._template, frame._groups = template, {}
      state.auraContainers = state.auraContainers or {}
      table.insert(state.auraContainers, frame)
      frame.SetUnit = function(self, unit) self._unit = unit end
      frame.AddAuraGroup = function(self, key, filterString, options)
        self._groups[key] = { filterString = filterString, options = options }
        if options.initializeFrame then
          local button = createPlain("AuraButton", nil, self)
          restrict(button)
          button.SetIcon = function(b, texture) b._icon = texture end
          button.SetApplicationBar = function(b, bar, barOptions)
            b._applicationBar, b._applicationBarOptions = bar, barOptions
            -- wie Forever: die Leiste trägt danach geheime Aspekte, Skript-Hooks darauf sind gesperrt
            rawset(bar, "HookScript", function(_, script)
              error("StatusBar:HookScript(): Cannot assign script handler for '" .. script:lower() .. "' (blocked by secret aspects)")
            end)
          end
          self._groups[key].button = button
          options.initializeFrame(button)
        end
      end
      frame.UpdateAllAuras = function(self) rawset(self, "_rebuilds", (rawget(self, "_rebuilds") or 0) + 1) end
      frame.SetAuraGroupCandidateFilters = function(self, key, filters)
        self._groups[key].options.candidateFilters = filters
      end
    end
    return frame
  end
end
function CooldownFrame_Set(self, start, duration, enable)
  if self then
    self._cdStart = start
    self._cdDuration = duration
    self._cdEnable = enable
  end
end
UIParent, Minimap, GameTooltip, GameFontNormalLarge = newFrame(), newFrame(), newFrame(), newFrame()
-- Font-Objekte: CreateFont legt ein benanntes an; SetFont/GetFont merken Schrift, Größe und Flags, CopyFontObject
-- übernimmt sie (Blizzards Objekte haben im Stub FRIZQT__ in 12)
local function newFont()
  local font = newFrame()
  font._font = { "Fonts\\FRIZQT__.TTF", 12, "" }
  font.SetFont = function(self, face, size, flags) self._font = { face, size, flags } end
  font.GetFont = function(self) return unpack(self._font) end
  font.CopyFontObject = function(self, source) self._font = { source:GetFont() } end
  return font
end
function CreateFont(name)
  local font = newFont()
  if name then _G[name] = font end
  return font
end
GameFontNormal, GameFontHighlight, GameFontNormalSmall = newFont(), newFont(), newFont()
GameFontHighlightSmall, GameFontNormalHuge = newFont(), newFont()
-- Spielerrahmen: Classic-Rahmen (Szenarien era_classic_frame*) mit PlayerFrameTexture und PlayerName wie PlayerFrame.xml
if (SCENARIO or ""):match("^era_classic_frame") then
  PlayerFrame = newFrame()
  PlayerFrameTexture = PlayerFrame:CreateTexture()
  PlayerName = PlayerFrame:CreateFontString()
  PlayerFrameManaBar = newFrame()
end
-- Quest-Schriften (Blizzard_Fonts_Shared/Shared, alle Clients)
QuestFont, QuestFontLeft, QuestFontNormalSmall = newFont(), newFont(), newFont()
QuestTitleFont, QuestTitleFontBlackShadow = newFont(), newFont()
-- Fehlerfenster und Zonentext; UIErrorsFrame merkt Meldungen in _messages
UIErrorsFrame, ZoneTextFrame, SubZoneTextFrame = newFrame(), newFrame(), newFrame()
UIErrorsFrame._events.UI_ERROR_MESSAGE = true
UIErrorsFrame._messages = {}
-- Lösch-Dialog und Filme: StaticPopup1 (.which, Eingabefeld), CinematicFrame mit Bestätigung
StaticPopup1, StaticPopup1EditBox = newFrame(), newFrame()
StaticPopup1.GetName = function() return "StaticPopup1" end
StaticPopup1._shown = false
CinematicFrame, CinematicFrameCloseDialogConfirmButton = newFrame(), newFrame()
CinematicFrameCloseDialogConfirmButton.Click = function(self) self._clicks = (rawget(self, "_clicks") or 0) + 1 end
DELETE_ITEM_CONFIRM_STRING = "LÖSCHEN"

UIErrorsFrame.AddMessage = function(self, text) table.insert(self._messages, text) end
ERR_INV_FULL = "Inventar ist voll."
ERR_FRIEND_OFFLINE_S = "%s ist jetzt offline."

UISpecialFrames, SlashCmdList = {}, {}
StaticPopupDialogs, YES, NO = {}, "Ja", "Nein"
-- Blizzards Einstellungsmenü (alle vier Clients haben Settings): Anmeldungen in wow.settingsCategories.
-- Szenarien legacy_options*: Client ohne Settings, nur InterfaceOptions_AddCategory (wow.interfaceOptions)
wow.settingsCategories, wow.interfaceOptions = {}, {}
if (SCENARIO or ""):match("^legacy_options") then
  InterfaceOptions_AddCategory = function(frame) table.insert(wow.interfaceOptions, frame) end
else
  Settings = {
    RegisterCanvasLayoutCategory = function(frame, name)
      return { frame = frame, name = name, GetID = function() return name end }
    end,
    RegisterAddOnCategory = function(category) table.insert(wow.settingsCategories, category) end,
  }
end
-- Dialog nicht anzeigen, sondern merken; Tests bestätigen mit StaticPopupDialogs[name].OnAccept
function StaticPopup_Show(name, textArg1, _, data)
  wow.popup = { name = name, text = textArg1, data = data }
end
COMBATLOG_XPGAIN_FIRSTPERSON = "%s stirbt, Ihr bekommt %d Erfahrung."
COMBATLOG_XPGAIN_EXHAUSTION1 = "%s stirbt, Ihr bekommt %d Erfahrung. (%s EP-Bonus durch %s)"
ERR_ZONE_EXPLORED_XP = "%1$s entdeckt: %2$d Erfahrung erhalten."
OPEN_LOCK_SELF = "Ihr führt %s auf %s aus."
COMBATLOG_HONORGAIN = "%s stirbt, ehrenhafter Sieg Rang: %s (Geschätzte Ehrenpunkte: %d)"
COMBATLOG_HONORAWARD = "Euch wurden %d Ehrenpunkte zuerkannt."
-- Texte wie im deutschen Client (WoW Forever, per /dump geprüft)
INSTANCE_RESET_SUCCESS = "'%s' wurde zurückgesetzt."
INSTANCE_RESET_FAILED = "'%s' kann nicht zurückgesetzt werden. Es halten sich noch Spieler in der Instanz auf."
TRANSFER_ABORT_TOO_MANY_INSTANCES = "Ihr habt in letzter Zeit zu viele Instanzen betreten."
LOOT_ITEM_SELF = "Ihr erhaltet Beute: %s."
LOOT_ITEM_SELF_MULTIPLE = "Ihr erhaltet Beute: %sx%d."
LOOT_ITEM_PUSHED_SELF = "Ihr erhaltet einen Gegenstand: %s."
LOOT_ITEM_PUSHED_SELF_MULTIPLE = "Ihr erhaltet einen Gegenstand: %sx%d."
LOOT_ITEM_CREATED_SELF = "Ihr stellt her: %s."
LOOT_ITEM_CREATED_SELF_MULTIPLE = "Ihr stellt her: %sx%d."
-- Würfeln um Beute wie im deutschen Classic-Era-Client (Ketho/BlizzardInterfaceResources classic_era deDE)
LOOT_ROLL_ALL_PASSED = "|HlootHistory:%d|h[Beute]|h: Alle haben gepasst auf: %s"
LOOT_ROLL_DISENCHANT = "%s hat für '%s' Entzauberung gewählt."
LOOT_ROLL_DISENCHANT_SELF = "|HlootHistory:%d|h[Beute]|h: Ihr habt für %s Entzauberung gewählt."
LOOT_ROLL_GREED = "|HlootHistory:%d|h[Beute]|h: %s hat für %s Gier ausgewählt"
LOOT_ROLL_GREED_SELF = "|HlootHistory:%d|h[Beute]|h: Ihr habt für %s Gier ausgewählt"
LOOT_ROLL_LOST_ROLL = "|HlootHistory:%d|h[Beute]|h: Ihr habt %s - %d gewürfelt auf: %s"
LOOT_ROLL_NEED = "|HlootHistory:%d|h[Beute]|h: %s hat für %s Bedarf ausgewählt"
LOOT_ROLL_NEED_SELF = "|HlootHistory:%d|h[Beute]|h: Ihr habt für %s Bedarf ausgewählt"
LOOT_ROLL_PASSED = "|HlootHistory:%d|h[Beute]|h: %s passt auf: %s"
LOOT_ROLL_PASSED_AUTO = "|HlootHistory:%d|h[Beute]|h: %s passt automatisch auf %s, weil er den Gegenstand nicht benutzen kann."
LOOT_ROLL_PASSED_SELF = "|HlootHistory:%d|h[Beute]|h: Ihr habt gepasst auf: %s"
LOOT_ROLL_ROLLED_GREED = "|HlootHistory:%d|h[Beute]|h: Wurf für Gier: %d für %s von %s"
LOOT_ROLL_ROLLED_NEED = "|HlootHistory:%d|h[Beute]|h: Wurf für Bedarf: %d für %s von %s"
LOOT_ROLL_STARTED = "|HlootHistory:%d|h[Beute]|h: %s"
LOOT_ROLL_WON = "|HlootHistory:%d|h[Beute]|h: %s gewinnt: %s"
LOOT_ROLL_WON_NO_SPAM_NEED = "|HlootHistory:%d|h[Beute]|h: %s hat gewonnen: %s |cff818181(Bedarf - %d)|r"
LOOT_ROLL_YOU_WON = "|HlootHistory:%d|h[Beute]|h: Ihr gewinnt: %s"
LOOT_ROLL_YOU_WON_NO_SPAM_NEED = "|HlootHistory:%d|h[Beute]|h: Ihr habt gewonnen: %s |cff818181(Bedarf - %d)|r"
-- Rufmeldungen (Retail-Form; Classic: "Your %s reputation has increased by %d.")
FACTION_STANDING_INCREASED = "Euer Ruf bei der Fraktion '%s' hat sich um %d verbessert."
FACTION_STANDING_INCREASED_ACCOUNT_WIDE = "Der Ruf Eurer Kriegsmeute bei der Fraktion '%s' hat sich um %d verbessert."
FACTION_STANDING_INCREASED_ACH_BONUS = "Euer Ruf bei der Fraktion '%s' hat sich um %d verbessert. (+%.1f Bonus)"
FACTION_STANDING_INCREASED_GENERIC = "Euer Ruf bei der Fraktion '%s' hat sich verbessert."

function GetCurrentKeyBoardFocus() return wow.focus end

wow.overrideBindings = {}
-- Geschützt wie im Client: in der Kampfsperre ADDON_ACTION_BLOCKED (hier als Fehler, den die Tests sehen)
local function protected(name)
  if wow.state.combatLockdown then error("ADDON_ACTION_BLOCKED: " .. name .. " in combat") end
end
function SetOverrideBindingClick(owner, _, key, buttonName, mouseClick)
  protected("SetOverrideBindingClick")
  wow.overrideBindings[owner] = wow.overrideBindings[owner] or {}
  wow.overrideBindings[owner][key] = { buttonName = buttonName, mouseClick = mouseClick or "LeftButton" }
end
function SetOverrideBinding(owner, _, key, action)
  protected("SetOverrideBinding")
  wow.overrideBindings[owner] = wow.overrideBindings[owner] or {}
  wow.overrideBindings[owner][key] = { action = action }
end
-- Eigene Tasten des Spielers: wow.state.bindingKeys[aktion] = "KEY"
-- Ungünstigster Fall (LT-606): sieht auch Override-Bindungen, wie es der Client womöglich tut
function GetBindingKey(action)
  local own = (wow.state.bindingKeys or {})[action]
  if own then return own end
  for _, list in pairs(wow.overrideBindings) do
    for key, binding in pairs(list) do
      if binding.action == action then return key end
    end
  end
end
-- Geheime Zahlen bleiben geheim (im Client gibt AbbreviateNumbers einen geheimen Text zurück)
function AbbreviateNumbers(value)
  if value == wow.SECRET then return wow.SECRET end
  return tostring(value)
end
function ClearOverrideBindings(owner)
  protected("ClearOverrideBindings")
  if owner then
    wow.overrideBindings[owner] = nil
  else
    wow.overrideBindings = {}
  end
end
-- Farbwert wie im Client (CreateColor)
function CreateColor(r, g, b, a) return { r = r, g = g, b = b, a = a } end
