-- Seite "Alarm-Editor" der Einstellungen (Aufbau ruft UI/OptionsPages.lua): oben wird ein Alarm der Klasse gewählt, darunter
-- stehen seine Einstellungen (Assist/RuleConfig.lua): Aktiv, Auslöser (Stapel, Restzeit), Bedingung, Leuchtart, Farbe,
-- Text im Symbol und Ton, dazu Zurücksetzen auf die Klassen-Voreinstellung (einzeln und alle).
-- Im Kampf kann Forever Werte nicht lesen: Stapel-Schwelle und Bedingungen wirken über Blizzards Knöpfe, Restzeit und Text
-- nur außerhalb des Kampfs (steht in den Tooltips).
local _, ns = ...
if ns.INERT then return end
local L = ns.L
local Rules, Config, Effects = ns.AuraRules, ns.RuleConfig, ns.AlertEffects

local Editor = {}
ns.AlertEditor = Editor

local PREFIX = { cond = "CT_COND_", glow = "CT_GLOWTYPE_", text = "CT_TEXTCHOICE_", color = "CT_COLOR_" }
local SOUND_OFF, SOUND_GLOBAL = "off", "global"  -- Schlüssel der Tonwahl neben den Datei-IDs
local PREVIEW_WIDTH, PREVIEW_EDGE_WIDTH = 200, 20  -- Breite des Vorschau-Felds (Kasten quadratisch); Randprobe schmal
local PREVIEW_FIT = 100  -- größte Symbolgröße, die samt Leuchten (Faktor 1,7) noch in den Kasten passt
local PREVIEW_BACKDROP = { 0, 0, 0, 0.45 }
local PREVIEW_SAMPLE = { stacks = 5, timeLeft = 12 }  -- Beispielwerte wie /ct preview (AuraAlerts.Preview)
local selectedId  -- Regel-Id des gewählten Alarms (nil = erster der Klasse)

-- Gewählter Alarm (erster der Klasse, solange nichts gewählt ist)
function Editor.Selected()
  local first
  for _, rule in ipairs(Rules.ForPlayer()) do
    if Rules.Available(rule) then
      first = first or rule
      if rule.id == selectedId then return rule end
    end
  end
  return first
end

function Editor.Select(id) selectedId = id end

local function soundName(key)
  if key == SOUND_GLOBAL then return L.CT_SOUND_GLOBAL end
  for _, sound in ipairs(Effects.SOUNDS) do
    if sound.file == key then return L[sound.nameKey] end
  end
  return L.CT_SOUND_OFF
end

-- Ton des Alarms: aus, der globale Alarmton oder eine Datei aus der Liste (UI/AlertEffects.lua, SOUNDS)
local function soundChoice(rule)
  if ns.db.noSound[rule.id] then return SOUND_OFF end
  return Config.Get(rule, "sound") or SOUND_GLOBAL
end

local function setSound(rule, key)
  ns.SetBatch(function(db)
    db.noSound[rule.id] = key == SOUND_OFF or nil
    local file = type(key) == "number" and key or nil
    local cfg = db.ruleCfg[rule.id] or {}
    cfg.sound = file
    db.ruleCfg[rule.id] = next(cfg) and cfg or nil
  end)
  if type(key) == "number" and not ns.db.asMute then Effects.PlayFile(key, ns.db.asChannel) end  -- Probe
end

-- Vorschau des gewählten Alarms im Editor: derselbe Weg wie der echte Alarm (Effects.Build), je Alarm ein Bausatz;
-- der Leuchtrand zeigt nur eine kleine Randprobe im Kasten. Sie steht als festes Feld rechts neben den Einstellungen
-- (builder.SetSidePanel) und wird von jeder Änderung im Editor sofort über refreshPreview neu gezeichnet (kein Polling).
local kits = {}  -- [Regel-Id] = Bausatz der Vorschau
local previewBox, sizeText  -- Kasten des Felds und die Zeile "Echte Größe"

-- Bausatz der Vorschau des gewählten Alarms (Tests)
function Editor.PreviewKit()
  local rule = Editor.Selected()
  return rule and kits[rule.id]
end

