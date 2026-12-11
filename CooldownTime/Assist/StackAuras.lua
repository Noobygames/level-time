-- Stapel-Auren: Bild-Motive um den Charakter, die mit den Stapeln eines Buffs in Stufen wachsen (z.B. Waffe des
-- Mahlstroms, 5 Stapel: Blitz) und bei vollen Stapeln als Kranz pulsieren. Die Anordnung (layout "Ring", "Top" oder
-- "Sides") steht in AuraSprites.LAYOUTS; jede Stufe besteht aus einem oder zwei gedrehten Motivbildern.
-- Ein verschiebbarer Anker (Frames.Register) in der Bildmitte.
-- Ohne Sperre (Auren lesbar): Lua liest die Stapel (Rules.Scan) und zeigt die Schichten 1..k und bei vollen Stapeln "Max".
-- Im Kampf (Stapel geheim, Lua darf nichts lesen oder vergleichen): Blizzards Aura-Container zeigt dieselben Schichten
-- selbst, Muster wie Assist/AuraAlerts.lua. Ein Container je Stufe (Blizzard legt die Knöpfe eines Containers
-- nebeneinander, die Schichten müssen aber übereinander liegen); Stufe k hängt an einer StatusBar im Knopf
-- (SetApplicationBar, min = max = k: Blizzard zeigt die Leiste ab k Stapeln, Blizzard_CustomAuraButton.lua,
-- ApplyApplicationBar), die Stufe "Max" bei maxStacks. Die Motive sind KINDER der Leiste (deren eigene Füllung verträgt
-- keine Texturkoordinaten). Gebaut wird nur ohne Sperre; im Kampf schaltet allein Blizzard (der Halter wechselt nur die
-- Deckkraft, nie Show/Hide: gleiche Gründe wie in AuraAlerts.lua). Pulsieren: Animationsgruppe, einmal beim Bau gestartet.
-- Nach /reload im Kampf fehlt der Container bis zum Kampfende (Bau nur ohne Sperre).
-- Ungeprüft im Spiel: Stapelstufen im Kampf (Prüfung LT720.sprites.slots).
local _, ns = ...
if ns.INERT then return end

local Rules, Sprites, Alerts = ns.AuraRules, ns.AuraSprites, ns.AuraAlerts

local StackAuras = {}
ns.StackAuras = StackAuras

local SPRITE_SIZE = 256
local CHECK_INTERVAL = 0.25
local PULSE_LOW_ALPHA = 0.45
local PULSE_SECONDS = 0.6
local HOLDER_LEVEL = 5

-- Mitgelieferte Auren: ruleId aus AuraRules (Spell-IDs samt gelernter), maxStacks (höchstens 5: so viele Stufen haben
-- die Layouts), theme aus AuraSprites.THEMES, layout aus AuraSprites.LAYOUTS
local DEFINITIONS = {
  { ruleId = "maelstrom", maxStacks = 5, theme = "Lightning", layout = "Ring" },
}

local anchor = CreateFrame("Frame", ns.GlobalName("StackAuras"), UIParent)
anchor:SetSize(SPRITE_SIZE, SPRITE_SIZE)

local entries = {}  -- je Definition: { def, rule, layers = { [1..max] = Textur }, maxLayer, slots = { [Stufe] = Knöpfe }, ... }
local holder, previewing, containerFailed

local function pulse(texture)
  local group = texture:CreateAnimationGroup()
  group:SetLooping("BOUNCE")
  local alpha = group:CreateAnimation("Alpha")
  alpha:SetFromAlpha(1)
  alpha:SetToAlpha(PULSE_LOW_ALPHA)
  alpha:SetDuration(PULSE_SECONDS)
  group:Play()
  return group
end

-- Eine Schicht = Liste der Texturen einer Stufe (step = 1..max oder "Max")
local function newLayer(parent, def, step)
  local layer = Sprites.Compose(parent, def.theme, def.layout, step)
  if step == "Max" then
    for _, texture in ipairs(layer) do texture.pulse = pulse(texture) end
  end
  return layer
end

local function setLayerShown(layer, shown)
  for _, texture in ipairs(layer) do texture:SetShown(shown) end
end

