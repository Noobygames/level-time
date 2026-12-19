-- Gemeinsame UI-Bausteine, damit alle Fenster gleich aussehen und sich gleich verhalten.
LevelTimerCore.Define("Widgets", function(addonName, ns)

  local Widgets = {}
  ns.Widgets = Widgets

  -- Eigenes Addon-Icon (Media/Icon.tga, erzeugt mit "make artwork"); auch als IconTexture in der .toc
  Widgets.ICON = "Interface\\AddOns\\" .. addonName .. "\\Media\\Icon"

  -- Symbol eines Zaubers (C_Spell.GetSpellTexture, ältere Clients GetSpellTexture); nil ohne Treffer oder bei geheimer ID
  function Widgets.SpellTexture(spellID)
    if not spellID or ns.IsSecret(spellID) then return nil end
    local texture = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spellID)
    if not texture and GetSpellTexture then texture = GetSpellTexture(spellID) end
    return texture
  end

  -- Client-Symbol auf eine Textur setzen: source = Atlasname, Pfad (Interface\Icons\...) oder Zauber-ID (Zahl: dessen
  -- Symbol aus den Spieldaten, existiert sicher in jedem Client, der den Zauber kennt); size 16/20/24.
  -- Unbekannter Atlas oder Zauber oder leere Quelle: Textur versteckt, false zurück (Fallback ohne Icon).
  -- Ein Icon steht nie allein: immer neben Text oder mit Tooltip.
  function Widgets.SetIcon(texture, source, size)
    if type(source) == "number" then source = Widgets.SpellTexture(source) end
    if type(source) == "number" then  -- Datei-ID aus GetSpellTexture
      texture:SetTexture(source)
      if size then texture:SetSize(size, size) end
      texture:Show()
      return true
    end
    local ok = type(source) == "string" and source ~= ""
    if ok and not source:find("[\\/]") then
      ok = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(source) and true or false
      if ok then texture:SetAtlas(source) end
    elseif ok then
      texture:SetTexture(source)
    end
    if size then texture:SetSize(size, size) end
    texture:SetShown(ok)
    return ok
  end

  -- Klassensymbol (Blizzards Klassen-Textur mit CLASS_ICON_TCOORDS, in allen Clients) auf eine Textur setzen.
  -- Unbekannte Klasse: Textur versteckt, false zurück.
  Widgets.CLASS_ICONS = "Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES"
  function Widgets.SetClassIcon(texture, class, size)
    local coords = CLASS_ICON_TCOORDS and class and CLASS_ICON_TCOORDS[class]
    if coords then
      texture:SetTexture(Widgets.CLASS_ICONS)
      texture:SetTexCoord(unpack(coords))
    end
    if size then texture:SetSize(size, size) end
    texture:SetShown(coords ~= nil)
    return coords ~= nil
  end

  -- Rangzahl eines Zaubers als Text aus C_Spell.GetSpellSubtext (Era, Retail, Forever laut SpellDocumentation; ältere
  -- Clients GetSpellSubtext), in Classic "Rang 3". Retail-Untertexte ("Volksfähigkeit", "Passiv") haben keine Zahl: nil.
  function Widgets.SpellRank(spellID)
    local getSubtext = C_Spell and C_Spell.GetSpellSubtext or GetSpellSubtext
    if type(getSubtext) ~= "function" then return nil end
    local ok, subtext = pcall(getSubtext, spellID)
    if not ok or ns.IsSecret(subtext) or type(subtext) ~= "string" then return nil end
    return (subtext:match("%d+"))
  end

  -- Kurznamen für Farben aus Theme.lua (dieselben Tabellen, folgen also dem gewählten Preset)
  local Theme = ns.Theme
  Widgets.COLORS = {
    background = Theme.COLORS.background,
    border = Theme.COLORS.border,
    highlight = Theme.COLORS.accent,
    muted = Theme.COLORS.muted,  -- Hinweise: lesbar, aber leiser als normaler Text
  }

  local SLIDER_BACKDROP = {
    bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
    edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
    tile = true, tileSize = 8, edgeSize = 8,
    insets = { left = 3, right = 3, top = 6, bottom = 6 },
  }

  -- Abstände und Höhen nach docs/clickdummy/DESIGN.md (Raster 4 / 8 / 12 / 16 / 24): eine Quelle für alle Fenster,
  -- statt eigener Kopien je Datei
  Widgets.WINDOW_PAD_X = 16         -- Fenster-Padding links und rechts
  Widgets.WINDOW_PAD_Y = 12         -- Fenster-Padding oben und unten
  Widgets.HEADER_HEIGHT = 40        -- Fensterkopf (CreateWindowHeader)
  Widgets.HEADER_GAP = 8            -- Abstand zwischen Titel, Aktionen und Schließen-Knopf im Fensterkopf
  Widgets.CARD_PADDING = 12         -- Karten rundum
  Widgets.ICON_TEXT_GAP = 12        -- Symbol zu Text
  Widgets.LINE_GAP = 4              -- zwischen Textzeilen
  Widgets.GROUP_GAP = 8             -- in einer Gruppe
  Widgets.SECTION_GAP = 16          -- zwischen Gruppen
  Widgets.ROW_COMPACT = 28          -- kompakte Controls und Zeilen
  Widgets.ROW_LIST = 32             -- Listenzeile und Standard-Control
  Widgets.CLOSE_BUTTON_SIZE = 24

  local INACTIVE_TAB_COLOR = Theme.COLORS.inactive
  local TAB_PADDING = 8
  local SECTION_HEADER_HEIGHT = 16                  -- Schrift 12
  Widgets.SECTION_HEADER_LARGE_HEIGHT = Widgets.ROW_LIST  -- Schrift "heading" (Einstellungsfenster: eine Zeile)
  local CLOSE_BUTTON_SIZE = Widgets.CLOSE_BUTTON_SIZE
  local SCROLLBAR_WIDTH = 8
  local SCROLLBAR_THUMB_HEIGHT = 30
  local WHITE_TEXTURE = Theme.WHITE_TEXTURE
  Widgets.WHITE_TEXTURE = WHITE_TEXTURE  -- einfarbige Fläche für Hintergründe und Balken

  Widgets.CHECKBOX_SIZE = Widgets.ROW_COMPACT
  Widgets.CHECKBOX_LABEL_GAP = Widgets.GROUP_GAP  -- Abstand Kästchen zu Beschriftung (UI/Options rechnet damit)
  Widgets.SLIDER_MAX_WIDTH = 280  -- breiter wird ein Regler im Einstellungsfenster nicht (Blizzard: 250 plus Wert)
  local SLIDER_HEIGHT = 16
  local SLIDER_LABEL_HEIGHT = 16

  -- Verschiebbares Fenster im Addon-Stil (Ziehen muss der Aufrufer per OnDragStart regeln)
  -- Text nur setzen, wenn er sich geändert hat (Anzeigen, die mehrmals pro Sekunde aktualisieren); true = geändert,
  -- dann z.B. Breite neu messen. Nur für FontStrings, deren Text ausschließlich hierüber gesetzt wird, sonst stimmt der
  -- gemerkte Text nicht mehr. Gemerkt in einer schwachen Tabelle (nicht am Frame, Blizzard-Frames bleiben unberührt).
  local shownTexts = setmetatable({}, { __mode = "k" })
  function Widgets.SetTextIfChanged(fontString, text)
    if shownTexts[fontString] == text then return false end
    shownTexts[fontString] = text
    fontString:SetText(text)
    return true
  end

  -- Nach einem SetText an SetTextIfChanged vorbei (z.B. Breite messen): der nächste SetTextIfChanged setzt sicher
  function Widgets.ForgetText(fontString)
    shownTexts[fontString] = nil
  end

  -- neutral = true: immer der neutrale Look (Theme.NEUTRAL) statt des Presets, für Bedienfenster
  function Widgets.CreatePanel(name, backgroundAlpha, neutral)
    local panel = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    Theme.RegisterPanel(panel, backgroundAlpha, neutral)  -- Grund und Rand im Stil des Themes, auch nach einem Wechsel
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:SetClampedToScreen(true)
    panel:RegisterForDrag("LeftButton")
    return panel
  end

  -- Skaliert einen Frame und hält dabei seine linke obere Ecke auf dem Bildschirm fest.
  -- Ankerabstände werden in der Skalierung des Frames gemessen und müssen umgerechnet werden.
  function Widgets.SetScaleKeepingTopLeft(frame, scale)
    local oldScale = frame:GetScale()
    local left, top = frame:GetLeft(), frame:GetTop()
    frame:SetScale(scale)
    if left and top then
      frame:ClearAllPoints()
      frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * oldScale / scale, top * oldScale / scale)
    end
  end

  -- Feste Deckkraft eines Fensters im Stil des Themes (z.B. Zusammenfassung ohne Chroma-Grund)
  function Widgets.SetDefaultBackground(panel, alpha)
    Theme.RegisterPanel(panel, alpha)
  end

  -- Tooltip bei Mauskontakt. title() und text() liefern die Texte in der aktuellen Sprache;
  -- liefert text() nil, erscheint kein Tooltip; ohne text nur der Titel. HookScript, damit vorhandene Handler bleiben.
  function Widgets.AttachTooltip(frame, title, text)
    frame:HookScript("OnEnter", function(self)
      local body = text and text()
      if text and not body then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(title(), unpack(Widgets.COLORS.highlight))
      if body then GameTooltip:AddLine(body, 1, 1, 1, true) end  -- true = umbrechen
      GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
  end

  -- Tooltip mit dem vollen Text abgeschnittener Texte (FontString:IsTruncated, SimpleFontStringAPI in allen Zweigen):
  -- beim Überfahren von frame alle übergebenen Texte, die gerade abgeschnitten sind; sonst kein Tooltip
  function Widgets.AttachTruncatedTooltip(frame, ...)
    local fontStrings = { ... }
    frame:HookScript("OnEnter", function(self)
      local shown = false
      for _, fontString in ipairs(fontStrings) do
        if fontString:IsShown() and fontString:IsTruncated() then
          if not shown then GameTooltip:SetOwner(self, "ANCHOR_RIGHT") end
          GameTooltip:AddLine(fontString:GetText(), 1, 1, 1, true)
          shown = true
        end
      end
      if shown then GameTooltip:Show() end
    end)
    frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
  end

  -- Breite des breitesten Textes (ungekürzt gemessen) für Spalten nach Inhalt statt fester Breite bei lokalisiertem Text
  function Widgets.WidestText(fontStrings)
    local widest = 0
    for _, fontString in ipairs(fontStrings) do
      if fontString:IsShown() and (fontString:GetText() or "") ~= "" then
        fontString:SetWidth(0)
        widest = math.max(widest, fontString:GetStringWidth() or 0)
      end
    end
    return math.ceil(widest)
  end

  -- Links (Gegenstände, Zauber) in den Texten eines Frames: Tooltip beim Überfahren, Shift-Klick wie überall (Frame:SetHyperlinksEnabled,
  -- SimpleFrameAPI in allen Zweigen). onLeave(frame) optional statt Tooltip ausblenden.
  function Widgets.EnableItemLinks(frame, onLeave)
    if not frame.SetHyperlinksEnabled then return end
    frame:SetHyperlinksEnabled(true)
    frame:SetScript("OnHyperlinkEnter", function(self, link)
      GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
      GameTooltip:SetHyperlink(link)
      GameTooltip:Show()
    end)
    frame:SetScript("OnHyperlinkLeave", onLeave or function() GameTooltip:Hide() end)
    frame:SetScript("OnHyperlinkClick", function(_, link, text, button)
      -- Selbst gebaute Zauber-Links (Format.Highlight) haben nicht die Form des Clients: für den Chat dessen Link nehmen
      local spellID = link:match("^spell:(%d+)")
      local chatLink = text
      if spellID then chatLink = C_Spell and C_Spell.GetSpellLink and C_Spell.GetSpellLink(tonumber(spellID)) end
      if chatLink and HandleModifiedItemClick and HandleModifiedItemClick(chatLink) then return end
      if SetItemRef then SetItemRef(link, text, button) end
    end)
  end

  -- Checkbox mit eigenem Label, da die Template-Textfelder je nach Client anders heißen
  function Widgets.CreateCheckbox(parent, onToggle)
    local checkbox = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    checkbox:SetSize(Widgets.CHECKBOX_SIZE, Widgets.CHECKBOX_SIZE)
    checkbox.label = checkbox:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    checkbox.label:SetPoint("LEFT", checkbox, "RIGHT", Widgets.CHECKBOX_LABEL_GAP, 0)
    checkbox:SetScript("OnClick", function(self)
      onToggle(self:GetChecked() and true or false)
    end)
    return checkbox
  end

  -- Slider mit Label (links) und Wertanzeige (rechts). Selbst gebaut, weil
  -- OptionsSliderTemplate nicht in allen Clients existiert.
  -- Rückgabe ist ein Container; Breite bestimmt der Aufrufer über seine Anker.
  function Widgets.CreateSlider(parent, minValue, maxValue, step, onChange)
    local container = CreateFrame("Frame", nil, parent)
    container:SetHeight(SLIDER_LABEL_HEIGHT + SLIDER_HEIGHT)

    container.label = container:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    container.label:SetPoint("TOPLEFT")
    container.valueText = container:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    container.valueText:SetPoint("TOPRIGHT")

    local slider = CreateFrame("Slider", nil, container, "BackdropTemplate")
    slider:SetOrientation("HORIZONTAL")
    slider:SetPoint("BOTTOMLEFT")
    slider:SetPoint("BOTTOMRIGHT")
    slider:SetHeight(SLIDER_HEIGHT)
    slider:SetHitRectInsets(0, 0, -6, -6)
    slider:SetBackdrop(SLIDER_BACKDROP)
    slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    slider:SetMinMaxValues(minValue, maxValue)
    slider:SetValueStep(step)
    if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
    container.slider = slider  -- z.B. für einen Tooltip

    local silent = false
    slider:SetScript("OnValueChanged", function(_, value)
      if silent then return end
      onChange(math.floor(value / step + 0.5) * step)
    end)

    -- Wert setzen, ohne onChange auszulösen (für Anzeige-Updates)
    function container:SetValueSilently(value, displayText)
      silent = true
      slider:SetValue(value)
      silent = false
      self.valueText:SetText(displayText or value)
    end

    return container
  end

  -- Reiter mit Text (und Symbol); der aktive hat helle Schrift und eine goldene Marke (UX 216: nicht nur Farbe). Die Marke
  -- liegt unten (Reiterzeile) oder links (Seitenleiste, tab:SetSidebar(width): feste Breite, Text linksbündig).
  -- filled (Einstellungsfenster): zusätzlich eine Fläche je Reiter, unter der Maus heller, aktiv mit Auswahl-Grund.
  -- Ohne filled bleibt der Reiter schlichter Text (kompakte Fenster wie das Hauptfenster).
  local TAB_UNDERLINE_HEIGHT = 2
  local TAB_VERTICAL_PADDING = { filled = 10, plain = 4 }  -- Höhe = Schrifthöhe + dieser Wert
  local TAB_ALPHA = { normal = 0.55, hover = 0.9, active = 1 }
  local TAB_ICON_ALPHA = { normal = 0.64, hover = 0.85, active = 1 }  -- Reiter mit Fläche: nur der aktive Reiter bunt
  local ICON_SIZE = 16
  local ICON_GAP = 4
  local ICON_CROP = { 0.07, 0.93, 0.07, 0.93 }  -- Blizzard-Symbole haben einen eigenen Rand

  function Widgets.CreateTab(parent, fontObject, onClick, filled)
    local tab = CreateFrame("Button", nil, parent)
    local verticalPadding = filled and TAB_VERTICAL_PADDING.filled or TAB_VERTICAL_PADDING.plain
    tab.background = tab:CreateTexture(nil, "BACKGROUND")
    tab.background:SetAllPoints()
    tab.label = tab:CreateFontString(nil, "OVERLAY", fontObject)
    tab.label:SetPoint("CENTER")
    tab.iconTexture, tab.iconShown = false, false  -- erst SetIcon legt die Textur an
    tab.active, tab.hovered, tab.sidebarWidth, tab.naturalWidth = false, false, false, false
    tab:SetScript("OnClick", onClick)
    tab.underline = tab:CreateTexture(nil, "OVERLAY")
    tab.underline:SetHeight(TAB_UNDERLINE_HEIGHT)
    tab.underline:SetPoint("BOTTOMLEFT")
    tab.underline:SetPoint("BOTTOMRIGHT")
    tab.underline:Hide()

    local function paint(self)
      local state = self.active and "active" or (self.hovered and "hover" or "normal")
      local color = self.active and Theme.COLORS.rowSelected or (filled and Theme.NEUTRAL or Theme.COLORS).buttonFace
      self.background:SetColorTexture(color[1], color[2], color[3], filled and TAB_ALPHA[state] or 0)
      local text = self.active and Widgets.COLORS.highlight or (self.hovered and Theme.COLORS.text or INACTIVE_TAB_COLOR)
      self.label:SetTextColor(unpack(text))
      if filled and self.iconShown then  -- ruhig: Symbol der nicht aktiven Reiter entsättigt und gedimmt
        self.iconTexture:SetDesaturated(not self.active)
        self.iconTexture:SetVertexColor(1, 1, 1, TAB_ICON_ALPHA[state])
      end
    end
    tab:HookScript("OnEnter", function(self) self.hovered = true; paint(self) end)
    tab:HookScript("OnLeave", function(self) self.hovered = false; paint(self) end)

    -- Text links neben dem Symbol bzw. mittig; in der Seitenleiste immer linksbündig
    local function placeLabel(self)
      self.label:ClearAllPoints()
      if self.iconShown then
        self.label:SetPoint("LEFT", self.iconTexture, "RIGHT", ICON_GAP, 0)
      elseif self.sidebarWidth then
        self.label:SetPoint("LEFT", TAB_PADDING / 2 + ICON_SIZE + ICON_GAP, 0)
      else
        self.label:SetPoint("CENTER")
      end
    end

    function tab:SetLabel(text)
      self.label:SetText(text)
      local _, fontHeight = self.label:GetFont()
      local iconWidth = (self.iconShown or self.sidebarWidth) and (ICON_SIZE + ICON_GAP) or 0
      local width = self.label:GetStringWidth() + TAB_PADDING + iconWidth
      self.naturalWidth = width  -- ohne feste Seitenleisten-Breite (Sprachwechsel darf schmaler werden)
      self:SetSize(width,  -- Seitenleiste: feste Breite setzt danach SetSidebar (Layout nach dem Sprachwechsel)
        math.max(fontHeight + verticalPadding, self.iconShown and ICON_SIZE + verticalPadding / 2 or 0))
    end

    -- Seitenleiste: feste Breite (width = breitester Eintrag), Text linksbündig, Marke links statt unten
    function tab:SetSidebar(width)
      self.sidebarWidth = width
      self.underline:ClearAllPoints()
      self.underline:SetPoint("TOPLEFT")
      self.underline:SetPoint("BOTTOMLEFT")
      self.underline:SetWidth(TAB_UNDERLINE_HEIGHT + 1)
      placeLabel(self)
      self:SetWidth(math.max(self.naturalWidth or 0, width))
    end

    -- Symbol links vom Text (Widgets.SetIcon; fehlt es im Client, bleibt der Reiter ohne); die Breite folgt beim
    -- nächsten SetLabel
    function tab:SetIcon(source)
      if not source then return end
      self.iconTexture = self.iconTexture or self:CreateTexture(nil, "ARTWORK")
      self.iconShown = Widgets.SetIcon(self.iconTexture, source, ICON_SIZE)
      if not self.iconShown then return end
      self.iconTexture:SetTexCoord(unpack(ICON_CROP))
      self.iconTexture:SetPoint("LEFT", TAB_PADDING / 2, 0)
      placeLabel(self)
      paint(self)
    end

    function tab:SetActive(active)
      self.active = active and true or false
      local r, g, b = unpack(Widgets.COLORS.highlight)
      self.underline:SetColorTexture(r, g, b, 1)
      self.underline:SetShown(self.active)
      paint(self)
    end

    paint(tab)
    return tab
  end

  -- Flacher Button im Addon-Stil: dunkler Grund mit feinem goldenen Rand; bei Mauskontakt heller Rand und
  -- helle Schrift, beim Drücken dunkler. Eigener Text (SetText/GetText/GetTextWidth wie bei Blizzards Button).
  local BUTTON_BACKDROP = {
    bgFile = WHITE_TEXTURE,
    edgeFile = WHITE_TEXTURE,
    edgeSize = 1,
    insets = { left = 1, right = 1, top = 1, bottom = 1 },
  }
  -- Farben aus dem Theme (Tokens werden beim Preset-Wechsel an Ort und Stelle geändert), Deckkraft je Zustand
  local C = Theme.COLORS
  local BUTTON_COLORS = {
    normal = { background = C.buttonFace, alpha = 0.95, border = C.buttonBorder, text = C.accent },
    hover = { background = C.buttonFaceHover, alpha = 0.98, border = C.border, text = C.text },
    pressed = { background = C.buttonFacePressed, alpha = 1, border = C.border, text = C.accent },
    disabled = { background = C.buttonFaceDisabled, alpha = 0.8, border = C.buttonBorderDisabled, text = C.buttonTextDisabled },
  }

  -- Neutrale Variante (Theme.NEUTRAL) für Bedienfenster: Grund und Rand fest, Schrift und Hover-Rand aus dem Akzent
  local N = Theme.NEUTRAL
  local NEUTRAL_BUTTON_COLORS = {
    normal = { background = N.buttonFace, alpha = 1, border = N.buttonBorder, text = C.accent },
    hover = { background = N.buttonFaceHover, alpha = 1, border = C.accent, text = C.text },
    pressed = { background = N.buttonFacePressed, alpha = 1, border = C.accent, text = C.accent },
    disabled = { background = N.buttonFaceDisabled, alpha = 1, border = N.buttonBorderDisabled, text = C.buttonTextDisabled },
  }

  function Widgets.CreateButton(parent, width, height, onClick)
    local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
    button:SetSize(width, height)
    button:SetBackdrop(BUTTON_BACKDROP)
    button.label = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    button.label:SetPoint("CENTER")

    local hovered, pressed = false, false
    local function paint()
      local palette = button.neutral and NEUTRAL_BUTTON_COLORS or BUTTON_COLORS
      local colors = palette.normal
      if button:IsEnabled() == false then
        colors = palette.disabled
      elseif pressed then
        colors = palette.pressed
      elseif hovered then
        colors = palette.hover
      end
      local face, border = colors.background, colors.border
      if button.primary and colors == palette.normal then border = C.gold end
      button:SetBackdropColor(face[1], face[2], face[3], colors.alpha)
      button:SetBackdropBorderColor(border[1], border[2], border[3], 1)
      button.label:SetTextColor(unpack(colors.text))
    end
    button:HookScript("OnEnter", function() hovered = true; paint() end)
    button:HookScript("OnLeave", function() hovered, pressed = false, false; paint() end)
    button:HookScript("OnMouseDown", function() pressed = true; paint() end)
    button:HookScript("OnMouseUp", function() pressed = false; paint() end)
    button:HookScript("OnEnable", paint)
    button:HookScript("OnDisable", paint)
    paint()

    -- Neutraler Look statt des Presets (Einstellungsfenster)
    function button:SetNeutral(on)
      self.neutral = on and true or false
      paint()
    end
    -- Primärvariante: goldener Rand im Ruhezustand (ein Primärbutton je Fenster, rechts unten)
    function button:SetPrimary(on)
      self.primary = on and true or false
      paint()
    end
    function button:SetText(text) self.label:SetText(text) end
    function button:GetText() return self.label:GetText() end
    function button:GetTextWidth() return self.label:GetStringWidth() end
    button:SetScript("OnClick", onClick)
    return button
  end

  ---------------------------------------------------------------------------
  -- Ziehgriff unten rechts: der Abstand der Maus zum Start bestimmt die neue Skalierung des Frames
  -- (linke obere Ecke bleibt stehen). clamp(scale) begrenzt, onDone(scale) speichert beim Loslassen.
  -- Sichtbar nur bei Mauskontakt mit dem Frame oder während des Ziehens (grip:UpdateAlpha im OnUpdate).
  ---------------------------------------------------------------------------
  local GRIP_SIZE = 16
  local GRIP_INSET = 4  -- Abstand zur Ecke

  local function cursorPosition()
    local x, y = GetCursorPosition()
    local uiScale = UIParent:GetEffectiveScale()
    return x / uiScale, y / uiScale
  end

  function Widgets.CreateResizeGrip(frame, clamp, onDone)
    local grip = CreateFrame("Button", nil, frame)
    grip:SetSize(GRIP_SIZE, GRIP_SIZE)
    grip:SetPoint("BOTTOMRIGHT", -GRIP_INSET, GRIP_INSET)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")

    local start  -- beim Drücken: Mausposition, Größe auf dem Bildschirm, Skalierung

    -- Mittel aus horizontaler und vertikaler Vergrößerung, damit diagonales Ziehen natürlich wirkt
    local function onUpdate()
      local x, y = cursorPosition()
      local widthFactor = (start.width + x - start.x) / start.width
      local heightFactor = (start.height + start.y - y) / start.height
      Widgets.SetScaleKeepingTopLeft(frame, clamp(start.scale * (widthFactor + heightFactor) / 2))
    end

    grip:SetScript("OnMouseDown", function(self)
      local x, y = cursorPosition()
      local scale = frame:GetScale()
      start = { x = x, y = y, width = frame:GetWidth() * scale, height = frame:GetHeight() * scale, scale = scale }
      self:SetScript("OnUpdate", onUpdate)
    end)

    grip:SetScript("OnMouseUp", function(self)
      self:SetScript("OnUpdate", nil)
      start = nil
      onDone(frame:GetScale())
    end)

    function grip:UpdateAlpha()
      self:SetAlpha((frame:IsMouseOver() or start) and 1 or 0)
    end

    return grip
  end

  -- Ziehgriff unten rechts für die Größe (nicht die Skalierung) eines Fensters; die linke obere Ecke bleibt stehen.
  -- bounds() -> minWidth, minHeight, maxWidth, maxHeight; onDone(width, height) nach dem Loslassen. Selbst gerechnet
  -- statt SetResizable/StartSizing, weil die Grenzen-API je Client anders heißt (SetResizeBounds/SetMinResize).
  function Widgets.CreateSizeGrip(frame, bounds, onDone)
    local grip = CreateFrame("Button", nil, frame)
    grip:SetSize(GRIP_SIZE, GRIP_SIZE)
    grip:SetPoint("BOTTOMRIGHT", -GRIP_INSET, GRIP_INSET)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")

    local start  -- beim Drücken: Mausposition und Größe (in Koordinaten des Frames)

    local function clamp(value, low, high) return math.max(low, math.min(high, value)) end

    local function onUpdate()
      local x, y = cursorPosition()
      local scale = frame:GetScale()
      local minWidth, minHeight, maxWidth, maxHeight = bounds()
      frame:SetWidth(clamp(start.width + (x - start.x) / scale, minWidth, maxWidth))
      frame:SetHeight(clamp(start.height + (start.y - y) / scale, minHeight, maxHeight))
    end

    grip:SetScript("OnMouseDown", function(self)
      local left, top = frame:GetLeft(), frame:GetTop()
      frame:ClearAllPoints()
      frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)  -- wächst nach rechts unten
      local x, y = cursorPosition()
      start = { x = x, y = y, width = frame:GetWidth(), height = frame:GetHeight() }
      self:SetScript("OnUpdate", onUpdate)
    end)

    grip:SetScript("OnMouseUp", function(self)
      self:SetScript("OnUpdate", nil)
      start = nil
      onDone(frame:GetWidth(), frame:GetHeight())
    end)

    return grip
  end

  local BUTTON_TEXT_PADDING = 2 * Widgets.GROUP_GAP  -- Rand links und rechts zusammen
  Widgets.BUTTON_TEXT_PADDING = BUTTON_TEXT_PADDING  -- auch für Breitenrechnungen anderer Module (OptionsBuilder)

  -- Text setzen und den Button mindestens so breit machen, dass er hineinpasst (übersetzte Texte sind
  -- unterschiedlich lang); minWidth bleibt die kleinste Breite
  function Widgets.SetButtonText(button, text, minWidth)
    button:SetText(text)
    Widgets.FitButton(button, minWidth)
  end

  -- Breite aus dem aktuellen Text (nie schmaler als minWidth)
  function Widgets.FitButton(button, minWidth)
    button:SetWidth(math.max(minWidth, math.ceil(button:GetTextWidth()) + BUTTON_TEXT_PADDING))
  end

  -- Rückfrage Ja/Nein über StaticPopup, Text aus L[textKey] in der Sprache zur Anzeigezeit (Roadmap 218).
  -- Rückgabe: show(textArg, data, textArg2); onAccept(data) bekommt data aus show, textArg2 = zweiter Platzhalter
  function Widgets.ConfirmPopup(name, textKey, onAccept)
    StaticPopupDialogs[name] = {
      button1 = YES or "Yes",
      button2 = NO or "No",
      OnAccept = function(_, data) onAccept(data) end,
      timeout = 0,
      whileDead = true,
      hideOnEscape = true,
      preferredIndex = 3,  -- eigener Platz, kollidiert nicht mit Blizzard-Dialogen
    }
    return function(textArg, data, textArg2)
      StaticPopupDialogs[name].text = ns.L[textKey]
      StaticPopup_Show(name, textArg, textArg2, data)
    end
  end

  -- "?"-Hilfe statt dauerhafter Erklärtexte (DESIGN.md "Tooltip vs. Detail"): kleines Fragezeichen,
  -- Tooltip mit title() und text() in der aktuellen Sprache
  local HELP_SIZE = 16
  function Widgets.CreateHelpIcon(parent, title, text)
    local help = CreateFrame("Button", nil, parent)
    help:SetSize(HELP_SIZE, HELP_SIZE)
    help.label = help:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    help.label:SetPoint("CENTER")
    help.label:SetText("?")
    help.label:SetTextColor(unpack(Widgets.COLORS.highlight))
    Widgets.AttachTooltip(help, title, text)
    return help
  end

  -- Abschnitts-Überschrift: Text mit feiner Linie bis zum rechten Rand
  -- large = true: Schrift "heading" (16, gold) und 32 hoch (Einstellungsfenster), sonst 12 und 16
  function Widgets.CreateSectionHeader(parent, large)
    local header = CreateFrame("Frame", nil, parent)
    header:SetHeight(large and Widgets.SECTION_HEADER_LARGE_HEIGHT or SECTION_HEADER_HEIGHT)

    header.label = header:CreateFontString(nil, "OVERLAY", large and Theme.Font("heading") or "GameFontNormal")
    header.label:SetPoint("LEFT")
    header.iconTexture = false  -- erst SetIcon legt die Textur an

    local line = header:CreateTexture(nil, "ARTWORK")
    Theme.SetPixelSize(line, nil, 1)
    line:SetPoint("LEFT", header.label, "RIGHT", 8, 0)
    line:SetPoint("RIGHT")
    local r, g, b = unpack(Widgets.COLORS.border)
    line:SetColorTexture(r, g, b, 0.6)
    header.line = line  -- Karten (OptionsBuilder) blenden sie aus: die Karte trennt schon

    function header:SetText(text)
      self.label:SetText(text)
    end

    -- "?" rechts neben dem Text; die Linie beginnt danach
    function header:SetHelp(title, text)
      if not rawget(self, "help") then  -- rawget: die Test-Frames liefern für unbekannte Schlüssel eine Funktion
        self.help = Widgets.CreateHelpIcon(self, title, text)
        self.help:SetPoint("LEFT", self.label, "RIGHT", 4, 0)
        line:ClearAllPoints()
        line:SetPoint("LEFT", self.help, "RIGHT", 4, 0)
        line:SetPoint("RIGHT")
      end
      return self.help
    end

    -- Symbol links vom Text (Widgets.SetIcon); der Text rückt nach rechts, ohne Symbol im Client bleibt er stehen
    function header:SetIcon(source)
      if not source then return end
      self.iconTexture = self.iconTexture or self:CreateTexture(nil, "ARTWORK")
      if not Widgets.SetIcon(self.iconTexture, source, ICON_SIZE) then return end
      self.iconTexture:SetTexCoord(unpack(ICON_CROP))
      self.iconTexture:SetPoint("LEFT")
      self.label:ClearAllPoints()
      self.label:SetPoint("LEFT", self.iconTexture, "RIGHT", ICON_GAP, 0)
    end

    return header
  end

  -- Schließen-Knopf oben rechts, kleiner als die Vorlage, damit er nicht über den Rand ragt
  function Widgets.CreateCloseButton(panel)
    local button = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
    button:SetSize(CLOSE_BUTTON_SIZE, CLOSE_BUTTON_SIZE)
    button:SetPoint("TOPRIGHT", -4, -4)
    return button
  end

  ---------------------------------------------------------------------------
  -- Bausteine nach docs/clickdummy/DESIGN.md; alle Farben aus Theme.COLORS (per Name), keine eigenen Werte
  ---------------------------------------------------------------------------
  local HEADER_HEIGHT = Widgets.HEADER_HEIGHT
  local HEADER_PADDING = Widgets.WINDOW_PAD_X
  local HEADER_GAP = Widgets.HEADER_GAP
  local HEADER_ICON_SIZE = 20
  local HEADER_ICON_SPACE = HEADER_ICON_SIZE + Widgets.GROUP_GAP  -- Symbol plus Abstand zum Titel
  local CHIP_HEIGHT = Widgets.ROW_COMPACT
  local ROW_HEIGHT = Widgets.ROW_LIST
  local STATUS_DOT_SIZE = 8
  local BADGE_GAP = Widgets.LINE_GAP  -- Statuspunkt zu Text
  local BAR_HEIGHTS = { small = 6, medium = 12, large = 24 }
  Widgets.BAR_HEIGHTS = BAR_HEIGHTS

  local function setTextureColor(texture, colorName, alpha)
    local r, g, b = Theme.RGB(colorName)
    texture:SetColorTexture(r, g, b, alpha or 1)
  end

  -- Fensterkopf (Höhe 40): Titel links in Gold (header.title), rechts der Schließen-Knopf (header.close, 24 x 24),
  -- links davon der Platz für Aktionen (header.actions, Frame; der Aufrufer hängt Buttons mit SetPoint("RIGHT") an),
  -- unten der Trenner. opts.onClose ersetzt das Verstecken von parent beim Schließen.
  function Widgets.CreateWindowHeader(parent, title, opts)
    opts = opts or {}
    local header = CreateFrame("Frame", nil, parent)
    header:SetHeight(HEADER_HEIGHT)
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT")
    header.title = header:CreateFontString(nil, "OVERLAY", Theme.Font("title"))
    header.title:SetPoint("LEFT", HEADER_PADDING, 0)
    header.title:SetText(title or "")
    header.close = Widgets.CreateCloseButton(header)
    header.close:ClearAllPoints()
    header.close:SetPoint("RIGHT", -HEADER_GAP, 0)
    header.close:SetScript("OnClick", opts.onClose or function() parent:Hide() end)
    header.actions = CreateFrame("Frame", nil, header)
    header.actions:SetPoint("TOPRIGHT", header.close, "TOPLEFT", -HEADER_GAP, 0)
    header.actions:SetPoint("BOTTOMRIGHT", header.close, "BOTTOMLEFT", -HEADER_GAP, 0)
    header.actions:SetWidth(1)
    header.divider = header:CreateTexture(nil, "ARTWORK")
    Theme.SetPixelSize(header.divider, nil, 1)
    header.divider:SetPoint("BOTTOMLEFT")
    header.divider:SetPoint("BOTTOMRIGHT")
    setTextureColor(header.divider, "divider")
    function header:SetTitle(text) self.title:SetText(text) end
    -- Icon links vor dem Titel (Widgets.SetIcon); ohne Treffer bleibt der Titel an seinem Platz
    function header:SetIcon(source)
      self.titleIcon = rawget(self, "titleIcon") or self:CreateTexture(nil, "ARTWORK")
      self.titleIcon:SetPoint("LEFT", HEADER_PADDING, 0)
      local shown = Widgets.SetIcon(self.titleIcon, source, HEADER_ICON_SIZE)
      self.iconSpace = shown and HEADER_ICON_SPACE or 0
      self.title:ClearAllPoints()
      self.title:SetPoint("LEFT", HEADER_PADDING + self.iconSpace, 0)
    end
    -- Mindestbreite, in die Symbol, Titel, Aktionen und Schließen-Knopf ohne Überlappung passen
    function header:MinWidth()
      local actionsWidth = self.actions:GetWidth()
      return HEADER_PADDING + (rawget(self, "iconSpace") or 0) + math.ceil(self.title:GetStringWidth()) + HEADER_GAP
        + (actionsWidth > 1 and actionsWidth + HEADER_GAP or 0) + CLOSE_BUTTON_SIZE + HEADER_GAP
    end
    return header
  end

  -- Chip (Filter an / aus): chip:SetOn(bool), chip:IsOn(); Klick kippt den Zustand und ruft onToggle(on).
  -- Die Breite folgt dem Text (chip:SetText).
  function Widgets.CreateChip(parent, label, onToggle)
    local chip = CreateFrame("Button", nil, parent, "BackdropTemplate")
    chip:SetHeight(CHIP_HEIGHT)
    chip:SetBackdrop(BUTTON_BACKDROP)
    chip.label = chip:CreateFontString(nil, "OVERLAY", Theme.Font("small"))
    chip.label:SetPoint("CENTER")
    chip.on, chip.hovered = false, false
    local function paint()
      local face = chip.on and C.rowSelected or (chip.hovered and C.buttonFaceHover or C.buttonFace)
      local border = chip.on and C.gold or C.buttonBorder
      chip:SetBackdropColor(face[1], face[2], face[3], 0.95)
      chip:SetBackdropBorderColor(border[1], border[2], border[3], 1)
      chip.label:SetTextColor(unpack(chip.on and C.gold or C.text))
    end
    function chip:SetOn(on)
      self.on = on and true or false
      paint()
    end
    function chip:IsOn() return self.on end
    function chip:SetText(text)
      self.label:SetText(text)
      self:SetWidth(math.ceil(self.label:GetStringWidth()) + BUTTON_TEXT_PADDING)
    end
    chip:HookScript("OnEnter", function() chip.hovered = true; paint() end)
    chip:HookScript("OnLeave", function() chip.hovered = false; paint() end)
    chip:SetScript("OnClick", function()
      chip:SetOn(not chip.on)
      if onToggle then onToggle(chip.on) end
    end)
    chip:SetText(label or "")
    paint()
    return chip
  end

  -- Listenzeile (Höhe 32 oder height) mit Hover- und Auswahlgrund; row.text links; row:SetSelected(bool),
  -- row:IsSelected(). Den Klick setzt der Aufrufer (SetScript("OnClick")).
  function Widgets.CreateListRow(parent, height)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(height or ROW_HEIGHT)
    row.background = row:CreateTexture(nil, "BACKGROUND")
    row.background:SetAllPoints()
    row.text = row:CreateFontString(nil, "OVERLAY", Theme.Font("body"))
    row.text:SetPoint("LEFT", 8, 0)
    row.text:SetPoint("RIGHT", -8, 0)
    row.text:SetJustifyH("LEFT")
    row.selected, row.hovered = false, false
    local function paint()
      if row.selected then
        setTextureColor(row.background, "rowSelected")
      elseif row.hovered then
        setTextureColor(row.background, "buttonFaceHover", 0.6)
      else
        row.background:SetColorTexture(0, 0, 0, 0)
      end
    end
    function row:SetSelected(selected)
      self.selected = selected and true or false
      paint()
    end
    function row:IsSelected() return self.selected end
    row:HookScript("OnEnter", function() row.hovered = true; paint() end)
    row:HookScript("OnLeave", function() row.hovered = false; paint() end)
    paint()
    return row
  end

  -- Label-Wert-Zeile: Label links (Farbe labelText), Wert rechts hell; line:SetValues(label, value[, colorName])
  function Widgets.CreateLabelValue(parent)
    local line = CreateFrame("Frame", nil, parent)
    line:SetHeight(ROW_HEIGHT)
    line.label = line:CreateFontString(nil, "OVERLAY", Theme.Font("label"))
    line.label:SetPoint("LEFT")
    line.label:SetTextColor(Theme.RGB("labelText"))
    line.value = line:CreateFontString(nil, "OVERLAY", Theme.Font("body"))
    line.value:SetPoint("RIGHT")
    line.value:SetJustifyH("RIGHT")
    line.value:SetTextColor(Theme.RGB("text"))
    function line:SetValues(label, value, colorName)
      self.label:SetText(label)
      self.value:SetText(value)
      self.value:SetTextColor(Theme.RGB(colorName or "text"))
    end
    return line
  end

  -- Statuspunkt (8 px) in einer Statusfarbe (good/bad/warning/info/muted ...); dot:SetStatus(colorName).
  -- Farbe nie allein: neben Text verwenden (CreateBadge)
  function Widgets.CreateStatusDot(parent, colorName)
    local dot = parent:CreateTexture(nil, "OVERLAY")
    dot:SetSize(STATUS_DOT_SIZE, STATUS_DOT_SIZE)
    function dot:SetStatus(name) setTextureColor(self, name) end
    dot:SetStatus(colorName or "muted")
    return dot
  end

  -- Badge: Statuspunkt plus Text; badge:SetStatus(colorName, text)
  function Widgets.CreateBadge(parent, text, colorName)
    local badge = CreateFrame("Frame", nil, parent)
    badge:SetHeight(CHIP_HEIGHT)
    badge.dot = Widgets.CreateStatusDot(badge, colorName)
    badge.dot:SetPoint("LEFT")
    badge.text = badge:CreateFontString(nil, "OVERLAY", Theme.Font("small"))
    badge.text:SetPoint("LEFT", badge.dot, "RIGHT", BADGE_GAP, 0)
    function badge:SetStatus(name, newText)
      self.dot:SetStatus(name)
      if newText then self.text:SetText(newText) end
      self:SetWidth(STATUS_DOT_SIZE + BADGE_GAP + math.ceil(self.text:GetStringWidth()))
    end
    badge:SetStatus(colorName or "muted", text or "")
    return badge
  end

  -- Fortschrittsbalken in drei Höhen (size "small" 6, "medium" 12, "large" 24; Standard medium);
  -- bar:SetProgress(0..1, colorName), bar:GetProgress()
  function Widgets.CreateProgressBar(parent, size)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetHeight(BAR_HEIGHTS[size or "medium"] or BAR_HEIGHTS.medium)
    bar:SetMinMaxValues(0, 1)
    bar.background = bar:CreateTexture(nil, "BACKGROUND")
    bar.background:SetAllPoints()
    setTextureColor(bar.background, "buttonFace")
    bar.fill = bar:CreateTexture(nil, "ARTWORK")
    bar:SetStatusBarTexture(bar.fill)
    bar.progress = 0
    function bar:SetProgress(fraction, colorName)
      self.progress = math.max(0, math.min(1, fraction or 0))
      self:SetValue(self.progress)
      Theme.SetBarTexture(self.fill, Theme.RGB(colorName or "accent"))
    end
    function bar:GetProgress() return self.progress end
    bar:SetProgress(0)
    return bar
  end

  -- Schmale senkrechte Bildlaufleiste im Addon-Stil (die Vorlage sieht je nach Client anders aus).
  -- onScroll(offset) wird nur bei Benutzereingabe aufgerufen, Werte sind ganze Zeilen.
  function Widgets.CreateScrollBar(parent, onScroll)
    local bar = CreateFrame("Slider", nil, parent, "BackdropTemplate")
    bar:SetOrientation("VERTICAL")
    bar:SetWidth(SCROLLBAR_WIDTH)
    bar:SetBackdrop({ bgFile = WHITE_TEXTURE })
    bar:SetBackdropColor(1, 1, 1, 0.08)

    local thumb = bar:CreateTexture(nil, "OVERLAY")
    local r, g, b = unpack(Widgets.COLORS.border)
    thumb:SetColorTexture(r, g, b, 0.9)
    thumb:SetSize(SCROLLBAR_WIDTH, SCROLLBAR_THUMB_HEIGHT)
    bar:SetThumbTexture(thumb)

    bar:SetMinMaxValues(0, 0)
    bar:SetValueStep(1)
    if bar.SetObeyStepOnDrag then bar:SetObeyStepOnDrag(true) end

    local silent = false
    bar:SetScript("OnValueChanged", function(_, value)
      if not silent then onScroll(math.floor(value + 0.5)) end
    end)

    -- Bereich 0..maxOffset; ohne etwas zu scrollen wird die Leiste ausgeblendet
    function bar:SetRange(maxOffset)
      silent = true
      self:SetMinMaxValues(0, maxOffset)
      silent = false
      self:SetShown(maxOffset > 0)
    end

    function bar:SetOffsetSilently(offset)
      silent = true
      self:SetValue(offset)
      silent = false
    end

    return bar
  end

  -- Erster sichtbarer Index einer Liste mit Grenzen: 0 bis total - visible (nie negativ)
  function Widgets.ClampOffset(offset, total, visible)
    return math.max(0, math.min(offset, total - visible))
  end

  -- Bildlaufbereich in Pixeln (ScrollFrame) mit Mausrad und Grenzen. options = { step = Pixel je Raste,
  -- top = kleinster Bildlauf (Standard 0; negativ, wenn der Inhalt ruhend verschoben steht),
  -- keepInRange = true: wird der Inhalt kürzer, rückt der Bildlauf in den gültigen Bereich }.
  -- area:ScrollTo(y) setzt den Bildlauf begrenzt auf top..GetVerticalScrollRange().
  -- Eine Bildlaufleiste (area.scrollBar) steht rechts neben dem Bereich, im Rand des Fensters; sie zeigt sich nur, wenn
  -- es etwas zu scrollen gibt, und lässt sich ziehen.
  local SCROLLBAR_GAP = 4
  function Widgets.CreateScrollArea(parent, options)
    local top = options.top or 0
    local area = CreateFrame("ScrollFrame", nil, parent)

    function area:ScrollTo(y)
      self:SetVerticalScroll(math.max(top, math.min(self:GetVerticalScrollRange(), y)))
    end

    -- Leistenwert 0.. = Bildlauf ab top
    local bar = Widgets.CreateScrollBar(parent, function(value) area:ScrollTo(value + top) end)
    bar:SetPoint("TOPLEFT", area, "TOPRIGHT", SCROLLBAR_GAP, 0)
    bar:SetPoint("BOTTOMLEFT", area, "BOTTOMRIGHT", SCROLLBAR_GAP, 0)
    bar:SetRange(0)
    area.scrollBar = bar
    area:HookScript("OnScrollRangeChanged", function(self, _, yRange)
      bar:SetRange(math.max(0, math.floor((yRange or self:GetVerticalScrollRange()) - top)))
    end)
    area:HookScript("OnVerticalScroll", function(_, offset) bar:SetOffsetSilently(offset - top) end)

    area:EnableMouseWheel(true)
    area:SetScript("OnMouseWheel", function(self, delta)
      self:ScrollTo(self:GetVerticalScroll() - delta * options.step)
    end)
    if options.keepInRange then
      area:HookScript("OnScrollRangeChanged", function(self, _, yRange)
        self:SetVerticalScroll(math.max(top, math.min(yRange, self:GetVerticalScroll())))
      end)
    end
    return area
  end

  -- Schalter statt Haken (Einstellungen V2, DESIGN.md): Spur 28 x 16 mit 1-px-Rand, Knopf 12 x 12; an = Akzent, aus =
  -- Knopffläche. Gleiche Schnittstelle wie CreateCheckbox (label, SetChecked/GetChecked, onToggle(checked)), nur mit
  -- Frames und Farbtexturen gebaut (kein Template, in allen Clients gleich).
  Widgets.SWITCH_TRACK_WIDTH, Widgets.SWITCH_TRACK_HEIGHT, Widgets.SWITCH_KNOB_SIZE = 28, 16, 12
  function Widgets.CreateSwitch(parent, onToggle)
    local switch = CreateFrame("CheckButton", nil, parent)
    local trackWidth, trackHeight, knobSize = Widgets.SWITCH_TRACK_WIDTH, Widgets.SWITCH_TRACK_HEIGHT, Widgets.SWITCH_KNOB_SIZE
    switch:SetSize(trackWidth, Widgets.ROW_COMPACT)
    switch.label = switch:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    switch.label:SetPoint("LEFT", switch, "RIGHT", Widgets.CHECKBOX_LABEL_GAP, 0)
    local edge = switch:CreateTexture(nil, "BACKGROUND")
    edge:SetSize(trackWidth, trackHeight)
    edge:SetPoint("CENTER")
    local track = switch:CreateTexture(nil, "BORDER")
    track:SetSize(trackWidth - 2, trackHeight - 2)
    track:SetPoint("CENTER")
    local knob = switch:CreateTexture(nil, "ARTWORK")
    knob:SetSize(knobSize, knobSize)
    local hovered = false
    local setChecked = switch.SetChecked

    local function paint()
      local on = switch:GetChecked() and true or false
      local colors = Theme.COLORS
      local edgeColor = (hovered or on) and colors.accent or Theme.NEUTRAL.border -- Fenster ist neutral, auch unter Preset bronze
      edge:SetColorTexture(edgeColor[1], edgeColor[2], edgeColor[3], 1)
      local fill = on and colors.accent or Theme.NEUTRAL.buttonFace
      track:SetColorTexture(fill[1], fill[2], fill[3], 1)
      local knobColor = on and colors.background or colors.textSecondary
      knob:SetColorTexture(knobColor[1], knobColor[2], knobColor[3], 1)
      knob:ClearAllPoints()
      local inset = (trackHeight - knobSize) / 2
      if on then
        knob:SetPoint("RIGHT", track, "RIGHT", -inset + 1, 0)
      else
        knob:SetPoint("LEFT", track, "LEFT", inset - 1, 0)
      end
    end

    function switch:SetChecked(checked)
      setChecked(self, checked)
      paint()
    end
    switch:SetScript("OnClick", function(self)
      paint()
      onToggle(self:GetChecked() and true or false)
    end)
    switch:HookScript("OnEnter", function() hovered = true; paint() end)
    switch:HookScript("OnLeave", function() hovered = false; paint() end)
    paint()
    return switch
  end

  -- Marke mit 1-px-Rahmen und Text in einer Themefarbe (Recap: "Bestzeit", "läuft"); badge:SetBadge(colorName, text)
  local OUTLINE_BADGE_HEIGHT = 20
  function Widgets.CreateOutlineBadge(parent)
    local badge = CreateFrame("Frame", nil, parent)
    badge.border = badge:CreateTexture(nil, "ARTWORK")
    badge.border:SetAllPoints()
    badge.inner = badge:CreateTexture(nil, "ARTWORK", nil, 1)
    badge.inner:SetPoint("TOPLEFT", 1, -1)
    badge.inner:SetPoint("BOTTOMRIGHT", -1, 1)
    badge.inner:SetColorTexture(Theme.RGB("background"))
    badge.label = badge:CreateFontString(nil, "OVERLAY", Theme.Font("label"))
    badge.label:SetPoint("CENTER")
    function badge:SetBadge(colorName, text)
      self.label:SetText(text)
      self.label:SetTextColor(Theme.RGB(colorName))
      self.border:SetColorTexture(Theme.RGB(colorName))
      self:SetSize(math.ceil(self.label:GetStringWidth()) + 2 * Widgets.GROUP_GAP, OUTLINE_BADGE_HEIGHT)
    end
    return badge
  end

  -- Gegenstandssymbol im Qualitätsrahmen (Lauf-Beuteliste, Tracker): icon:SetItem(texture, color); color = { r, g, b }
  -- der Qualität, nil = neutraler Rahmen (Theme "border"); ohne texture bleibt das Symbol leer
  Widgets.QUALITY_BORDER = 1
  function Widgets.CreateItemIcon(parent, size)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(size, size)
    frame.border = frame:CreateTexture(nil, "ARTWORK")
    frame.border:SetAllPoints()
    frame.icon = frame:CreateTexture(nil, "ARTWORK", nil, 1)
    frame.icon:SetPoint("TOPLEFT", Widgets.QUALITY_BORDER, -Widgets.QUALITY_BORDER)
    frame.icon:SetPoint("BOTTOMRIGHT", -Widgets.QUALITY_BORDER, Widgets.QUALITY_BORDER)
    function frame:SetItem(texture, color)
      self.icon:SetShown(texture ~= nil)
      if texture then self.icon:SetTexture(texture) end
      color = color or Theme.COLORS.border
      self.border:SetColorTexture(color[1], color[2], color[3], 1)
    end
    return frame
  end
  -- Kennzahlen-Leiste (Verlauf): bar:SetKpis({ { value, label }, ... }); die erste Kennzahl ist die Hauptzahl in Gold, die
  -- übrigen stehen kompakt daneben; die Breite teilen sich die Kennzahlen, zu lange Texte werden gekürzt. Ohne Kennzahlen
  -- bleibt die Leiste leer. bar.slots für Tests.
  local KPI_SLOTS = 5
  local KPI_BACKGROUND = { 0, 0, 0, 0.3 }
  function Widgets.CreateKpiBar(parent, width, height)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetSize(width, height)
    local background = bar:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetColorTexture(unpack(KPI_BACKGROUND))
    bar.slots = {}
    for i = 1, KPI_SLOTS do
      local slot = {}
      slot.value = bar:CreateFontString(nil, "OVERLAY", Theme.Font(i == 1 and "number" or "body"))
      slot.label = bar:CreateFontString(nil, "OVERLAY", Theme.Font("small"))
      slot.label:SetTextColor(Theme.RGB("textSecondary"))
      for _, text in ipairs({ slot.value, slot.label }) do
        text:SetJustifyH("LEFT")
        text:SetWordWrap(false)
      end
      slot.value:SetTextColor(Theme.RGB(i == 1 and "gold" or "text"))
      bar.slots[i] = slot
    end
    function bar:SetKpis(kpis)
      local count = math.min(#kpis, KPI_SLOTS)
      local slotWidth = (width - 2 * Widgets.GROUP_GAP) / math.max(1, count)
      for i, slot in ipairs(self.slots) do
        local kpi = kpis[i]
        slot.value:SetShown(kpi ~= nil)
        slot.label:SetShown(kpi ~= nil)
        if kpi then
          local left = Widgets.GROUP_GAP + (i - 1) * slotWidth
          slot.value:SetText(kpi.value)
          slot.label:SetText(kpi.label)
          slot.value:ClearAllPoints()
          slot.value:SetPoint("TOPLEFT", self, "TOPLEFT", left, -Widgets.GROUP_GAP)
          slot.value:SetWidth(slotWidth - Widgets.GROUP_GAP)
          slot.label:ClearAllPoints()
          slot.label:SetPoint("TOPLEFT", slot.value, "BOTTOMLEFT", 0, -Widgets.LINE_GAP / 2)
          slot.label:SetWidth(slotWidth - Widgets.GROUP_GAP)
        end
      end
    end
    return bar
  end
end)
