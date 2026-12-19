-- Stapel-Auren: Leucht-Bilder um den Charakter, die mit den Stapeln eines Buffs in Stufen wachsen (z.B. Waffe des
-- Mahlstroms, 5 Stapel: Blitz) und bei vollen Stapeln pulsieren. Schadensart, Stil und Form (Ring, Capsule, Top, Sides)
-- stehen in UI/AuraSprites.lua; jede Stufe besteht aus einem Bild oder einem gespiegelten Paar.
-- Ein verschiebbarer Anker (Frames.Register) in der Bildmitte.
-- Ohne Sperre (Auren lesbar): Lua liest die Stapel (Rules.Scan) und zeigt die Schichten 1..k und bei vollen Stapeln "Max".
-- Im Kampf (Stapel geheim, Lua darf nichts lesen oder vergleichen): Blizzards Aura-Container zeigt dieselben Schichten
-- selbst, Muster wie Assist/AuraAlerts.lua. Ein Container je Stufe (Blizzard legt die Knöpfe eines Containers
-- nebeneinander, die Schichten müssen aber übereinander liegen); Stufe k hängt an einer StatusBar im Knopf
-- (SetApplicationBar, min = max = k: Blizzard zeigt die Leiste ab k Stapeln, Blizzard_CustomAuraButton.lua,
-- ApplyApplicationBar), die Stufe "Max" bei maxStacks. Die Motive sind KINDER der Leiste (deren eigene Füllung verträgt
-- keine Texturkoordinaten). Gebaut wird nur ohne Sperre; im Kampf schaltet allein Blizzard (der Halter wechselt nur die
-- Deckkraft, nie Show/Hide: gleiche Gründe wie in AuraAlerts.lua). Pulsieren: AlertEffects.Pulse (dauerhaft, solange Max gilt, oder wenige
-- Durchgänge: saPulseEndless), ohne Sperre neu beim Erreichen von "Max".
-- Nach /reload im Kampf fehlt der Container bis zum Kampfende (Bau nur ohne Sperre).
-- Schadensart, Stil und Form wählt der Spieler (ns.db.saTheme/saStyle/saLayout je ruleId, sonst Vorgabe der Definition). Eine Änderung
-- gestaltet die vorhandenen Texturen neu (AuraSprites.Compose mit Liste: überzählige versteckt, nie neue Container) und
-- läuft nur ohne Sperre, sonst im nächsten Update nach dem Kampf.
-- Ungeprüft im Spiel: Stapelstufen im Kampf (Prüfung LT720.sprites.slots).
CooldownTimeCore.Define("Assist/StackAuras", function(_, ns)

local Rules, Sprites, Alerts = ns.AuraRules, ns.AuraSprites, ns.AuraAlerts

local StackAuras = {}
ns.StackAuras = StackAuras

local SPRITE_SIZE = 256
local CHECK_INTERVAL = 0.25
local HOLDER_LEVEL = 5

-- Standardgröße: der Kranz soll grob um den Charakter liegen (256er Anker allein ist dafür zu klein)
local DEFAULT_SCALE = 1.6
local anchor = CreateFrame("Frame", ns.GlobalName("StackAuras"), UIParent)
anchor:SetSize(SPRITE_SIZE, SPRITE_SIZE)

local entries = {}  -- je Definition: { def, rule, layers = { [Stufe] = Schicht }, maxLayer, slots = { [Stufe] = Knöpfe }, slotLayers }
local holder, previewing, containerFailed

-- Gewählte Schadensart, Stil und Form der Definition (ungültige Werte fallen auf die Vorgabe zurück)
local function chosenStyle(def)
  local db = ns.db
  local theme, style, layout = db and db.saTheme[def.ruleId], db and db.saStyle[def.ruleId], db and db.saLayout[def.ruleId]
  if not Sprites.IsTheme(theme) then theme = def.theme end
  if type(style) ~= "number" or style < 1 or style > Sprites.StyleCount(theme) or style % 1 ~= 0 then style = def.style end
  if not Sprites.IsShape(layout) then layout = def.layout end
  -- klassische Stile haben keine Säulen: auf die erste vorhandene Form ausweichen
  if not Sprites.HasShape(theme, style, layout) then layout = Sprites.SHAPES[1] end
  return theme, style, layout
end

local function pulseEndless() return ns.db and ns.db.saPulseEndless end

-- Eine Schicht = Liste der Texturen einer Stufe (step = 1..max oder "Max"); layer.n = benutzte Texturen (der Rest ist
-- Reserve für andere Anordnungen und versteckt). Mit layer wird sie neu gestaltet.
local function composeLayer(parent, def, step, layer, lua)
  local theme, style, layout = chosenStyle(def)
  local count
  layer, count = Sprites.Compose(parent, theme, style, layout, step, layer)
  layer.n = count
  if step == "Max" then
    -- Lua-Schichten: Play/Stop macht showLayers; Knöpfe in Blizzards Container: mit Show/Hide der Leiste (dort zeigt Blizzard)
    for _, texture in ipairs(layer) do
      if not rawget(texture, "pulseGroup") then
        local frame, wanted = not lua and parent or nil, lua and function() return false end or nil
        texture.pulseGroup = ns.AlertEffects.Pulse(texture, frame, wanted, pulseEndless, true)
      end
    end
  end
  return layer
end

local function newLayer(parent, def, step, lua)
  local layer = composeLayer(parent, def, step, nil, lua)
  layer.parent, layer.lua = parent, lua
  return layer
end

local function setLayerShown(layer, shown)
  for i, texture in ipairs(layer) do texture:SetShown(shown and i <= layer.n) end
end

local function ensureEntries()
  if #entries > 0 then return end
  for _, rule in ipairs(Rules.ForPlayer()) do
    for _, def in ipairs(ns.ClassSets.ForPlayer("stackAuras")) do
      if def.ruleId == rule.id then
        local entry = { def = def, rule = rule, layers = {}, slots = {}, slotLayers = {} }
        entry.style = table.concat({ chosenStyle(def) }, "/")
        for step = 1, def.maxStacks do
          entry.layers[step] = newLayer(anchor, def, step, true)
          setLayerShown(entry.layers[step], false)
        end
        entry.maxLayer = newLayer(anchor, def, "Max", true)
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
  -- Pulsieren nur beim Erreichen von "Max" neu starten, nicht bei jedem Aura-Ereignis; es läuft, solange Max gilt (saPulseEndless),
  -- sonst wenige Durchgänge; fallen die Stapel, endet es sofort
  if full ~= (entry.full or false) then
    for i = 1, entry.maxLayer.n do
      local group = entry.maxLayer[i].pulseGroup
      if full then group:Play() else group:Stop() end
    end
  end
  entry.full = full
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
  -- Blizzard richtet denselben Knopf oft erneut ein (Forever: 10 Einrichtungen je Stufe): Leiste und Bilder des Knopfs
  -- wiederverwenden. Neue Leisten ließen die alten samt Bildern am Knopf stehen, die beim Umstellen nicht mitzogen
  -- (Kampf zeigte alte und neue Formen übereinander, Screenshot 2026-12-13).
  local known = entry.slotLayers[button]
  local bar = known and known.bar
  if not bar then
    bar = CreateFrame("StatusBar", nil, button)
    bar:SetAllPoints(button)
    if bar.SetFillStyle and Enum and Enum.StatusBarFillStyle then bar:SetFillStyle(Enum.StatusBarFillStyle.StandardNoRangeFill) end
  end
  button:SetApplicationBar(bar, { minApplications = stacks, maxApplications = stacks })
  if known and known.step == slot then
    composeLayer(bar, def, slot, known.layer)
  else
    if known then setLayerShown(known.layer, false) end
    entry.slotLayers[button] = { layer = newLayer(bar, def, slot), step = slot, bar = bar }
  end
  entry.slots[slot] = (entry.slots[slot] or 0) + 1
end

-- Neue Schadensart, neuen Stil oder neue Form auf alle Texturen übertragen (Lua-Schichten und Blizzards Container);
-- nur ohne Sperre aufrufen
local function restyle(entry)
  local style = table.concat({ chosenStyle(entry.def) }, "/")
  if style == entry.style then return end
  entry.style = style
  local function redo(layer, step)
    local shown = layer[1] and layer[1]:IsShown()
    composeLayer(layer.parent, entry.def, step, layer, layer.lua)
    if layer.lua then setLayerShown(layer, shown) end
  end
  for step, layer in ipairs(entry.layers) do redo(layer, step) end
  redo(entry.maxLayer, "Max")
  for _, slot in pairs(entry.slotLayers) do redo(slot.layer, slot.step) end
end

local filterRevision  -- Rules.Revision() beim letzten Setzen der Filter der Container

local function candidateFilters(entry)
  local filters = { includeSpellIDs = {} }
  for spellId in pairs(Rules.Ids(entry.rule)) do filters.includeSpellIDs[spellId] = true end
  return filters
end

local function build()
  filterRevision = Rules.Revision()
  holder = CreateFrame("Frame", nil, anchor)
  holder:SetSize(SPRITE_SIZE, SPRITE_SIZE)
  holder:SetPoint("CENTER", anchor, "CENTER")
  holder:SetFrameLevel(anchor:GetFrameLevel() + HOLDER_LEVEL)
  holder:SetAlpha(0)  -- sichtbar erst mit der Sperre (setHolderAlpha); nie verstecken, siehe AuraAlerts.lua
  for _, entry in ipairs(entries) do
    local filters = candidateFilters(entry)
    entry.container = {}
    for slot = 1, entry.def.maxStacks + 1 do
      local key = slot > entry.def.maxStacks and "Max" or slot
      entry.container[slot] = Alerts.CreateContainer(holder, "stackAura" .. entry.def.ruleId .. slot, filters,
        function(button) initializeSlot(entry, key, button) end)
    end
  end
end

-- Neu gelernte Aura-IDs (AuraRules.learn) in die Filter der gebauten Container übernehmen (nur ohne Sperre)
local function updateFilters()
  if filterRevision == Rules.Revision() then return end
  filterRevision = Rules.Revision()
  for _, entry in ipairs(entries) do
    for slot, container in ipairs(entry.container) do
      local ok, err = pcall(container.SetAuraGroupCandidateFilters, container, "stackAura" .. entry.def.ruleId .. slot,
        candidateFilters(entry))
      if not ok then ns.Debug("stackAuras", "filter update failed: %s", err) end
    end
  end
end

-- Nur ohne Sperre, einmal; Fehler (z.B. fehlende Vorlage in Era) schalten die Funktion ab statt Fehler zu werfen
local function prepare()
  if InCombatLockdown() then return end
  if holder then return updateFilters() end
  if containerFailed or not CustomAuraContainerGroupDefaultOptions then return end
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
-- Anzeigebedingung (Core/Conditions.lua) je Stapel-Aura; der gemeinsame Halter der Container zeigt, wenn eine gilt
local function conditionMet(entry) return ns.Conditions.Met("stack:" .. entry.rule.id) end

local function anyShown()
  for _, entry in ipairs(entries) do
    if conditionMet(entry) then return true end
  end
  return false
end

function StackAuras.Update()
  if #entries == 0 then return end
  local enabled = ns.db.saEnabled
  local restricted = Rules.Restricted()
  if not restricted then
    for _, entry in ipairs(entries) do restyle(entry) end
  end
  if enabled and not restricted then prepare() end
  setHolderAlpha(enabled and restricted and anyShown())
  if previewing then return end
  local results = enabled and not restricted and Rules.Scan()
  if results == nil then return end  -- ohne Sperre unlesbar: Stand einfrieren statt raten
  for _, entry in ipairs(entries) do
    showLayers(entry, results and conditionMet(entry) and results[entry.rule.id].stacks or 0)  -- aus oder gesperrt: Lua zeigt nichts
  end
end

-- Alle Schichten am Bildschirm zeigen (Edit-Modus); die Einstellungen zeigen ihre eigene Vorschau (UI/StackAuraPreview.lua)
function StackAuras.Preview(on)
  previewing = on and true or false
  for _, entry in ipairs(entries) do showLayers(entry, on and entry.def.maxStacks or 0) end
  if not on then StackAuras.Update() end
end

-- Regeln des Spielers mit Stapel-Aura (für die Einstellungen). Unabhängig von den Einträgen des Logins: Level Time baut
-- seinen Reiter "Cooldown Time" schon beim Laden, vor PLAYER_LOGIN
function StackAuras.Rules()
  local list = {}
  for _, def in ipairs(ns.ClassSets.ForPlayer("stackAuras")) do list[#list + 1] = Rules.FindForPlayer(def.ruleId) end
  return list
end

-- Gewählte Schadensart / Stil / Form einer Regel dieser Liste
local function styleOf(rule, index)
  for _, def in ipairs(ns.ClassSets.ForPlayer("stackAuras")) do
    if def.ruleId == rule.id then return (select(index, chosenStyle(def))) end
  end
end
function StackAuras.Theme(rule) return styleOf(rule, 1) end
function StackAuras.Style(rule) return styleOf(rule, 2) end
function StackAuras.Layout(rule) return styleOf(rule, 3) end

-- Stapel bis zur vollen Stufe "Max" einer Regel dieser Liste
function StackAuras.MaxStacks(rule)
  for _, def in ipairs(ns.ClassSets.ForPlayer("stackAuras")) do
    if def.ruleId == rule.id then return def.maxStacks end
  end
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
    local slotTextures, slotSecret, slotPath, slotStep, pathRead, all = 0, 0, nil, nil, false, #entry.maxLayer
    for _, layer in ipairs(entry.layers) do all = all + #layer end
    for _, slot in pairs(entry.slotLayers) do
      all = all + #slot.layer
      -- Pfad kann geheim sein: nicht testen
      if not pathRead then slotPath, slotStep, pathRead = slot.layer[1]:GetTexture(), slot.step, true end
      for _, texture in ipairs(slot.layer) do
        -- Schichten in Blizzards Container: IsShown kann geheim sein (Forever, Prüfung LT720 vom 2026-12-13)
        local isShown = texture:IsShown()
        if ns.IsSecret(isShown) then slotSecret = slotSecret + 1 elseif isShown then slotTextures = slotTextures + 1 end
      end
    end
    local theme, style, layout = chosenStyle(entry.def)
    list[#list + 1] = { id = entry.def.ruleId, theme = theme, style = style, layout = layout, slots = slots,
      luaLayers = shown, luaTextures = textures, luaMax = entry.maxLayer[1]:IsShown(),
      luaPath = entry.layers[1][1]:GetTexture(), slotPath = slotPath, slotStep = slotStep, slotTextures = slotTextures,
      slotSecret = slotSecret,
      allTextures = all }
  end
  return { available = CustomAuraContainerGroupDefaultOptions ~= nil, built = holder ~= nil, failed = containerFailed == true,
    enabled = ns.db.saEnabled, restricted = Rules.Restricted(), holderAlpha = holder and holder:GetAlpha(), auras = list }
end

ns.Frames.Register({
  id = "stackAuras", frame = anchor, label = "CT_STACKAUR_FRAME", default = { "CENTER", "CENTER", 0, 0 },
  defaultScale = DEFAULT_SCALE,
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
ns.Conditions.OnChange(StackAuras.Update)
ns.RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED", StackAuras.Update)
end)
