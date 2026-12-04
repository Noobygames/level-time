-- Karte für Hinweise: dunkler Grund, Farbleiste links, Symbol, Titel, Text und auf Wunsch eine große Zahl
-- mit leerlaufendem Balken. Eine Karte zeigt immer einen Inhalt; Größe aus den Texten der Sprache.
--   local card = Card.Create("MeinFrame")          options = { iconSize = 48, bodySpacing = 4, onClose = fn, width = 340 }
--                                                   (optional: Symbolgröße, Zeilenabstand im Text, X oben rechts,
--                                                   das onClose() ruft; Tooltip sagt, wo man die Anzeige ganz abschaltet;
--                                                   width = feste Kartenbreite, Texte brechen darin um)
--   card.Set({ color = { r, g, b }, icon = Pfad oder Spell-ID, title = "...", body = "...", time = true })
--   texture = Pfad oder Datei-ID (z.B. Item-Symbol) statt icon; gewinnt, wenn beide gesetzt sind
--   timeText = erster Text der großen Zeile (optional); die Breite reicht für ihn und für eine zweistellige Zahl
--   timeNote = kleine Zeile unter der großen Zahl (optional, z.B. Abstand zur Bestzeit)
--   content = { frame = f, height = h } (optional): Fläche über die volle Kartenbreite unter Kopf (Symbol, Titel, Text,
--   Zahl) und über dem Balken, die der Aufrufer füllt (z.B. Tabellenzeilen); card.ContentWidth() = ihre Breite
--   card.SetTime("42 s"); card.SetFraction(0.7)
-- card.frame ist der Rahmen (Position, Skalierung, Ein-/Ausblenden macht der Aufrufer); card.frame.title,
-- .body, .time und .note sind die Textfelder, .icon das Symbol.
local _, ns = ...

local Card = {}
ns.Card = Card

local ICON_SIZE = 36
local PADDING = 12               -- Abstände nach DESIGN.md (4 / 8 / 12 / 16 / 24)
local ACCENT_WIDTH = 4
local ICON_GAP = 12
local MIN_WIDTH = 210
local MAX_TEXT_WIDTH = 280      -- längere Texte brechen um
local LINE_GAP = 4
local BAR_HEIGHT = 5
local BAR_GAP = 8
local BAR_BACK_COLOR = { 1, 1, 1, 0.12 }
local BODY_COLOR = ns.Theme.COLORS.text
local FALLBACK_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local CLOSE_SIZE = 20            -- X oben rechts (options.onClose)
local CLOSE_INSET = 2
local CONTENT_GAP = 8            -- Abstand zwischen Kopf und content

-- Pfad bleibt, eine Zahl ist eine Spell-ID (Textur aus dem Client); fehlt sie, das Fragezeichen
local function iconTexture(icon)
  if type(icon) == "number" then
    return ns.Widgets.SpellTexture(icon) or FALLBACK_ICON
  end
  return icon
end

