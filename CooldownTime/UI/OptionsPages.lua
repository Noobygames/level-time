-- Seiten der Einstellungen von Cooldown Time (Alarme, Alarm-Editor, Abklingzeiten, Auren, Töne), einmal definiert für beide Fenster:
-- das eigene (UI/Options.lua) und den Reiter "Cooldown Time" in den Einstellungen von Level Time (dessen Datei
-- UI/Options/CooldownTime.lua ruft Build). Je Alarm der Klasse Schalter für Aktiv, Ton und Leuchten, dann Darstellung,
-- Allgemein, Leisten und Töne. Aufbau, Tooltips und Aktualisierung übernimmt LevelTimer_Core/Lib/OptionsBuilder.lua.
-- Die Alarme hängen von der Klasse des Spielers ab; allein baut das Fenster daher erst beim ersten Öffnen.
local _, ns = ...
if ns.INERT then return end
local L = ns.L
local Rules, Effects = ns.AuraRules, ns.AlertEffects
local Builder = ns.OptionsBuilder

local OptionsPages = {}
ns.OptionsPages = OptionsPages
OptionsPages.TAB = "OPTIONS_TAB_COOLDOWNTIME"  -- Reiter in Level Time

local ICON_SIZE_MIN, ICON_SIZE_MAX, ICON_SIZE_STEP = 32, 128, 4

local BAR_ICON_MIN, BAR_ICON_MAX, BAR_ICON_STEP = 24, 48, 2
local BAR_SPACING_MAX = 16

local builder, hosted  -- Fenster, in das gerade gebaut wird (eigenes oder Level Time), und ob es Level Time ist
local selectedAura  -- Schlüssel der Aura, deren Töne die Seite "Töne" zeigt (nil = erste)

local function auraName(target)
  return tostring(C_Spell.GetSpellName(target.icon) or target.icon)
end

local function currentAura()
  local first
  for _, target in ipairs(ns.AuraSounds.Targets()) do
    first = first or target
    if target.key == selectedAura then return target end
  end
  return first
end