local function kitOf(rule)
  local kit = kits[rule.id]
  if not kit then
    kit = Effects.Build(previewBox, rule, { anchor = previewBox, edgeParent = previewBox, edgeAnchor = previewBox,
      edgeWidth = PREVIEW_EDGE_WIDTH, warning = rule.condition == "missing" })
    Effects.SetIcon(kit, ns.AuraAlerts.SpellTexture(Rules.DisplaySpell(rule)))
    kits[rule.id] = kit
  end
  return kit
end

-- Vorschau neu zeichnen: liest nur die Datenbank (Config.Set schreibt sie sofort, auch beim verzögerten Anwenden)
local function refreshPreview()
  if not previewBox then return end
  for _, kit in pairs(kits) do Effects.SetShown(kit, false) end
  sizeText:SetText("")
  local rule = Editor.Selected()
  if not rule then return end
  local kit = kitOf(rule)
  Effects.Resize(kit, previewBox, 0)
  -- größere Symbole als der Kasten (samt Leuchten) werden verkleinert gezeigt, die echte Größe steht darunter
  local size = Effects.IconSize()
  local scale = math.min(1, PREVIEW_FIT / size)
  if kit.icon then kit.icon:SetScale(scale) end
  if scale < 1 then sizeText:SetText(L.CT_PREVIEW_REAL_SIZE:format(size)) end
  Effects.Recolor(kit, Config.Color(rule))
  if kit.glow then kit.glow:SetShown(Config.PulseOn(rule) and not ns.db.noGlow[rule.id]) end
  Effects.SetShown(kit, true, Rules.EdgeOn(rule))
  -- Stapel-Alarme zeigen die eingestellte Schwelle statt der festen Beispielzahl
  local sample = PREVIEW_SAMPLE
  if rule.condition == "stacks" then sample = { stacks = Config.Get(rule, "stacks"), timeLeft = PREVIEW_SAMPLE.timeLeft } end
  Effects.SetText(kit, ns.AlertConditions.Text(rule, sample))
end

local function buildPreview(builder)
  builder.SetSidePanel({
    width = PREVIEW_WIDTH,
    build = function(frame)
      local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
      title:SetPoint("TOPLEFT")
      Editor.previewTitle = title
      previewBox = CreateFrame("Frame", nil, frame)
      previewBox:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
      previewBox:SetPoint("TOPRIGHT", title, "BOTTOMRIGHT", 0, -8)
      previewBox:SetHeight(PREVIEW_WIDTH)
      local background = previewBox:CreateTexture(nil, "BACKGROUND")
      background:SetAllPoints()
      background:SetColorTexture(unpack(PREVIEW_BACKDROP))
      sizeText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      sizeText:SetPoint("TOP", previewBox, "BOTTOM", 0, -6)
      sizeText:SetWidth(PREVIEW_WIDTH)
    end,
    refresh = function()
      Editor.previewTitle:SetText(L.CT_SECTION_EDITOR_PREVIEW)
      refreshPreview()
    end,
  })
end