function Card.Create(name, options)
  local iconSize = options and options.iconSize or ICON_SIZE
  local fixedWidth = options and options.width
  local card = {}
  local frame = CreateFrame("Frame", name, UIParent)
  frame:SetSize(fixedWidth or MIN_WIDTH, iconSize + 2 * PADDING)
  frame:Hide()
  card.frame = frame

  ns.Theme.RegisterCard(frame)  -- Grund (und im Stil flat ein Rand) aus dem Theme

  local closeSpace = 0
  if options and options.onClose then
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetSize(CLOSE_SIZE, CLOSE_SIZE)
    close:SetPoint("TOPRIGHT", -CLOSE_INSET, -CLOSE_INSET)
    close:SetScript("OnClick", function() options.onClose() end)
    ns.Widgets.AttachTooltip(close, function() return ns.L.CARD_CLOSE end, function() return ns.L.CARD_CLOSE_TIP end)
    frame.closeButton = close
    closeSpace = CLOSE_SIZE  -- Texte laufen nicht unter das X
  end

  local accent = frame:CreateTexture(nil, "BORDER")
  accent:SetColorTexture(1, 1, 1, 1)
  accent:SetPoint("TOPLEFT")
  accent:SetPoint("BOTTOMLEFT")
  accent:SetWidth(ACCENT_WIDTH)

  local icon = frame:CreateTexture(nil, "ARTWORK")
  icon:SetSize(iconSize, iconSize)
  icon:SetPoint("TOPLEFT", ACCENT_WIDTH + PADDING, -PADDING)

  local title = frame:CreateFontString(nil, "OVERLAY", ns.Theme.Font("title"))
  title:SetJustifyH("LEFT")
  local body = frame:CreateFontString(nil, "OVERLAY", ns.Theme.Font("body"))
  body:SetJustifyH("LEFT")
  body:SetTextColor(unpack(BODY_COLOR))
  if options and options.bodySpacing then body:SetSpacing(options.bodySpacing) end
  local timeText = frame:CreateFontString(nil, "OVERLAY", ns.Theme.Font("huge"))
  timeText:SetJustifyH("LEFT")
  timeText:SetTextColor(1, 1, 1)
  local note = frame:CreateFontString(nil, "OVERLAY", ns.Theme.Font("body"))
  note:SetJustifyH("LEFT")
  note:SetTextColor(unpack(ns.Theme.COLORS.muted))
  frame.title, frame.body, frame.time, frame.note, frame.icon = title, body, timeText, note, icon

  local barBack = frame:CreateTexture(nil, "ARTWORK")
  barBack:SetColorTexture(unpack(BAR_BACK_COLOR))
  barBack:SetHeight(BAR_HEIGHT)
  barBack:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", ACCENT_WIDTH + PADDING, PADDING)
  barBack:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -PADDING, PADDING)
  local barFill = frame:CreateTexture(nil, "ARTWORK", nil, 1)  -- Farbe und Textur setzt card.Set
  barFill:SetHeight(BAR_HEIGHT)
  barFill:SetPoint("TOPLEFT", barBack)

  local maxTextWidth = MAX_TEXT_WIDTH  -- mit fester Breite: der Platz neben dem Symbol
  local contentFrame  -- content.frame aus card.Set

  -- Text in der gewünschten Breite: erst natürliche Breite, dann bei Bedarf umbrechen. Rückgabe: Breite, Höhe
  local function measure(fontString)
    fontString:SetWidth(0)
    local width = fontString:GetStringWidth() or 0
    if width > maxTextWidth then
      fontString:SetWidth(maxTextWidth)
      width = maxTextWidth
    end
    return width, fontString:GetStringHeight() or 0
  end

  local hasIcon, hasBody, hasTime = false, false, false
  local hasNote, contentHeight = false, 0
  local initialTime  -- timeText aus card.Set
  local shownIcon, shownTexture  -- zuletzt gesetztes Symbol (icon bzw. texture aus card.Set)

  local function layout()
    local textLeft = ACCENT_WIDTH + PADDING + (hasIcon and iconSize + ICON_GAP or 0)
    title:ClearAllPoints()
    title:SetPoint("TOPLEFT", frame, "TOPLEFT", textLeft, -PADDING - (hasIcon and LINE_GAP or 0))
    if fixedWidth then maxTextWidth = fixedWidth - textLeft - PADDING - closeSpace end
    local titleWidth, titleHeight = measure(title)

    local widest, height = titleWidth, titleHeight
    local last = title
    if hasBody then
      body:ClearAllPoints()
      body:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -LINE_GAP)
      local width, bodyHeight = measure(body)
      widest, height, last = math.max(widest, width), height + LINE_GAP + bodyHeight, body
    end
    if hasTime then
      timeText:ClearAllPoints()
      timeText:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -LINE_GAP)
      local width, timeHeight = 0, 0
      if not (fixedWidth and initialTime) then  -- feste Breite braucht die breiteste Zahl nicht
        ns.Widgets.SetTextIfChanged(timeText, string.format(ns.L.SECONDS_SHORT, 99))  -- breiteste Zahl
        width, timeHeight = measure(timeText)
      end
      if initialTime then
        -- Längere Zeilen wie "28 / 30  noch 5m 50s" bekommen ihre Breite (und Höhe, wenn sie umbrechen)
        ns.Widgets.SetTextIfChanged(timeText, initialTime)
        local initialWidth, initialHeight = measure(timeText)
        width, timeHeight = math.max(width, initialWidth), math.max(timeHeight, initialHeight)
      end
      widest, height, last = math.max(widest, width), height + LINE_GAP + timeHeight, timeText
      if hasNote then
        note:ClearAllPoints()
        note:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, 0)
        local noteWidth, noteHeight = measure(note)
        widest, height = math.max(widest, noteWidth), height + noteHeight
      end
    end
    local headHeight = math.max(hasIcon and iconSize or 0, height)
    local width = fixedWidth or math.max(MIN_WIDTH, textLeft + widest + PADDING + closeSpace)
    frame:SetWidth(width)
    local total = 2 * PADDING + headHeight
    if contentFrame then
      contentFrame:ClearAllPoints()
      contentFrame:SetPoint("TOPLEFT", frame, "TOPLEFT", ACCENT_WIDTH + PADDING, -(PADDING + headHeight + CONTENT_GAP))
      contentFrame:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PADDING, -(PADDING + headHeight + CONTENT_GAP))
      contentFrame:SetHeight(contentHeight)
      total = total + CONTENT_GAP + contentHeight
    end
    frame:SetHeight(total + (hasTime and BAR_GAP + BAR_HEIGHT or 0))
  end

  -- Breite der Fläche für spec.content (Karte ohne Akzent und Ränder); ohne feste Breite die zuletzt berechnete
  function card.ContentWidth()
    return frame:GetWidth() - ACCENT_WIDTH - 2 * PADDING
  end

  -- spec = { color, icon (Pfad oder Spell-ID, optional), texture (Pfad oder Datei-ID, optional), title,
  --          body (optional), time (true = Zahl und Balken), timeText, timeNote, content (alle optional) }
  function card.Set(spec)
    local r, g, b = unpack(spec.color)
    accent:SetColorTexture(r, g, b, 1)
    ns.Theme.SetBarTexture(barFill, r, g, b, 1)
    title:SetTextColor(r, g, b)
    hasIcon = spec.texture ~= nil or spec.icon ~= nil
    icon:SetShown(hasIcon)
    -- Gleiches Symbol wie beim letzten Mal: nicht neu auflösen und setzen (Roadmap 401; Level Time Goals baut seine
    -- Karten bei jedem Apply und Fortschritt neu, Quest-Einblendungen kommen in Serien mit demselben Symbol)
    local sameIcon = hasIcon and spec.texture == shownTexture and spec.icon == shownIcon and icon:GetTexture() ~= nil
    shownTexture, shownIcon = spec.texture, spec.icon
    if hasIcon and not sameIcon then
      local texture = spec.texture or iconTexture(spec.icon)
      icon:SetTexture(texture)
      -- Fehlt die Textur im Client, zeigt er ein grünes Quadrat; das Log zeigt, was aufgelöst wurde (Roadmap 237, 244)
      if ns.DebugActive() then
        ns.Debug("card", "icon %s -> %s, file %s", spec.texture or spec.icon, texture,
          icon.GetTextureFileID and icon:GetTextureFileID())
      end
    end
    ns.Widgets.SetTextIfChanged(title, spec.title or "")
    hasBody = spec.body ~= nil and spec.body ~= ""
    body:SetShown(hasBody)
    ns.Widgets.SetTextIfChanged(body, spec.body or "")
    hasTime = spec.time and true or false
    hasNote = hasTime and spec.timeNote ~= nil and spec.timeNote ~= ""
    note:SetShown(hasNote)
    ns.Widgets.SetTextIfChanged(note, spec.timeNote or "")
    contentFrame = spec.content and spec.content.frame or nil
    contentHeight = spec.content and spec.content.height or 0
    initialTime = hasTime and spec.timeText or nil
    timeText:SetShown(hasTime)
    barBack:SetShown(hasTime)
    barFill:SetShown(hasTime)
    layout()
  end

  function card.SetTime(text)
    ns.Widgets.SetTextIfChanged(timeText, text)
  end

  function card.SetFraction(fraction)
    local width = frame:GetWidth() - ACCENT_WIDTH - 2 * PADDING
    barFill:SetWidth(math.max(1, width * math.max(0, math.min(1, fraction))))
  end

  return card
end
