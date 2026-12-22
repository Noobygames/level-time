-- Aura-Alarme zeigen und überwachen: ein Anker (verschiebbar, Frames.Register) mit einer Anzeige je Regel der Klasse.
-- Ohne Sperre (Auren lesbar): Lua wertet die Regeln aus (AuraRules.Scan), schaltet Symbol/Rand und spielt den Ton
-- beim Wechsel auf "aktiv". Im Kampf (Forever/Retail verbergen Auren, Werte sind geheim, Lua darf nichts vergleichen):
-- Blizzards Aura-Container (CreateFrame("AuraContainer", ..., "CustomAuraContainerTemplate"), Muster wie
-- Assist/CollapsedBuffs.lua in Level Time) zeigt die Wirkungen selbst:
--   present  Wirkungen hängen am Knopf; Blizzard zeigt den Knopf nur, solange die Aura da ist.
--   stacks   Wirkungen hängen an einer StatusBar im Knopf (SetApplicationBar, min = max = N); Blizzard zeigt die Leiste
--            nur ab N Stapeln (Blizzard_CustomAuraButton.lua, ApplyApplicationBar).
--   missing  Blizzard kann nichts zeigen, wenn die Aura fehlt. Umweg: Die Warnung (rötliches Symbol) liegt unter einem
--            Abdeck-Knopf mit dem echten Symbol, den Blizzard nur bei vorhandener Aura zeigt; fehlt sie, wird die
--            Warnung sichtbar.
-- Gebaut wird nur ohne Sperre und einmal je Regel (pcall; fehlt CustomAuraContainerGroupDefaultOptions, z.B. Classic
-- Era, bleibt die Funktion auf "ohne Sperre" beschränkt). Gelernte Aura-IDs (AuraRules) und der Filter werden nur dort
-- nachgezogen.
-- Blizzard sperrt jeden Knopf (und alles darunter) per ApplyAccessRestrictions (DenyTaintedAccessWhenAurasAreSecret):
--   Solange Auren geheim sind, darf unser Code nichts am Knopf ändern (Show/Hide/SetShown, Farbe, Leiste). Alles wird
--   ohne Sperre eingerichtet (initializeButton, applyKit); im Kampf ändert nur Blizzard etwas (Knopf zeigen/verbergen).
--   Die Wirkungen sind darum immer sichtbar; zu sehen sind sie nur, weil der Halter (unser eigener Rahmen über dem
--   Container, kein Kind des Knopfes) erst mit der Sperre gezeigt wird. Bedingungen ("nur im Kampf", Ziel, Gruppe)
--   wirken dort über den Halter; ist er gesperrt, bleibt der Stand vom letzten Takt (Fehler im Debug-Log "auraAlerts").
-- shortcut: "fehlt" im Kampf zeigt nur das Symbol (Abdeck-Knopf); der Leuchtrand bleibt auf dem Stand vor dem Kampf
--   eingefroren: Blizzard zeigt ohne Aura nichts, und der Abdeck-Knopf deckt nur seine eigene Fläche, nicht den
--   Bildschirmrand; Aufwertung, wenn ein Weg gefunden ist, ohne Aura etwas am Bildschirmrand zu zeigen
-- shortcut: Ton im Kampf nur für "present" und "fehlt" (AddAuraSound), ab N Stapeln nur ohne Sperre: AuraSoundInfo hat
--   keine Schwelle, ApplicationsIncreased spielte bei jedem Stapel (1, 2, ... N); die Leiste (min = max = N) zeigt
--   dagegen ab N Stapeln (Blizzard_CustomAuraButton.lua, ApplyApplicationBar: Anzeige bei applications >= min)
-- Der Container entsteht nur ohne Sperre: Login direkt in den Kampf zeigt erst nach dessen Ende etwas (Rang-IDs
--   und Zauberbuch-Lernen helfen erst dann; Prüfung LT663.auras.combatTrace)
-- Nach /reload im Kampf fehlt der Container bis zum Kampfende (Bau nur ohne Sperre).
-- Gegenstands-Regeln (z.B. Ankh) und Waffen-Verzauberung lesen keinen Buff: kein Container, Lua zeigt sie auch im Kampf.
-- shortcut: Tooltip am Gegenstands-Symbol nur außerhalb des Kampfs (Maus nur dann an, sonst fängt das Symbol Klicks
--   ins Spiel ab) und nicht im Layout-Modus (Ziehen des Ankers); Aufwertung, falls Spieler ihn im Kampf vermissen
-- Ungeprüft: Rand als Kind des Knopfes mit Anker am UIParent, eigene Kinder-Rahmen im Container (Prüfung LT663).
CooldownTimeCore.Define("Assist/AuraAlerts", function(_, ns)

local Rules, Effects = ns.AuraRules, ns.AlertEffects
local Config, Conditions = ns.RuleConfig, ns.AlertConditions

local AuraAlerts = {}
ns.AuraAlerts = AuraAlerts

local CHECK_INTERVAL = 0.25
local PREVIEW_SECONDS = 5
local SOUND_THROTTLE_SECONDS = 1
local HOLDER_LEVEL = 10  -- Halter der Container liegt über den Warn-Symbolen
local FALLBACK_TEXTURE = "Interface\\Icons\\INV_Misc_QuestionMark"
local COVER_EFFECTS = { icon = true }  -- "fehlt": der Abdeck-Knopf zeigt nur das Symbol

local anchor = CreateFrame("Frame", ns.GlobalName("Alerts"), UIParent)
anchor:SetSize(Effects.DEFAULT_ICON_SIZE, Effects.DEFAULT_ICON_SIZE)

local entries = {}  -- je Regel der Klasse: { rule, offsetX, view, active, container, holder, kit, kitRoot, bar, sounds }
local containerMode = false  -- true, solange Auren gesperrt sind (Blizzard zeigt)
local previewing = false
local previewToken = 0

-- Letzte Zustandswechsel für die Prüfung LT663.auras.combatTrace (und die Zeilen im Debug-Log über ns.Debug)
local TRACE_MAX = 30
local trace = {}
local function note(ruleId, format, ...)
  local text = ns.FormatDebug(format, ...)
  trace[#trace + 1] = { gt = GetTime(), rule = ruleId, text = text }
  if #trace > TRACE_MAX then table.remove(trace, 1) end
  ns.Debug("auraAlerts", "%s: %s", ruleId, text)
end

local function ruleIcon(rule)
  return Rules.Icon(rule) or FALLBACK_TEXTURE
end

AuraAlerts.RuleIcon = ruleIcon  -- Symbol auch für die Vorschau im Editor

-- Tooltip des Gegenstands-Symbols: Gegenstand plus Zeile der Regel mit dem Bestand
local function showItemTooltip(entry)
  GameTooltip:SetOwner(entry.view.icon, "ANCHOR_RIGHT")
  GameTooltip:SetItemByID(entry.rule.itemID)
  if entry.rule.tipKey then GameTooltip:AddLine(ns.L[entry.rule.tipKey]:format(entry.count or 0), 1, 0.82, 0, true) end
  GameTooltip:Show()
end

-- Maus am Gegenstands-Symbol nur bei Bedarf (nur bei Änderung gesetzt)
local function setItemMouse(entry, on)
  if not entry.rule.itemID or entry.mouse == on then return end
  entry.mouse = on
  entry.view.icon:EnableMouse(on)
  if not on and GameTooltip:IsOwned(entry.view.icon) then GameTooltip:Hide() end
end

local function ensureEntries()
  if #entries > 0 then return end
  for index, rule in ipairs(Rules.ForPlayer()) do
    local entry = { rule = rule, index = index, offsetX = (index - 1) * (Effects.IconSize() + Effects.ICON_GAP), sounds = {} }
    entry.view = Effects.Build(anchor, rule, { anchor = anchor, offsetX = entry.offsetX, edgeParent = UIParent,
      warning = Rules.Warns(rule) })
    Effects.SetIcon(entry.view, ruleIcon(rule))
    if rule.itemID and entry.view.icon then
      entry.view.icon:SetScript("OnEnter", function() showItemTooltip(entry) end)
      entry.view.icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
      setItemMouse(entry, false)
    end
    Effects.SetShown(entry.view, false)
    entries[#entries + 1] = entry
  end
end

---------------------------------------------------------------------------
-- Ohne Sperre: Lua schaltet
---------------------------------------------------------------------------
local function apply(entry, isActive, result)
  local rule = entry.rule
  local active = isActive and Rules.Shown(rule) and Conditions.Met(rule) or false
  Effects.SetIcon(entry.view, result.icon)
  Effects.SetShown(entry.view, active, Rules.EdgeOn(rule))
  Effects.SetText(entry.view, active and Conditions.Text(rule, result) or "")
  entry.count = result.stacks
  setItemMouse(entry, active and not InCombatLockdown())
  -- Ton beim Wechsel auf aktiv (nil = erster Stand: kein Ton); mit Kampfton (AddAuraSound) spielt der Client ihn selbst
  if active and entry.active == false and Rules.SoundOn(rule) and #entry.sounds == 0 then
    Effects.PlayFile(Config.SoundFile(rule))
  end
  if entry.active ~= active then
    note(rule.id, "active %s -> %s (present=%s stacks=%s)", entry.active, active, result.present, result.stacks)
  end
  entry.active = active
end

---------------------------------------------------------------------------
-- Blizzards Aura-Container für den Kampf
---------------------------------------------------------------------------
local function containerFilters(rule)
  local map = {}
  for spellId in pairs(Rules.Ids(rule)) do map[spellId] = true end
  return { includeSpellIDs = map }
end

local function clearSounds(entry)
  entry.soundsRegistered = false
  if C_UnitAuras and C_UnitAuras.RemoveAuraSound then
    for _, soundId in ipairs(entry.sounds) do pcall(C_UnitAuras.RemoveAuraSound, soundId) end
  end
  entry.sounds = {}
end

-- Der Client spielt den Kampfton ohne Lua-Prüfung: nur für Regeln, bei denen ihn nichts bremst (keine Restzeit-Schwelle,
-- keine Bedingung "nur wenn"/Anzeigebedingung, "fehlt" nur mit Warnung); sonst spielt der Lua-Weg (apply)
local function plainSound(rule)
  return Config.Get(rule, "remaining") == 0 and Config.Get(rule, "cond") == "any"
    and ns.db.showWhen["alert:" .. rule.id] == nil and Rules.CanWarn(rule)
end

-- Kampfton je Spell-ID: "present" beim Hinzukommen, "fehlt" beim Entfernen
local function registerSounds(entry)
  clearSounds(entry)
  entry.soundsStale = false
  entry.soundsRegistered = true
  local rule = entry.rule
  local triggers = Enum and Enum.UnitAuraSoundTrigger
  if not (Rules.SoundOn(rule) and triggers and C_UnitAuras and C_UnitAuras.AddAuraSound and plainSound(rule)) then return end
  local trigger = (rule.condition == "present" and triggers.Added) or (rule.condition == "missing" and triggers.Removed)
  if not trigger then return end
  for spellId in pairs(Rules.Ids(rule)) do
    local ok, soundId = pcall(C_UnitAuras.AddAuraSound, trigger, Effects.AuraSoundInfo({ unitToken = "player", spellID = spellId,
      outputChannel = ns.db.asChannel, throttleSeconds = SOUND_THROTTLE_SECONDS }, Config.SoundFile(rule)))
    if ok and soundId then
      entry.sounds[#entry.sounds + 1] = soundId
    else
      ns.Debug("auraAlerts", "aura sound for %s failed: %s", spellId, soundId)
    end
  end
end

-- Aufruf geschützt; ein Fehler (z.B. gesperrter Zugriff) steht im Debug-Log statt still zu verschwinden
local function try(what, fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then ns.Debug("auraAlerts", "%s failed: %s", what, err) end
  return ok
end

-- Läuft in Blizzards Umgebung für den Knopf der Regel; nur hier (ohne Sperre) dürfen wir ihn gestalten
local function initializeButton(entry, button)
  local rule = entry.rule
  button:SetSize(Effects.IconSize(), Effects.IconSize())
  entry.auraButton = button  -- nur für die Fehlersuche (CoverState)
  local parent = button
  if rule.condition == "stacks" then
    local bar = CreateFrame("StatusBar", nil, button)
    bar:SetAllPoints(button)
    entry.button = button
    button:SetApplicationBar(bar, { minApplications = Config.Get(rule, "stacks"), maxApplications = Config.Get(rule, "stacks") })
    entry.builtStacks = Config.Get(rule, "stacks")
    parent, entry.bar = bar, bar
  end
  local root = CreateFrame("Frame", nil, parent)
  root:SetAllPoints(parent)  -- sichtbar und nie geschaltet: im Kampf zeigt oder verbirgt nur Blizzard den Knopf
  local kit = Effects.Build(root, rule, { anchor = anchor, offsetX = entry.offsetX,
    effects = rule.condition == "missing" and COVER_EFFECTS or nil })
  if kit.texture then button:SetIcon(kit.texture) end
  entry.kit = kit
  if kit.glow then kit.glow:SetShown(Rules.GlowOn(rule)) end
  if kit.edge then kit.edge:SetShown(Rules.EdgeOn(rule)) end
end

-- Halter nur mit der Sperre (Blizzard zeigt) und wenn die Bedingung gilt; mit Restzeit-Schwelle bleibt er im Kampf aus
-- (die Restzeit ist dort geheim, Vergleich nur ohne Sperre). Ohne Sperre zeigt die Lua-Seite.
-- "Fehlt"-Regeln zeigen im Kampf keinen Blizzard-Knopf: Ein Knopf, der die Warnung abdecken soll, versagte im Spiel
-- immer wieder (Warnung trotz Schild); die Warnung hält stattdessen den Stand vom Kampfbeginn (setContainerMode)
local function holderShown(rule)
  return Rules.Restricted() and rule.condition ~= "missing" and Rules.Available(rule) and Rules.Shown(rule) and Conditions.Met(rule)
    and Config.Get(rule, "remaining") == 0
end
AuraAlerts.HolderShown = holderShown  -- auch für Assist/ActionGlow.lua

-- Nur bei Änderung und geschützt (pcall): Der Halter ist unser eigener Rahmen, kein Teil von Blizzards Knopf.
-- Er bleibt immer gezeigt und wird nur durchsichtig: Blizzards Container hört UNIT_AURA nur, solange er sichtbar ist
-- (Blizzard_AuraContainer.lua, ShouldRegisterForDynamicEvents), und ein Show() von uns im Kampf liefe sein
-- UpdateAllAuras (OnShow) mit unserem Taint gegen geheime Auren. Folge war: Schild mit 3 Ladungen beim Pull, aber kein
-- Knopf bis zur nächsten Aura-Änderung, die Warnung stand falsch da.
local function setHolderShown(entry)
  local shown = holderShown(entry.rule)
  if entry.holderShown == shown then return end
  if try("holder SetAlpha for " .. entry.rule.id, entry.holder.SetAlpha, entry.holder, shown and 1 or 0) then
    entry.holderShown = shown
  end
end

-- Leuchten, Rand, Farbe und Stapel-Schwelle der Knopf-Wirkungen: nur ohne Sperre (sonst bei der nächsten Gelegenheit)
local function applyKit(entry)
  local kit, rule = entry.kit, entry.rule
  if not kit then return end
  if Rules.Restricted() then
    entry.kitDirty = true
    return
  end
  entry.kitDirty = false
  if kit.glow then try("kit glow", kit.glow.SetShown, kit.glow, Rules.GlowOn(rule)) end
  if kit.edge then try("kit edge", kit.edge.SetShown, kit.edge, Rules.EdgeOn(rule)) end
  try("kit recolor", Effects.Recolor, kit, Config.Color(rule))
  local stacks = Config.Get(rule, "stacks")
  if entry.button and entry.builtStacks ~= stacks then  -- neue Stapel-Schwelle des Editors
    entry.builtStacks = stacks
    try("application bar", entry.button.SetApplicationBar, entry.button, entry.bar,
      { minApplications = stacks, maxApplications = stacks })
  end
end

-- Im Kampf verliert Blizzards Container Buffs von vor dem Pull, sobald sie sich ändern (Ladung verbraucht: Symbol weg
-- oder falsche Ladungen bis zum Neuzaubern; vermutlich passen die Instanz-IDs vor und im Kampf nicht zusammen).
-- UpdateAllAuras (für Addons gedacht, Blizzard_AuraContainer.lua) baut ihn komplett neu auf; einmal je Frame.
local containers = {}
local rebuildPending = false
local function rebuildContainers()
  rebuildPending = false
  for _, container in ipairs(containers) do
    local ok, err = pcall(container.UpdateAllAuras, container)
    if not ok then ns.Debug("auraAlerts", "container rebuild failed: %s", err) end
  end
end
ns.RegisterUnitEvent("UNIT_AURA", "player", function()
  if rebuildPending or not Rules.Restricted() then return end
  rebuildPending = true
  C_Timer.After(0, rebuildContainers)
end)

-- Auch für Container, die nicht über CreateContainer entstehen (Assist/AuraBar.lua)
function AuraAlerts.RebuildOnAuraChange(container)
  containers[#containers + 1] = container
end

-- Ein Aura-Container mit einer Gruppe (ein Knopf) links oben im Halter; auch für Assist/StackAuras.lua
function AuraAlerts.CreateContainer(holder, groupKey, filters, initializeFrame)
  local container = CreateFrame("AuraContainer", nil, holder, "CustomAuraContainerTemplate")
  container:SetPoint("TOPLEFT", holder, "TOPLEFT")
  container:SetUnit("player")
  container:SetFlowLayoutAnchorPoint("TOPLEFT")
  container:SetFlowLayoutGrowthDirection(AnchorUtil.FlowDirection.Right, AnchorUtil.FlowDirection.Down)
  container:AddAuraGroup(groupKey, "HELPFUL", { maxFrameCount = 1, candidateFilters = filters, initializeFrame = initializeFrame })
  AuraAlerts.RebuildOnAuraChange(container)
  return container
end

local function createContainer(entry)
  local holder = CreateFrame("Frame", nil, anchor)
  holder:SetSize(Effects.IconSize(), Effects.IconSize())
  holder:SetPoint("CENTER", anchor, "CENTER", entry.offsetX, 0)
  holder:SetFrameLevel(anchor:GetFrameLevel() + HOLDER_LEVEL)
  entry.holder, entry.holderShown = holder, false
  holder:SetAlpha(0)  -- sichtbar erst mit der Sperre (setHolderShown); nie verstecken, siehe dort
  return AuraAlerts.CreateContainer(holder, entry.rule.id, containerFilters(entry.rule),
    function(button) initializeButton(entry, button) end)
end

-- Nur ohne Sperre: Container bauen (einmal je Regel), Schalter und neu gelernte IDs übernehmen
local function prepare()
  if not CustomAuraContainerGroupDefaultOptions or InCombatLockdown() then return end
  for _, entry in ipairs(entries) do
    local enabled = Rules.IsEnabled(entry.rule)
    if enabled and not entry.container and not entry.containerFailed and not entry.rule.imbue and not entry.rule.itemID then
      local ok, result = pcall(createContainer, entry)
      if ok then
        entry.container, entry.filterRevision = result, Rules.Revision()
        registerSounds(entry)
        ns.Debug("auraAlerts", "container built for %s", entry.rule.id)
      else
        entry.containerFailed = true
        ns.Debug("auraAlerts", "container for %s failed: %s", entry.rule.id, result)
      end
    elseif entry.container then
      setHolderShown(entry)
      if entry.kitDirty then applyKit(entry) end
      -- Kampftöne nur bei eingeschalteter Regel
      if not enabled and entry.soundsRegistered then clearSounds(entry) end
      if enabled and (not entry.soundsRegistered or entry.soundsStale) then registerSounds(entry) end
      if enabled and entry.filterRevision ~= Rules.Revision() then
        local ok, err = pcall(entry.container.SetAuraGroupCandidateFilters, entry.container, entry.rule.id,
          containerFilters(entry.rule))
        if ok then
          entry.filterRevision = Rules.Revision()
          registerSounds(entry)
        else
          ns.Debug("auraAlerts", "filter update for %s failed: %s", entry.rule.id, err)
        end
      end
    end
  end
end

-- Umschalten zwischen Lua (ohne Sperre) und Blizzard (Sperre). Nur Regeln mit Container; die anderen bleiben im
-- letzten Stand eingefroren.
local function setContainerMode(on)
  if on == containerMode then return end
  containerMode = on
  note("*", "container mode %s (restricted=%s combat=%s)", on, Rules.Restricted(), InCombatLockdown())
  for _, entry in ipairs(entries) do
    if entry.container and Rules.IsEnabled(entry.rule) then
      -- "Fehlt" behält den letzten lesbaren Stand (Warnung nur, wenn der Buff beim Kampfbeginn fehlte);
      -- im Kampf löscht sie nur das eigene Neuzaubern (onPlayerCast), Ablaufen meldet erst das Kampfende
      if on and entry.rule.condition ~= "missing" then
        Effects.SetShown(entry.view, false)  -- sonst stünde das Symbol doppelt
      end
    end
    if not on then entry.active = nil end  -- erster Stand nach dem Kampf ohne Ton
  end
end

---------------------------------------------------------------------------
-- Ablauf
---------------------------------------------------------------------------
function AuraAlerts.Update()
  if previewing or #entries == 0 then return end
  local restricted = Rules.Restricted()
  if not restricted then prepare() end
  setContainerMode(restricted)
  if restricted then
    -- im Kampf: Blizzards Knöpfe nach Bedingung schalten, Waffen-Verzauberung und Gegenstände bleiben lesbar
    for _, entry in ipairs(entries) do
      if entry.holder then setHolderShown(entry) end
      local result = Rules.OwnResult(entry.rule)
      if result then
        apply(entry, Rules.IsActive(entry.rule, result), result)
      elseif entry.missing ~= nil then
        -- "Fehlt": der Aura-Stand bleibt eingefroren, Schalter und Bedingungen gelten weiter
        apply(entry, entry.missing, { icon = entry.icon, present = not entry.missing, stacks = 0 })
      end
    end
    return
  end
  local results = Rules.Scan()
  if not results then return end  -- ohne Sperre unlesbar: Stand einfrieren statt raten
  for _, entry in ipairs(entries) do
    local result = results[entry.rule.id]
    local isActive = Rules.IsActive(entry.rule, result)
    if entry.rule.condition == "missing" then entry.missing, entry.icon = isActive, result.icon end
    apply(entry, isActive, result)
  end
end

-- Alle Wirkungen zeigen (Vorschau, /ct und Layout-Modus); seconds = danach automatisch aus
function AuraAlerts.Preview(on, seconds)
  previewing = on
  previewToken = previewToken + 1
  for _, entry in ipairs(entries) do
    -- Regeln für ungelernte Zauber (z.B. Kampfrausch) zeigen auch hier nichts: im Spiel erschienen sie nie
    Effects.SetShown(entry.view, on and Rules.Available(entry.rule), Rules.EdgeOn(entry.rule))
    Effects.SetText(entry.view, on and Conditions.Text(entry.rule, Conditions.Sample(entry.rule)) or "")
    setItemMouse(entry, false)  -- Layout-Modus: der Anker muss sich ziehen lassen
    if not on then entry.active = nil end
  end
  if on and seconds then
    local token = previewToken
    C_Timer.After(seconds, function()
      if previewing and previewToken == token then AuraAlerts.Preview(false) end
    end)
  end
  if not on then AuraAlerts.Update() end
end

-- Je Regel: ID-Liste, gelernte IDs, Stand; dazu die letzten Zustandswechsel (Prüfung LT663.auras.combatTrace)
function AuraAlerts.Trace()
  local function sorted(map)
    local list = {}
    for spellId in pairs(map or {}) do list[#list + 1] = spellId end
    table.sort(list)
    return list
  end
  local rules = {}
  for _, entry in ipairs(entries) do
    local rule = entry.rule
    rules[#rules + 1] = { id = rule.id, ids = sorted(Rules.Ids(rule)), learned = sorted(ns.db.learned[rule.id]),
      active = entry.active, container = entry.container ~= nil, sounds = #entry.sounds }
  end
  return { restricted = Rules.Restricted(), containerMode = containerMode, rules = rules, transitions = trace }
end

function AuraAlerts.IsPreviewing() return previewing end

-- Einstellungen geändert (ns.RegisterApply): Größe, Leuchten, gewählter Ton und Kampftöne neu setzen
-- shortcut: Container-Symbole (Blizzard-Knöpfe im Kampf) übernehmen die neue Größe erst nach /reload
local lastSoundFile
function AuraAlerts.Refresh()
  local size = Effects.IconSize()
  anchor:SetSize(size, size)
  for _, entry in ipairs(entries) do
    entry.offsetX = (entry.index - 1) * (size + Effects.ICON_GAP)
    Effects.Resize(entry.view, anchor, entry.offsetX)
    if entry.view.glow then entry.view.glow:SetShown(Rules.GlowOn(entry.rule)) end
    local color = Config.Color(entry.rule)
    Effects.Recolor(entry.view, color)
    applyKit(entry)
    -- prepare() legt die Kampftöne mit den neuen Werten wieder an; im Kampf bleiben die alten, bis er endet
    if entry.container then
      if Rules.Restricted() then entry.soundsStale = true else clearSounds(entry) end
    end
  end
  local file = Effects.SoundFile()
  if lastSoundFile and file ~= lastSoundFile then Effects.PlaySound() end  -- Probe der neuen Wahl
  lastSoundFile = file
  AuraAlerts.Update()
end

function AuraAlerts.TogglePreview()
  AuraAlerts.Preview(not previewing, PREVIEW_SECONDS)
  return previewing
end

AuraAlerts.PREVIEW_SECONDS = PREVIEW_SECONDS

-- Zustand für /ct list und die Debug-Prüfungen
-- Für die Fehlersuche (Prüfung LT663.auras.coverState): Knopf, Abdeck-Symbol und Warnung mit Ebene und Mitte; im Kampf
-- verweigert Blizzard den Zugriff auf den Knopf, dann steht dort der Fehler
-- Kit-Teile hängen an Blizzards Knopf: unter Sperre verweigert der Client den Zugriff
local function kitVisible(region, method)
  if not region then return false end
  local ok, visible = pcall(function() return region[method or "IsVisible"](region) end)
  if ok then return visible end
  return "denied"
end

function AuraAlerts.CoverState(entry)
  local function frameInfo(frame)
    if not frame then return nil end
    local ok, info = pcall(function()
      local x, y = frame:GetCenter()
      return { shown = frame:IsShown(), visible = frame:IsVisible(), level = frame:GetFrameLevel(),
        strata = frame:GetFrameStrata(), alpha = frame:GetEffectiveAlpha(), x = x and math.floor(x), y = y and math.floor(y),
        w = math.floor(frame:GetWidth()) }
    end)
    return ok and info or { error = tostring(info) }
  end
  return { button = frameInfo(entry.auraButton), kitIcon = frameInfo(entry.kit and entry.kit.icon),
    holder = frameInfo(entry.holder), warning = frameInfo(entry.view.icon) }
end

function AuraAlerts.State()
  local list = {}
  for _, entry in ipairs(entries) do
    local kit, learned = entry.kit, 0
    for _ in pairs(ns.db.learned[entry.rule.id] or {}) do learned = learned + 1 end
    list[#list + 1] = { id = entry.rule.id, nameKey = entry.rule.nameKey, enabled = Rules.IsEnabled(entry.rule),
      active = entry.active, container = entry.container ~= nil, failed = entry.containerFailed == true,
      holderShown = entry.holder ~= nil and entry.holder:IsShown() and entry.holder:GetAlpha() > 0,
      holderFrameShown = entry.holder ~= nil and entry.holder:IsShown(),  -- nie versteckt (Container hört sonst nicht)
      barShown = kitVisible(entry.bar, "IsShown"),
      kitIconVisible = kitVisible(kit and kit.icon),
      kitEdgeVisible = kitVisible(kit and kit.edge),
      viewIconShown = entry.view.icon ~= nil and entry.view.icon:IsShown(),
      viewEdgeShown = entry.view.edge ~= nil and entry.view.edge:IsShown(),
      viewText = entry.view.text and entry.view.text:GetText(), mouse = entry.mouse,
      sounds = #entry.sounds, learned = learned, cover = AuraAlerts.CoverState(entry) }
  end
  return { available = CustomAuraContainerGroupDefaultOptions ~= nil, containerMode = containerMode,
    restricted = Rules.Restricted(), previewing = previewing, rules = list }
end

-- Standardlagen der vier Anzeigen untereinander, ohne Überlappung bei Größe 1: Stapel-Aura 256 hoch um die Mitte
-- (±128), darüber mit 16 Abstand die Alarme (Symbol 56; Platz für ihr Leuchten), darunter mit je 8 Abstand
-- Aura-Leiste (eine Zeile, 32) und Abklingzeiten (Kern 40 plus Nebenzeile 32)
ns.Frames.Register({
  id = "alerts", frame = anchor, label = "CT_ALERTS_FRAME", default = { "CENTER", "CENTER", 0, 172 },
  preview = function(on) AuraAlerts.Preview(on) end,
})

ns.OnLogin(function()
  ensureEntries()
  AuraAlerts.Refresh()
end)
ns.RegisterApply(AuraAlerts.Refresh)
ns.Every(CHECK_INTERVAL, AuraAlerts.Update)
-- Sperre beginnt: sofort umschalten, nicht erst beim nächsten Takt
-- Im Kampf: eigener Zauber einer "Fehlt"-Regel (Zauber-ID des Spielers bleibt lesbar) nimmt die gehaltene Warnung weg
local function onPlayerCast(_, _, spellID)
  if not containerMode or ns.IsSecret(spellID) then return end
  for _, entry in ipairs(entries) do
    local rule = entry.rule
    if rule.condition == "missing" and not rule.imbue and entry.missing and Rules.Ids(rule)[spellID] then
      entry.missing = false
      Effects.SetShown(entry.view, false)
      Effects.SetText(entry.view, "")
      note(rule.id, "active true -> false (recast %s in combat)", spellID)
      entry.active = false
    end
  end
end
ns.RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player", onPlayerCast)
ns.RegisterEvent("PLAYER_REGEN_DISABLED", AuraAlerts.Update)
ns.Conditions.OnChange(AuraAlerts.Update)  -- Kampf-/Ortswechsel der Anzeigebedingung
ns.RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED", AuraAlerts.Update)
end)