-- Töne zur Wahl: aus + die Alarmtöne (UI/AlertEffects.lua, SOUNDS)
local function soundDropdown(label, field)
  local function active() return currentAura() ~= nil end
  builder.AddDropdown({
    label = label, enabled = active,
    choices = function()
      local choices = { { key = ns.AuraSounds.OFF } }
      for _, sound in ipairs(Effects.SOUNDS) do choices[#choices + 1] = { key = sound.file, group = L[sound.groupKey] } end
      return choices
    end,
    get = function() return active() and ns.AuraSounds.Config(currentAura().key)[field] or ns.AuraSounds.OFF end,
    nameOf = function(file)
      for _, sound in ipairs(Effects.SOUNDS) do
        if sound.file == file then return L[sound.nameKey] end
      end
      return L.CT_SOUND_OFF
    end,
    set = function(file)
      ns.AuraSounds.Set(currentAura().key, field, file)
      if file ~= ns.AuraSounds.OFF and not ns.db.asMute then Effects.PlayFile(file, ns.db.asChannel) end  -- Probe
    end,
  })
  builder.AddButton("CT_SOUND_PLAY", function()
    local file = ns.AuraSounds.Config(currentAura().key)[field]
    if file and file ~= ns.AuraSounds.OFF then Effects.PlayFile(file, ns.db.asChannel) end
  end, { enabled = function()
    if not active() then return false end
    local file = ns.AuraSounds.Config(currentAura().key)[field]
    return file ~= nil and file ~= ns.AuraSounds.OFF
  end })
end

-- Schalter einer Einstellung der Leiste (Zurücksetzen auf den Standard der Einstellung)
local function boolToggle(label, key, enabled)
  return {
    label = label, enabled = enabled,
    get = function(db) return db[key] end,
    set = function(checked) ns.Set(key, checked) end,
    reset = { get = function() return ns.db[key] end, set = function(value) ns.db[key] = value end,
      default = function() return ns.SettingDefault(key) end },
  }
end

-- Schalter einer Regel; setName = Menge in der Datenbank, in der [Regel-Id] = true "aus" bedeutet (db.disabled, noSound, noGlow)
local function ruleToggle(rule, label, setName, available)
  local definition = {
    label = label,
    available = available,
    get = function(db) return not db[setName][rule.id] end,
    set = function(checked) ns.SetBatch(function(db) db[setName][rule.id] = (not checked) or nil end) end,
    reset = { get = function() return ns.db[setName][rule.id] end,
      set = function(value) ns.db[setName][rule.id] = value end, default = function() return nil end },
  }
  -- Ton und Leuchten nur bedienbar, solange der Alarm an ist
  if setName ~= "disabled" then definition.enabled = function(db) return not db.disabled[rule.id] end end
  return definition
end

-- Bausteine tragen das host von Cooldown Time (Einstellungen, Standardwerte, Setzen): im Fenster von Level Time sind
-- dessen Werte nicht die von Cooldown Time. get/enabled bekommen dort die Datenbank von Level Time und lesen stattdessen die eigene.
local function ownDb(db)
  if db == nil or (ns.hostApi and db == ns.hostApi.db) then return ns.db end
  return db
end

local function bind(definition)
  definition.host = Builder.DEFAULT_HOST
  for _, field in ipairs({ "get", "enabled" }) do
    local original = definition[field]
    if original then definition[field] = function(db) return original(ownDb(db)) end end
  end
  local reset = definition.reset
  if reset and hosted then
    local set = reset.set
    reset.set = function(value) set(value) ns.ApplySettings() end  -- Level Time wendet nur seine eigenen Einstellungen an
  end
  return definition
end

local function bindAll(list)
  for _, definition in ipairs(list) do bind(definition) end
  return list
end

-- Baut alle Seiten in target (OptionsBuilder-Fenster): allein als vier Reiter in eigenem Fenster, mit Level Time (inHost)
-- als Reiter "Cooldown Time" mit vier Unterseiten. Die Fußleiste und Finish gehören dem Fenster (UI/Options.lua).
function OptionsPages.Build(target, inHost)
  hosted = inHost
  builder = setmetatable({
    AddToggles = function(list) return target.AddToggles(bindAll(list)) end,
    AddSlider = function(definition) return target.AddSlider(bind(definition)) end,
    AddChooser = function(definition) return target.AddChooser(bind(definition)) end,
    AddDropdown = function(definition) return target.AddDropdown(bind(definition)) end,
    AddTextInput = function(definition) return target.AddTextInput(bind(definition)) end,
    AddPage = function(key) if hosted then target.AddSubPage(key) else target.AddPage(key) end end,
    FinishPage = function() if not hosted then target.FinishPage() end end,
    Refresh = function() target.Refresh(hosted and ns.hostApi.db or ns.db) end,
  }, { __index = target })
  if hosted then target.AddPage(OptionsPages.TAB) end
  -- Position von Alarmen und Leiste ändern (Lib/EditMode.lua): allein als Fußknopf des Fensters, gehostet auf der ersten Seite
  local function editMode()
    target.panel:Hide()  -- Platz für die Anzeigen
    ns.EditMode.Enter()
  end
  builder.AddPage("CT_PAGE_ALERTS")
  if hosted then target.AddButton("CT_EDIT_MODE", editMode) end
  for _, rule in ipairs(Rules.ForPlayer()) do
    if Rules.Available(rule) then
      builder.AddSection(rule.nameKey)
      builder.AddToggles({
        ruleToggle(rule, "CT_OPT_ENABLE", "disabled"),
        ruleToggle(rule, "CT_OPT_SOUND", "noSound", function() return rule.effects.sound end),
        ruleToggle(rule, "CT_OPT_GLOW", "noGlow", function() return rule.effects.glow end),
      })
    end
  end

  builder.AddSection("CT_SECTION_DISPLAY")
  builder.AddSlider({
    label = "CT_ICON_SIZE", setting = "iconSize",
    min = ICON_SIZE_MIN, max = ICON_SIZE_MAX, step = ICON_SIZE_STEP,
    get = function(db) return db.iconSize end,
    set = function(value) ns.SetDeferred("iconSize", value) end,
    format = function(value) return value .. " px" end,
  })
  local sounds = {}
  for _, sound in ipairs(Effects.SOUNDS) do
    sounds[#sounds + 1] = { value = sound.file, name = Builder.Localized(sound.nameKey), group = Builder.Localized(sound.groupKey) }
  end
  builder.AddChooser({ label = "CT_SOUND_CHOICE", setting = "soundFile", choices = sounds })
  builder.AddPreviewButton("CT_PREVIEW", {
    start = function()
      ns.AuraAlerts.Preview(true, ns.AuraAlerts.PREVIEW_SECONDS)
      Effects.PlaySound()
    end,
    stop = function() ns.AuraAlerts.Preview(false) end,
    active = function() return ns.AuraAlerts.IsPreviewing() end,
  })

  builder.AddSection("SECTION_GENERAL")
  if not hosted then  -- gehostet gilt die Sprache von Level Time
    local languages = { { value = ns.AUTO_LANGUAGE, name = Builder.Localized("LANGUAGE_AUTO") } }
    for _, language in ipairs(ns.languages) do
      languages[#languages + 1] = { value = language.code, name = function() return language.name end }
    end
    builder.AddChooser({ label = "LANGUAGE", setting = "language", choices = languages })
  end
  -- Zurücksetzen nur hide, nicht die Position am Rand
  builder.AddToggles({
    { label = "CT_SHOW_MINIMAP", get = function() return not ns.MinimapHidden() end,
      set = function(checked) ns.SetMinimapHidden(not checked) end,
      reset = { get = ns.MinimapHidden, set = ns.StoreMinimapHidden, default = ns.MinimapHiddenDefault } },
  })
  builder.FinishPage()

  builder.AddPage("CT_PAGE_EDITOR")
  ns.AlertEditor.Build(builder, function() builder.Refresh(ns.db) end)
  builder.FinishPage()

  builder.AddPage("CT_PAGE_BARS")
  builder.AddSection("CT_SECTION_BAR")
  builder.AddToggles({
    boolToggle("CT_BAR_SHOW", "cdBarShow"),
    boolToggle("CT_BAR_ONLY_ACTIVE", "cdOnlyActive", function(db) return db.cdBarShow end),
    boolToggle("CT_BAR_READY_GLOW", "cdReadyGlow", function(db) return db.cdBarShow end),
    boolToggle("CT_BAR_SORT", "cdSortByRemaining", function(db) return db.cdBarShow end),
    boolToggle("CT_BAR_TRINKETS", "cdTrinkets", function(db) return db.cdBarShow end),
  })
  builder.AddSlider({
    label = "CT_BAR_ICON_SIZE", setting = "cdIconSize",
    min = BAR_ICON_MIN, max = BAR_ICON_MAX, step = BAR_ICON_STEP,
    get = function(db) return db.cdIconSize end,
    set = function(value) ns.SetDeferred("cdIconSize", value) end,
    format = function(value) return value .. " px" end,
  })
  builder.AddSlider({
    label = "CT_BAR_SPACING", setting = "cdSpacing",
    min = 0, max = BAR_SPACING_MAX, step = 1,
    get = function(db) return db.cdSpacing end,
    set = function(value) ns.SetDeferred("cdSpacing", value) end,
    format = function(value) return value .. " px" end,
  })
  local directions = {}
  for _, direction in ipairs({ "right", "left", "up", "down" }) do
    directions[#directions + 1] = { value = direction, name = Builder.Localized("CT_GROW_" .. direction:upper()) }
  end
  builder.AddChooser({ label = "CT_BAR_GROW", setting = "cdGrow", choices = directions })

  -- Zauberbuch: Voreinstellungen der Klasse (an) und weitere Zauber mit Abklingzeit zum Dazuwählen
  local presets = {}
  for _, row in ipairs(ns.CooldownSpells.PickerList()) do
    presets[#presets + 1] = {
      label = "CT_BAR_PRESET", tip = "CT_BAR_PRESET_TIP", enabled = function(db) return db.cdBarShow end,
      text = function()
        local icon = C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(row.spellId)
        return (icon and ("|T" .. icon .. ":14|t ") or "") .. tostring(C_Spell.GetSpellName(row.spellId) or row.spellId)
      end,
      get = function() return ns.CooldownSpells.IsTracked(row) end,
      set = function(checked) ns.CooldownSpells.SetTracked(row, checked) end,
    }
  end
  if #presets > 0 then
    builder.AddSection("CT_SECTION_PRESETS")
    builder.AddToggles(presets)
    -- Zusammenfassen: Zauber mit gemeinsamer Abklingzeit als ein Symbol (erstes gelerntes Mitglied zeigt Symbol und Zeit)
    builder.AddSection("CT_SECTION_GROUPS")
    local function rowName(row)
      return tostring(C_Spell.GetSpellName(row.spellId) or row.spellId)
    end
    local function trackedRows(exceptKey)
      local rows = {}
      for _, row in ipairs(ns.CooldownSpells.PickerList()) do
        if row.key ~= exceptKey and ns.CooldownSpells.IsTracked(row) then rows[#rows + 1] = row end
      end
      return rows
    end
    local function groupName(group)
      local names = {}
      for _, member in ipairs(group) do
        for _, row in ipairs(ns.CooldownSpells.PickerList()) do
          if row.key == member then names[#names + 1] = rowName(row) end
        end
      end
      return table.concat(names, " + ")
    end
    local combineFirst  -- Schlüssel des Zaubers, der zusammengefasst werden soll
    local function enabledBar(db) return db.cdBarShow end
    builder.AddDropdown({
      label = "CT_GROUP_FIRST", enabled = enabledBar,
      choices = function()
        local choices = {}
        for _, row in ipairs(trackedRows()) do choices[#choices + 1] = { key = row.key, name = rowName(row) } end
        return choices
      end,
      get = function() return combineFirst end,
      nameOf = function(key)
        for _, row in ipairs(trackedRows()) do
          if row.key == key then return rowName(row) end
        end
        return L.CT_GROUP_PICK
      end,
      set = function(key) combineFirst = key builder.Refresh(ns.db) end,
    })
    builder.AddDropdown({
      label = "CT_GROUP_WITH", enabled = function(db) return db.cdBarShow and combineFirst ~= nil end,
      choices = function()
        local choices = {}
        for _, row in ipairs(trackedRows(combineFirst)) do choices[#choices + 1] = { key = row.key, name = rowName(row) } end
        return choices
      end,
      get = function() return nil end,
      nameOf = function() return L.CT_GROUP_PICK end,
      set = function(key)
        ns.CooldownSpells.Combine(combineFirst, key)
        combineFirst = nil
        builder.Refresh(ns.db)
      end,
    })
    builder.AddDropdown({
      label = "CT_GROUP_DISSOLVE", enabled = function(db) return db.cdBarShow and #ns.CooldownSpells.Groups() > 0 end,
      choices = function()
        local choices = {}
        for index, group in ipairs(ns.CooldownSpells.Groups()) do choices[#choices + 1] = { key = index, name = groupName(group) } end
        return choices
      end,
      get = function() return nil end,
      nameOf = function() return L.CT_GROUP_DISSOLVE_PICK end,
      set = function(index)
        ns.CooldownSpells.Dissolve(index)
        builder.Refresh(ns.db)
      end,
    })
  end

  -- Eigene Zauber und Gegenstände: Eingabe fügt hinzu, die Auswahl entfernt
  builder.AddSection("CT_SECTION_CUSTOM")
  local function addInput(label, kind)
    builder.AddTextInput({
      label = label, get = function() return "" end, enabled = function(db) return db.cdBarShow end,
      set = function(text)
        if text ~= "" and not ns.CooldownBar.AddCustom(kind, text) then ns.Print(L.CT_BAR_ADD_INVALID:format(text)) end
      end,
    })
  end
  addInput("CT_BAR_ADD_SPELL", "spell")
  addInput("CT_BAR_ADD_ITEM", "item")
  builder.AddDropdown({
    label = "CT_BAR_REMOVE", enabled = function(db) return db.cdBarShow end,
    choices = function()
      local choices = {}
      for _, id in ipairs(ns.db.cdSpells) do
        choices[#choices + 1] = { key = "spell:" .. id, name = (C_Spell.GetSpellName(id) or "?") .. " (" .. id .. ")" }
      end
      for _, id in ipairs(ns.db.cdItems) do
        choices[#choices + 1] = { key = "item:" .. id, name = (C_Item.GetItemInfo(id) or "?") .. " (" .. id .. ")" }
      end
      return choices
    end,
    get = function() return nil end,
    nameOf = function() return L.CT_BAR_REMOVE_PICK end,
    set = function(key)
      local kind, id = key:match("^(%a+):(%d+)$")
      ns.CooldownBar.RemoveCustom(kind, tonumber(id))
    end,
  })
  builder.FinishPage()

  builder.AddPage("CT_PAGE_AURAS")
  builder.AddSection("CT_SECTION_AURAS")
  builder.AddToggles({
    boolToggle("CT_AB_BUFFS", "abShowBuffs"),
    boolToggle("CT_AB_DEBUFFS", "abShowDebuffs"),
    boolToggle("CT_AB_MISSING", "abShowMissing", function(db) return db.abShowBuffs end),
  })
  builder.AddSlider({
    label = "CT_AB_ICON_SIZE", setting = "abIconSize",
    min = BAR_ICON_MIN, max = BAR_ICON_MAX, step = BAR_ICON_STEP,
    get = function(db) return db.abIconSize end,
    set = function(value) ns.SetDeferred("abIconSize", value) end,
    format = function(value) return value .. " px" end,
  })
  builder.AddSlider({
    label = "CT_AB_SPACING", setting = "abSpacing",
    min = 0, max = BAR_SPACING_MAX, step = 1,
    get = function(db) return db.abSpacing end,
    set = function(value) ns.SetDeferred("abSpacing", value) end,
    format = function(value) return value .. " px" end,
  })
  builder.AddChooser({ label = "CT_AB_GROW", setting = "abGrow", choices = directions })
  builder.FinishPage()

  builder.AddPage("CT_PAGE_SOUNDS")
  builder.AddSection("CT_SECTION_SOUNDS")
  builder.AddToggles({ boolToggle("CT_SOUNDS_MUTE", "asMute") })
  local channels = {}
  for _, channel in ipairs(ns.AuraSounds.CHANNELS) do
    channels[#channels + 1] = { value = channel, name = Builder.Localized("CT_SOUNDS_CHANNEL_" .. channel:upper()) }
  end
  builder.AddChooser({ label = "CT_SOUNDS_CHANNEL", setting = "asChannel", choices = channels })
  builder.AddSection("CT_SECTION_SOUNDS_AURA")
  builder.AddDropdown({
    label = "CT_SOUNDS_AURA", enabled = function() return currentAura() ~= nil end,
    choices = function()
      local choices = {}
      for _, aura in ipairs(ns.AuraSounds.Targets()) do choices[#choices + 1] = { key = aura.key, name = auraName(aura) } end
      return choices
    end,
    get = function() return currentAura() and currentAura().key end,
    nameOf = function(key)
      for _, aura in ipairs(ns.AuraSounds.Targets()) do
        if aura.key == key then return auraName(aura) end
      end
      return L.CT_SOUNDS_AURA_NONE
    end,
    set = function(key)
      selectedAura = key
      builder.Refresh(ns.db)
    end,
  })
  soundDropdown("CT_SOUNDS_GAINED", "gained")
  soundDropdown("CT_SOUNDS_FADED", "faded")
  soundDropdown("CT_SOUNDS_STACKS", "stack")
  builder.AddSlider({
    label = "CT_SOUNDS_STACK_COUNT", enabled = function() return currentAura() ~= nil end,
    min = ns.AuraSounds.STACKS_MIN, max = ns.AuraSounds.STACKS_MAX, step = 1,
    get = function()
      local aura = currentAura()
      return aura and ns.AuraSounds.Config(aura.key).stacks or ns.AuraSounds.STACKS_DEFAULT
    end,
    set = function(value) ns.AuraSounds.Set(currentAura().key, "stacks", value) end,
    format = function(value) return tostring(value) end,
  })
  builder.AddTextInput({
    label = "CT_SOUNDS_ADD", get = function() return "" end,
    set = function(text)
      if text ~= "" and not ns.AuraSounds.AddCustom(text) then ns.Print(L.CT_SOUNDS_ADD_INVALID:format(text)) end
    end,
  })
  builder.AddDropdown({
    label = "CT_SOUNDS_REMOVE",
    choices = function()
      local choices = {}
      for _, id in ipairs(ns.db.asCustom) do
        choices[#choices + 1] = { key = id, name = (C_Spell.GetSpellName(id) or "?") .. " (" .. id .. ")" }
      end
      return choices
    end,
    get = function() return nil end,
    nameOf = function() return L.CT_BAR_REMOVE_PICK end,
    set = function(id) ns.AuraSounds.RemoveCustom(id) end,
  })
  builder.FinishPage()

  if hosted then
    target.FinishSubPages()
    target.FinishPage()
  else
    target.AddFooterButton("CT_EDIT_MODE", editMode):SetPrimary(true)
  end
end
