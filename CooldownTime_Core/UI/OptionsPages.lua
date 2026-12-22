-- Seiten der Einstellungen von Cooldown Time (Alarme, Alarm-Editor, Abklingzeiten, Auren, Töne), einmal definiert für beide Fenster:
-- das eigene (UI/Options.lua) und den Reiter "Cooldown Time" in den Einstellungen von Level Time (dessen Datei
-- UI/Options/CooldownTime.lua ruft Build). Ein Abschnitt Alarme mit einem Schalter je Alarm der Klasse (Ton und
-- Leuchten nur im Alarm-Editor), dann Darstellung, Allgemein, Leisten und Töne. Aufbau, Tooltips und Aktualisierung übernimmt
-- LevelTimer_Core/Lib/OptionsBuilder.lua.
-- Die Alarme hängen von der Klasse des Spielers ab; allein baut das Fenster daher erst beim ersten Öffnen.
CooldownTimeCore.Define("UI/OptionsPages", function(_, ns)
local L = ns.L
local Rules, Effects = ns.AuraRules, ns.AlertEffects
local Builder = ns.OptionsBuilder

local OptionsPages = {}
ns.OptionsPages = OptionsPages
OptionsPages.TAB = ns.CT_OPTS.tab  -- Reiter in Level Time
OptionsPages.FIRST_PAGE = "CT_PAGE_ALERTS"  -- erste Seite: Ziel von /stf und Minimap-Knopf eines Klassen-Addons im Gastgeber

local ICON_SIZE_MIN, ICON_SIZE_MAX, ICON_SIZE_STEP = 32, 128, 4

local BAR_ICON_MIN, BAR_ICON_MAX, BAR_ICON_STEP = 24, 48, 2
local BAR_SPACING_MAX = 16
local CLAIM_NOTE_WIDTH = 420  -- feste Breite, damit der Umbruch (fr/es) die Höhe bestimmt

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
      if file ~= ns.AuraSounds.OFF and not ns.db.asMute then Effects.PlayFile(file) end  -- Probe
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

-- Schalter einer Regel, beschriftet mit ihrem Namen (db.disabled[Regel-Id] = true heißt aus)
local function ruleToggle(rule)
  return {
    label = rule.nameKey, tip = "CT_OPT_ENABLE_TIP",
    get = function(db) return not db.disabled[rule.id] end,
    set = function(checked) ns.SetBatch(function(db) db.disabled[rule.id] = (not checked) or nil end) end,
    reset = { get = function() return ns.db.disabled[rule.id] end,
      set = function(value) ns.db.disabled[rule.id] = value end, default = function() return nil end },
  }
end

-- Bausteine tragen das host von Cooldown Time (Einstellungen, Standardwerte, Setzen): im Fenster von Level Time sind
-- dessen Werte nicht die von Cooldown Time. get/enabled bekommen dort die Datenbank von Level Time und lesen stattdessen die eigene.
local function ownDb(db)
  if db == nil or (ns.hostApi and db == ns.hostApi.db) then return ns.db end
  return db
end

local function bind(definition)
  definition.host = definition.host or Builder.DEFAULT_HOST
  for _, field in ipairs({ "get", "enabled", "visible" }) do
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

-- Feste Vorschau der Seite "Alarme": der gewählte Alarm des Editors in der eingestellten Größe (UI/AlertPreview.lua)
local function alarmPreview()
  local preview, frame
  local function draw()
    if not preview then return end
    preview.title:SetText(L.CT_SECTION_EDITOR_PREVIEW)
    preview.Draw(ns.AlertEditor.Selected())
  end
  builder.SetSidePanel({
    width = ns.AlertPreview.WIDTH,
    build = function(panel) frame, preview = panel, ns.AlertPreview.New(panel) end,
    refresh = draw,
  })
  ns.RegisterApply(function() if frame and frame:IsVisible() then draw() end end)
  return draw
end

-- Einklappbarer Abschnitt, der eingeklappt startet (einmal beim ersten Aktualisieren, wenn die Zeilen stehen); die Kopfzeile
-- zeigt eingeklappt, wie viele Schalter an sind. Der Abschnitt selbst, nicht sein Titel: Shaman Time hat im selben
-- Fenster gleichnamige Abschnitte
local function addCollapsedSection(target, key)
  local section = target.AddSection(key, { collapsible = true })
  local done = false
  target.OnRefresh(function()
    if done then return end
    done = true
    if section then target.SetCollapsed(section, true) end
  end)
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
    Refresh = function() target.Refresh(ns.hostApi and ns.hostApi.db or ns.db) end,
    AddCollapsedSection = function(key) addCollapsedSection(target, key) end,
  }, { __index = target })
  if hosted then target.AddPage(OptionsPages.TAB) end
  -- Position von Alarmen und Leiste ändern (Lib/EditMode.lua): allein als Fußknopf des Fensters, gehostet auf der ersten Seite
  local function editMode()
    target.panel:Hide()  -- Platz für die Anzeigen
    ns.EditMode.Enter()
  end
  builder.AddPage(OptionsPages.FIRST_PAGE)
  local drawAlarm = alarmPreview()
  if hosted then target.AddButton("CT_EDIT_MODE", editMode) end
  -- Hinweiszeile am Seitenanfang (Text aus Schlüssel oder Funktion, folgt der Sprache)
  local function addNote(text)
    local note = target.Page():CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    note:SetJustifyH("LEFT")
    note:SetWidth(CLAIM_NOTE_WIDTH)
    note:SetText(text())
    target.AddRow(note, math.max(note:GetStringHeight() or 0, 1) + ns.Widgets.GROUP_GAP)
    target.OnRefresh(function() note:SetText(text()) end)
  end
  if ns.CT_OPTS.intro then addNote(function() return L[ns.CT_OPTS.intro] end) end  -- was das Klassen-Addon tut
  local claimedBy = ns.ClassSets.ClaimedBy()
  if claimedBy then  -- Klasse gehört einem Klassen-Addon (Core/ClassSets.lua)
    addNote(function() return L.CT_CLASS_CLAIMED:format(claimedBy) end)
  end
  -- Alle Alarme der Klasse bauen; nicht verfügbare (Talent noch nicht gelernt) blendet visible aus, bis sie gelernt sind
  builder.AddSection("CT_SECTION_ALERTS")
  local toggles = {}
  for _, rule in ipairs(Rules.ForPlayer()) do
    local toggle = ruleToggle(rule)
    toggle.visible = function() return Rules.Available(rule) end
    toggles[#toggles + 1] = toggle
  end
  builder.AddToggles(toggles)

  builder.AddSection("CT_SECTION_DISPLAY")
  builder.AddToggles({ { label = "CT_ACTION_GLOW", setting = "actionGlow",
    get = function(db) return db.actionGlow end, set = function(checked) ns.Set("actionGlow", checked) end } })
  builder.AddSlider({
    label = "CT_ICON_SIZE", setting = "iconSize",
    min = ICON_SIZE_MIN, max = ICON_SIZE_MAX, step = ICON_SIZE_STEP,
    get = function(db) return db.iconSize end,
    set = function(value) ns.SetDeferred("iconSize", value) drawAlarm() end,
    format = function(value) return value .. " px" end,
  })
  builder.AddPreviewButton(ns.PREVIEW_KEY, {
    start = function()
      ns.AuraAlerts.Preview(true, ns.AuraAlerts.PREVIEW_SECONDS)
      Effects.PlaySound()
    end,
    stop = function() ns.AuraAlerts.Preview(false) end,
    active = function() return ns.AuraAlerts.IsPreviewing() end,
  })

  builder.AddSection("SECTION_GENERAL")
  if not ns.hostApi then  -- gehostet gilt die Sprache des Gastgebers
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
  ns.BarPreview.Build(builder, ns.BarPreview.COOLDOWNS)
  builder.AddSection("CT_SECTION_BAR")
  builder.AddToggles({
    boolToggle("CT_BAR_SHOW", "cdBarShow"),
    boolToggle("CT_BAR_ONLY_ACTIVE", "cdOnlyActive", function(db) return db.cdBarShow end),
    boolToggle("CT_BAR_READY_GLOW", "cdReadyGlow", function(db) return db.cdBarShow end),
    boolToggle("CT_BAR_SORT", "cdSortByRemaining", function(db) return db.cdBarShow end),
    boolToggle("CT_BAR_TRINKETS", "cdTrinkets", function(db) return db.cdBarShow end),
    boolToggle("CT_PREP_SHOW", "cdPrepShow"),
    boolToggle("CT_PREP_REMIND", "cdPrepRemind"),
  })
  builder.AddSlider({
    label = "CT_BAR_ICON_SIZE", setting = "cdIconSize",
    min = BAR_ICON_MIN, max = BAR_ICON_MAX, step = BAR_ICON_STEP,
    get = function(db) return db.cdIconSize end,
    set = function(value) ns.SetDeferred("cdIconSize", value) ns.BarPreview.RefreshAll() end,
    format = function(value) return value .. " px" end,
  })
  builder.AddSlider({
    label = "CT_BAR_SPACING", setting = "cdSpacing",
    min = 0, max = BAR_SPACING_MAX, step = 1,
    get = function(db) return db.cdSpacing end,
    set = function(value) ns.SetDeferred("cdSpacing", value) ns.BarPreview.RefreshAll() end,
    format = function(value) return value .. " px" end,
  })
  local directions = {}
  for _, direction in ipairs({ "right", "left", "up", "down" }) do
    directions[#directions + 1] = { value = direction, name = Builder.Localized("CT_GROW_" .. direction:upper()) }
  end
  builder.AddChooser({ label = "CT_BAR_GROW", setting = "cdGrow", choices = directions })
  builder.AddCollapsedSection("CT_SECTION_WHEN_COOLDOWNS")
  ns.ConditionOptions.Add(builder, ns.ConditionOptions.Fixed("bar:cooldowns"), function(db) return db.cdBarShow end)

  -- Zauberbuch: Voreinstellungen der Klasse (an) und weitere Zauber mit Abklingzeit zum Dazuwählen
  local presets = {}
  local function addSwitch(row, spellId, visible)
    presets[#presets + 1] = {
      label = "CT_BAR_PRESET", tip = "CT_BAR_PRESET_TIP", enabled = function(db) return db.cdBarShow end, visible = visible,
      text = function()
        local id = spellId()
        local icon = C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id)
        return (icon and ("|T" .. icon .. ":14|t ") or "") .. tostring(C_Spell.GetSpellName(id) or id)
      end,
      get = function() return ns.CooldownSpells.IsTracked(row) end,
      set = function(checked) ns.CooldownSpells.SetTracked(row, checked) end,
    }
  end
  for _, row in ipairs(ns.CooldownSpells.AllPresets()) do addSwitch(row, row.spellId, row.offered) end
  -- shortcut: weitere Zauberbuch-Zauber (keine Voreinstellung), die erst nach dem Bau gelernt werden, bekommen ihren
  -- Schalter erst nach /reload; Aufwertung: Auswahlliste, die beim Öffnen liest
  for _, row in ipairs(ns.CooldownSpells.PickerList()) do
    if not row.preset then addSwitch(row, function() return row.spellId end) end
  end
  if #presets > 0 then
    builder.AddSection("CT_SECTION_PRESETS")
    builder.AddToggles(presets)
    -- Zusammenfassen: Zauber mit gemeinsamer Abklingzeit als ein Symbol (erstes gelerntes Mitglied zeigt Symbol und Zeit)
    builder.AddCollapsedSection("CT_SECTION_GROUPS")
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
  builder.AddCollapsedSection("CT_SECTION_CUSTOM")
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
    set = function(value) ns.SetDeferred("abIconSize", value) ns.BarPreview.RefreshAll() end,
    format = function(value) return value .. " px" end,
  })
  builder.AddSlider({
    label = "CT_AB_SPACING", setting = "abSpacing",
    min = 0, max = BAR_SPACING_MAX, step = 1,
    get = function(db) return db.abSpacing end,
    set = function(value) ns.SetDeferred("abSpacing", value) ns.BarPreview.RefreshAll() end,
    format = function(value) return value .. " px" end,
  })
  builder.AddChooser({ label = "CT_AB_GROW", setting = "abGrow", choices = directions })
  builder.AddCollapsedSection("CT_SECTION_WHEN_AURAS")
  ns.ConditionOptions.Add(builder, ns.ConditionOptions.Fixed("bar:auras"))

  -- Stapel-Auren (Assist/StackAuras.lua): Thema, Stil und Anordnung je Aura, Änderung im Kampf greift nach Kampfende;
  -- rechts daneben die feste Vorschau: oben die Leiste (UI/BarPreview.lua), darunter die animierten Stapel (UI/StackAuraPreview.lua)
  local stackRules = ns.StackAuras.Rules()
  ns.StackAuraPreview.Build(builder, stackRules, ns.BarPreview.AURAS)
  if #stackRules > 0 then
    builder.AddSection("CT_SECTION_STACKAURAS")
    builder.AddToggles({ boolToggle("CT_SA_ENABLE", "saEnabled"),
      boolToggle("CT_SA_PULSE_ENDLESS", "saPulseEndless", function(db) return db.saEnabled end) })
    -- hasKey(rule, key): optional, blendet Einträge aus (Anordnungen, die der gewählte Stil nicht hat)
    local function styleDropdown(rule, label, setName, keys, prefix, current, hasKey)
      builder.AddDropdown({
        label = label,
        enabled = function(db) return db.saEnabled end,
        choices = function()
          local choices = {}
          for _, key in ipairs(keys) do
            if not hasKey or hasKey(rule, key) then choices[#choices + 1] = { key = key } end
          end
          return choices
        end,
        get = function() return current(rule) end,
        nameOf = function(key) return L[prefix .. key:upper()] end,
        set = function(key)
          ns.SetBatch(function(db) db[setName][rule.id] = key end)
          ns.StackAuraPreview.Refresh()
        end,
      })
    end
    local themeKeys = {}
    for i, theme in ipairs(ns.AuraSprites.THEMES) do themeKeys[i] = theme.key end
    local layoutKeys = ns.AuraSprites.SHAPES
    -- Stil 1..5 der gerade gewählten Schadensart (Namen je Art: CT_SA_STYLE_<ART><Nr>)
    local function styleNameDropdown(rule)
      builder.AddDropdown({
        label = "CT_SA_STYLE",
        enabled = function(db) return db.saEnabled end,
        choices = function()
          local choices = {}
          for i = 1, ns.AuraSprites.StyleCount(ns.StackAuras.Theme(rule)) do choices[i] = { key = i } end
          return choices
        end,
        get = function() return ns.StackAuras.Style(rule) end,
        nameOf = function(key) return L["CT_SA_STYLE_" .. ns.StackAuras.Theme(rule):upper() .. key] end,
        set = function(key)
          ns.SetBatch(function(db) db.saStyle[rule.id] = key end)
          ns.StackAuraPreview.Refresh()
        end,
      })
    end
    for _, rule in ipairs(stackRules) do
      builder.AddSection(rule.nameKey)
      styleDropdown(rule, "CT_SA_THEME", "saTheme", themeKeys, "CT_SA_THEME_", ns.StackAuras.Theme)
      styleNameDropdown(rule)
      styleDropdown(rule, "CT_SA_LAYOUT", "saLayout", layoutKeys, "CT_SA_LAYOUT_", ns.StackAuras.Layout,
        function(r, shape) return ns.AuraSprites.HasShape(ns.StackAuras.Theme(r), ns.StackAuras.Style(r), shape) end)
      ns.ConditionOptions.Add(builder, ns.ConditionOptions.Fixed("stack:" .. rule.id), function(db) return db.saEnabled end)
    end
  end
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
end)