local function ensureEntries()
  if #entries > 0 then return end
  for _, rule in ipairs(Rules.ForPlayer()) do
    for _, def in ipairs(DEFINITIONS) do
      if def.ruleId == rule.id then
        local entry = { def = def, rule = rule, layers = {}, slots = {} }
        for step = 1, def.maxStacks do
          entry.layers[step] = newLayer(anchor, def, step)
          setLayerShown(entry.layers[step], false)
        end
        entry.maxLayer = newLayer(anchor, def, "Max")
        setLayerShown(entry.maxLayer, false)
        entries[#entries + 1] = entry
      end
    end
  end
end

---------------------------------------------------------------------------
-- Ohne Sperre: Lua schaltet die Schichten
---------------------------------------------------------------------------
local function showLayers(entry, stacks)
  for step, layer in ipairs(entry.layers) do setLayerShown(layer, step <= stacks) end
  local full = stacks >= entry.def.maxStacks
  setLayerShown(entry.maxLayer, full)
  if full then
    for _, texture in ipairs(entry.maxLayer) do
      if not texture.pulse:IsPlaying() then texture.pulse:Play() end
    end
  end
end

---------------------------------------------------------------------------
-- Blizzards Aura-Container für den Kampf
---------------------------------------------------------------------------
-- Läuft in Blizzards Umgebung für den Knopf einer Stufe; nur hier (ohne Sperre) dürfen wir ihn gestalten
local function initializeSlot(entry, slot, button)
  local def = entry.def
  local stacks = slot == "Max" and def.maxStacks or slot
  button:SetSize(SPRITE_SIZE, SPRITE_SIZE)
  -- 256er Knöpfe liegen über der Bildmitte (auch mit Halter-Alpha 0): keine Maus fangen, sonst blockieren sie Klicks
  -- auf Gegner und ein Rechtsklick bräche den Buff ab (AuraButton hat OnClick)
  button:EnableMouse(false)
  local bar = CreateFrame("StatusBar", nil, button)
  bar:SetAllPoints(button)
  if bar.SetFillStyle and Enum and Enum.StatusBarFillStyle then bar:SetFillStyle(Enum.StatusBarFillStyle.StandardNoRangeFill) end
  button:SetApplicationBar(bar, { minApplications = stacks, maxApplications = stacks })
  newLayer(bar, def, slot)
  entry.slots[slot] = (entry.slots[slot] or 0) + 1
end

local function build()
  holder = CreateFrame("Frame", nil, anchor)
  holder:SetSize(SPRITE_SIZE, SPRITE_SIZE)
  holder:SetPoint("CENTER", anchor, "CENTER")
  holder:SetFrameLevel(anchor:GetFrameLevel() + HOLDER_LEVEL)
  holder:SetAlpha(0)  -- sichtbar erst mit der Sperre (setHolderAlpha); nie verstecken, siehe AuraAlerts.lua
  for _, entry in ipairs(entries) do
    local filters = { includeSpellIDs = {} }
    for spellId in pairs(Rules.Ids(entry.rule)) do filters.includeSpellIDs[spellId] = true end
    entry.container = {}
    for slot = 1, entry.def.maxStacks + 1 do
      local key = slot > entry.def.maxStacks and "Max" or slot
      entry.container[slot] = Alerts.CreateContainer(holder, "stackAura" .. entry.def.ruleId .. slot, filters,
        function(button) initializeSlot(entry, key, button) end)
    end
  end
end

-- Nur ohne Sperre, einmal; Fehler (z.B. fehlende Vorlage in Era) schalten die Funktion ab statt Fehler zu werfen
local function prepare()
  if holder or containerFailed or not CustomAuraContainerGroupDefaultOptions or InCombatLockdown() then return end
  local ok, err = pcall(build)
  if not ok then
    containerFailed = true
    ns.Debug("stackAuras", "build failed: %s", err)
  end
end

-- Halter nur mit der Sperre gezeigt (sonst zeigt Lua); nur Deckkraft, nie Show/Hide; geschützt, nur bei Änderung
local function setHolderAlpha(shown)
  if not holder or holder.saShown == shown then return end
  if pcall(holder.SetAlpha, holder, shown and 1 or 0) then holder.saShown = shown end
end

---------------------------------------------------------------------------
-- Ablauf
---------------------------------------------------------------------------
function StackAuras.Update()
  if #entries == 0 then return end
  local enabled = ns.db.saEnabled
  local restricted = Rules.Restricted()
  if enabled and not restricted then prepare() end
  setHolderAlpha(enabled and restricted)
  if previewing then return end
  local results = enabled and not restricted and Rules.Scan()
  if results == nil then return end  -- ohne Sperre unlesbar: Stand einfrieren statt raten
  for _, entry in ipairs(entries) do
    showLayers(entry, results and results[entry.rule.id].stacks or 0)  -- aus oder gesperrt: Lua zeigt nichts
  end
end

-- Alle Schichten zeigen (Edit-Modus)
function StackAuras.Preview(on)
  previewing = on and true or false
  for _, entry in ipairs(entries) do showLayers(entry, on and entry.def.maxStacks or 0) end
  if not on then StackAuras.Update() end
end

-- Zustand für die Prüfung LT720.sprites.slots: Layout, Knöpfe je Stufe (Stufe 1..max, "Max"), gezeigte Lua-Schichten und Texturen
function StackAuras.State()
  local list = {}
  for _, entry in ipairs(entries) do
    local slots, shown, textures = {}, 0, 0
    for step = 1, entry.def.maxStacks do slots[step] = entry.slots[step] or 0 end
    slots.Max = entry.slots.Max or 0
    for _, layer in ipairs(entry.layers) do
      local count = 0
      for _, texture in ipairs(layer) do if texture:IsShown() then count = count + 1 end end
      if count > 0 then shown = shown + 1 end
      textures = textures + count
    end
    list[#list + 1] = { id = entry.def.ruleId, theme = entry.def.theme, layout = entry.def.layout, slots = slots,
      luaLayers = shown, luaTextures = textures, luaMax = entry.maxLayer[1]:IsShown() }
  end
  return { available = CustomAuraContainerGroupDefaultOptions ~= nil, built = holder ~= nil, failed = containerFailed == true,
    enabled = ns.db.saEnabled, restricted = Rules.Restricted(), holderAlpha = holder and holder:GetAlpha(), auras = list }
end

ns.Frames.Register({
  id = "stackAuras", frame = anchor, label = "CT_STACKAUR_FRAME", default = { "CENTER", "CENTER", 0, 0 },
  preview = StackAuras.Preview,
  hide = function() ns.Set("saEnabled", false) end,
})

ns.OnLogin(function()
  ensureEntries()
  StackAuras.Update()
end)
ns.RegisterApply(StackAuras.Update)
ns.Every(CHECK_INTERVAL, StackAuras.Update)
ns.RegisterEvent("PLAYER_REGEN_DISABLED", StackAuras.Update)
ns.RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED", StackAuras.Update)