-- builder = Baustein von OptionsPages (bindet die Datenbank von Cooldown Time), refresh = Seite neu lesen
function Editor.Build(builder, refresh)
  buildPreview(builder)
  local function active() return Editor.Selected() ~= nil end
  -- Einstellung des gewählten Alarms ändern und die Vorschau sofort nachziehen (auch beim Ziehen eines Reglers)
  local function change(key, value, deferred)
    Config.Set(Editor.Selected(), key, value, deferred)
    refreshPreview()
  end
  local function isStacks() return active() and Editor.Selected().condition == "stacks" end
  local function isBuff() return active() and Editor.Selected().condition ~= "missing" end
  local function dropdown(label, key, values, enabled)
    builder.AddDropdown({
      label = label, enabled = enabled or active,
      choices = function()
        local choices = {}
        for _, value in ipairs(values) do choices[#choices + 1] = { key = value } end
        return choices
      end,
      get = function() return Config.Get(Editor.Selected(), key) or "default" end,
      nameOf = function(value) return L[PREFIX[key] .. value:upper()] end,
      set = function(value) change(key, value ~= "default" and value or nil) end,
    })
  end

  builder.AddSection("CT_SECTION_EDITOR")
  builder.AddDropdown({
    label = "CT_EDITOR_ALERT", enabled = active,
    choices = function()
      local choices = {}
      for _, rule in ipairs(Rules.ForPlayer()) do
        if Rules.Available(rule) then choices[#choices + 1] = { key = rule.id } end
      end
      return choices
    end,
    get = function() return Editor.Selected() and Editor.Selected().id end,
    nameOf = function(id)
      for _, rule in ipairs(Rules.ForPlayer()) do
        if rule.id == id then return Rules.DisplayName(rule) end
      end
      return L.CT_SOUNDS_AURA_NONE
    end,
    set = function(id)
      selectedId = id
      refreshPreview()
      refresh()
    end,
  })
  builder.AddToggles({
    { label = "CT_OPT_ENABLE", enabled = active,
      get = function(db) return Editor.Selected() ~= nil and not db.disabled[Editor.Selected().id] end,
      set = function(checked)
        local id = Editor.Selected().id
        ns.SetBatch(function(db) db.disabled[id] = (not checked) or nil end)
        refreshPreview()
      end },
  })

  builder.AddSection("CT_SECTION_EDITOR_WHEN")
  builder.AddSlider({
    label = "CT_EDITOR_STACKS", enabled = isStacks,
    min = Config.STACKS_MIN, max = Config.STACKS_MAX, step = 1,
    get = function() return active() and Config.Get(Editor.Selected(), "stacks") or Config.STACKS_MIN end,
    set = function(value) change("stacks", value, true) end,
    format = function(value) return tostring(value) end,
  })
  builder.AddSlider({
    label = "CT_EDITOR_REMAINING", enabled = isBuff,
    min = 0, max = Config.REMAINING_MAX, step = Config.REMAINING_STEP,
    get = function() return active() and Config.Get(Editor.Selected(), "remaining") or 0 end,
    set = function(value) change("remaining", value, true) end,
    format = function(value) return value == 0 and L.CT_SOUND_OFF or (value .. " s") end,
  })
  dropdown("CT_EDITOR_CONDITION", "cond", Config.CONDITIONS)

  builder.AddSection("CT_SECTION_EDITOR_LOOK")
  dropdown("CT_EDITOR_GLOW", "glow", Config.GLOW_TYPES)
  dropdown("CT_EDITOR_COLOR", "color", { "default", unpack(Config.COLOR_ORDER) })
  dropdown("CT_EDITOR_TEXT", "text", Config.TEXTS, isBuff)
  builder.AddDropdown({
    label = "CT_EDITOR_SOUND", enabled = function() return active() and Editor.Selected().effects.sound end,
    choices = function()
      local choices = { { key = SOUND_OFF }, { key = SOUND_GLOBAL } }
      for _, sound in ipairs(Effects.SOUNDS) do choices[#choices + 1] = { key = sound.file, group = L[sound.groupKey] } end
      return choices
    end,
    get = function() return active() and soundChoice(Editor.Selected()) or SOUND_OFF end,
    nameOf = soundName,
    set = function(key)
      setSound(Editor.Selected(), key)
      refreshPreview()
    end,
  })
  -- Probehören des gewählten Tons (auch bei stummgeschaltetem Alarmton): Kanal wie beim echten Alarm
  builder.AddButton("CT_SOUND_PLAY", function()
    Effects.PlayFile(Config.SoundFile(Editor.Selected()), ns.db.asChannel)
  end, { enabled = function()
    return active() and Editor.Selected().effects.sound and soundChoice(Editor.Selected()) ~= SOUND_OFF
  end })

  builder.AddSection("CT_SECTION_EDITOR_RESET")
  local confirmAll = ns.Widgets.ConfirmPopup("COOLDOWNTIME_RESET_ALERTS", "CT_EDITOR_RESET_ALL_ASK", function()
    Config.ResetAll()
    refresh()
  end)
  builder.AddButton("CT_EDITOR_RESET", function()
    Config.Reset(Editor.Selected())
    refresh()
  end, { enabled = active })
  builder.AddButton("CT_EDITOR_RESET_ALL", function() confirmAll() end)
end
