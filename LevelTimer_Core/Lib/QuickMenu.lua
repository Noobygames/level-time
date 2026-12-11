-- Schnellmenü einer Anzeige (LT-627): Rechtsklick auf das Fenster zeigt die wichtigsten Schalter direkt am Fenster, dazu
-- "Fenster ausblenden" (mit Hinweis, wo es zurückkommt) und "Alle Einstellungen". Eigenes leichtes Menü aus Buttons statt
-- UIDropDownMenu/MenuUtil (in den Clients verschieden), wie Lib/Dropdown.lua; es gibt genau ein Menü.
--   Frames.Register({ ..., quickMenu = function() return { item, ... } end })   -- Einträge beim Öffnen gebaut
--   item = { label = Locale-Key (Tooltip aus <label>_TIP), setting = Schlüssel eines Schalters in ns.db }
--        | { label, run = function() end }   -- Aktion, schließt das Menü
-- Schalter lassen das Menü offen (mehrere nacheinander); Schließen: Klick daneben, Esc oder eine Aktion.
LevelTimerCore.Define("QuickMenu", function(_, ns)
  local Theme = ns.Theme
  local Widgets = ns.Widgets

  local QuickMenu = {}
  ns.QuickMenu = QuickMenu

  local STRATA = "FULLSCREEN_DIALOG"
  local LEVEL = 30
  local ROW_HEIGHT = 20
  local PADDING = 6
  local CHECK_SIZE = 14
  local TEXT_GAP = 6
  local MIN_WIDTH = 140
  local DIVIDER_GAP = 4
  local DIVIDER_HEIGHT = 1
  local CHECK_TEXTURE = "Interface\\Buttons\\UI-CheckBox-Check"
  local HOVER_ALPHA = 0.25

  local menu, catcher, divider
  local rows = {}
  local current  -- laufende Anzeige (reg) und ihre Einträge
  local entries = {}

  function QuickMenu.IsOpen() return menu ~= nil and menu:IsShown() end

  function QuickMenu.Close()
    if not menu then return end
    menu:Hide()
    catcher:Hide()
    current = nil
  end

  -- Einträge der Anzeige plus feste Fußzeilen (Ausblenden, Einstellungen)
  local function buildEntries(reg)
    local L = ns.L
    local list = {}
    for _, item in ipairs(reg.quickMenu()) do table.insert(list, item) end
    if reg.hide then
      table.insert(list, { label = "QUICKMENU_HIDE", footer = true, run = function()
        reg.hide()
        ns.Print(string.format(L.QUICKMENU_HIDDEN, L[reg.label], L[reg.settingsPage]))
      end })
    end
    if reg.settingsPage and ns.ToggleOptionsPage then
      table.insert(list, { label = "QUICKMENU_SETTINGS", footer = true, run = function()
        ns.ToggleOptionsPage(reg.settingsPage)
      end })
    end
    return list
  end

  -- Schalter je Schlachtfeld (Lib/BattlegroundSettings.lua) zeigen und ändern den Wert des aktuellen Schlachtfelds
  local function settingValue(key)
    local settings = ns.BattlegroundSettings
    if settings and settings.IsOverridable(key) then return settings.Get(key) end
    return ns.db[key]
  end

  local function setSetting(key, value)
    local settings = ns.BattlegroundSettings
    if settings and settings.IsOverridable(key) then settings.SetEffective(key, value) else ns.Set(key, value) end
  end

  local function paint()
    local L = ns.L
    local width = MIN_WIDTH
    for index, item in ipairs(entries) do
      local row = rows[index]
      row.item = item
      Widgets.SetTextIfChanged(row.label, L[item.label])
      row.check:SetShown(item.setting ~= nil and settingValue(item.setting) == true)
      row.box:SetShown(item.setting ~= nil)
      width = math.max(width, (row.label:GetStringWidth() or 0) + CHECK_SIZE + TEXT_GAP + 3 * PADDING)
    end
    local y = PADDING
    divider:Hide()
    for index, item in ipairs(entries) do
      local row = rows[index]
      if item.footer and index > 1 and not entries[index - 1].footer then
        -- Trenner (Theme "divider") mit gleichem Abstand davor und danach, setzt die festen Fußzeilen ab
        y = y + DIVIDER_GAP
        divider:ClearAllPoints()
        divider:SetPoint("TOPLEFT", menu, "TOPLEFT", PADDING, -y)
        divider:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -PADDING, -y)
        divider:Show()
        y = y + DIVIDER_HEIGHT + DIVIDER_GAP
      end
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", menu, "TOPLEFT", PADDING, -y)
      row:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -PADDING, -y)
      row:Show()
      y = y + ROW_HEIGHT
    end
    for index = #entries + 1, #rows do rows[index]:Hide() end
    menu:SetSize(width, y + PADDING)
  end

  local function onRowClick(row)
    local item = row.item
    if item.setting then
      setSetting(item.setting, not settingValue(item.setting))
      paint()
    else
      QuickMenu.Close()
      item.run()
    end
  end

  local function newRow()
    local row = CreateFrame("Button", nil, menu)
    row:SetHeight(ROW_HEIGHT)
    row.highlight = row:CreateTexture(nil, "BACKGROUND")
    row.highlight:SetAllPoints(row)
    local accent = Theme.COLORS.accent
    row.highlight:SetColorTexture(accent[1], accent[2], accent[3], HOVER_ALPHA)
    row.highlight:Hide()
    row.box = row:CreateTexture(nil, "ARTWORK")
    row.box:SetSize(CHECK_SIZE, CHECK_SIZE)
    row.box:SetPoint("LEFT", row, "LEFT", 2, 0)
    row.box:SetColorTexture(Theme.RGB("surface"))
    row.check = row:CreateTexture(nil, "OVERLAY")
    row.check:SetSize(CHECK_SIZE, CHECK_SIZE)
    row.check:SetPoint("CENTER", row.box, "CENTER")
    row.check:SetTexture(CHECK_TEXTURE)
    row.label = row:CreateFontString(nil, "OVERLAY", Theme.Font("body"))
    row.label:SetPoint("LEFT", row, "LEFT", CHECK_SIZE + TEXT_GAP + 2, 0)
    row:SetScript("OnClick", onRowClick)
    row:HookScript("OnEnter", function() row.highlight:Show() end)
    row:HookScript("OnLeave", function() row.highlight:Hide() end)
    Widgets.AttachTooltip(row, function() return ns.L[row.item.label] end, function() return ns.L[row.item.label .. "_TIP"] end)
    return row
  end

  local function create()
    catcher = CreateFrame("Frame", nil, UIParent)
    catcher:SetAllPoints(UIParent)
    catcher:SetFrameStrata(STRATA)
    catcher:SetFrameLevel(LEVEL - 1)
    catcher:EnableMouse(true)
    catcher:SetScript("OnMouseDown", QuickMenu.Close)
    catcher:Hide()
    menu = CreateFrame("Frame", ns.GlobalName("QuickMenu"), UIParent, "BackdropTemplate")
    menu:SetFrameStrata(STRATA)
    menu:SetFrameLevel(LEVEL)
    menu:SetClampedToScreen(true)
    menu:EnableMouse(true)
    Theme.RegisterPanel(menu, 1)
    divider = menu:CreateTexture(nil, "ARTWORK")
    divider:SetHeight(DIVIDER_HEIGHT)
    divider:SetColorTexture(Theme.RGB("divider"))
    menu:Hide()
    table.insert(UISpecialFrames, ns.GlobalName("QuickMenu"))  -- Esc schließt
    menu:HookScript("OnHide", function() catcher:Hide() end)
    ns.RegisterApply(function() if QuickMenu.IsOpen() then paint() end end)
  end

  -- Öffnet das Menü der Anzeige reg am Mauszeiger; ein zweiter Aufruf für dieselbe Anzeige schließt es
  function QuickMenu.Toggle(reg)
    if not menu then create() end
    if QuickMenu.IsOpen() and current == reg then
      QuickMenu.Close()
      return
    end
    current = reg
    entries = buildEntries(reg)
    for index = #rows + 1, #entries do rows[index] = newRow() end
    paint()
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    menu:SetScale(1)
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale, y / scale)
    catcher:Show()
    menu:Show()
  end

  -- Einträge für Prüfungen: { { label, text, checked, footer } }
  function QuickMenu.State()
    local list = {}
    for index, item in ipairs(entries) do
      table.insert(list, { label = item.label, text = rows[index].label._text, checked = rows[index].check:IsShown(),
        footer = item.footer or false, row = rows[index] })
    end
    return { open = QuickMenu.IsOpen(), entries = list, catcher = catcher, divider = divider }
  end
end)
