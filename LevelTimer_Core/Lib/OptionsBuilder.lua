-- Baukasten für Einstellungsfenster mit Navigation: legt Steuerelemente von oben nach unten auf der
-- aktuellen Seite an und hält sie aktuell. Links die Navigation (Suche, Seiten in Gruppen, die gezeigte Seite klappt
-- ihre Unterseiten auf), rechts Seitenkopf (Titel, "Seite zurücksetzen") und Inhalt; Abschnitte sind Karten, Schalter
-- sind Schalter (Widgets.CreateSwitch) in zwei Spalten, spaltenweise gefüllt (Einstellungen V2, LT-796).
-- Jedes Steuerelement registriert eine refresh(db)-Funktion; Refresh(db) (nach jeder Änderung über
-- host.set/host.apply) zeigt den aktuellen Stand und die gewählte Sprache.
-- Schalter mit available() == false (z.B. nur in WoW Forever) werden gar nicht angelegt.
-- Abhängige Bausteine: enabled(db) optional bei Schaltern, Reglern, Auswahlzeilen und Auswahllisten; false = ausgegraut
-- und nicht bedienbar (z.B. Einstellungen eines anderen Layouts), geprüft bei jedem Refresh. Eine unsichtbare Sperre
-- über dem Baustein zeigt dann weiter den Tooltip samt Grund (LT-655): disabledTip (Locale-Key) oder "Erst „X“
-- einschalten" für die erste ausgeschaltete Einstellung aus requires (Liste von Schlüsseln, OptionsBuilder.Requires).
-- Einklappbare Abschnitte zeigen eingeklappt, wie viele ihrer Schalter an sind; Vorschau-Knöpfe (AddPreviewButton)
-- schalten an und aus und enden beim Wechsel von Reiter oder Unterseite und beim Schließen.
-- Tooltips: Text aus L["<LABEL>_TIP"] (fehlt er, gibt es keinen Tooltip), Titel = Beschriftung.
-- Unterseiten (AddSubPage ... FinishSubPages): stehen eingerückt unter ihrer Seite in der Navigation; je Eintrag
-- eine eigene Unterseite mit denselben Bausteinen (Abschnitte, Schalter in zwei Spalten, ...). Gruppen der Navigation:
-- options.groups = { { label = Locale-Key, pages = { Seiten-Keys }, rest = true (alle übrigen) }, ... }, options.pinned
-- = Seiten-Keys, die ganz unten stehen (ohne Angabe: eine Liste in der Reihenfolge der Seiten).
-- Breite: die zwei Schalter-Spalten und Auswahlzeilen bestimmen sie (fitWidth),
-- damit längere Sprachen (fr/es) passen; Höhe: längste Seite bzw. Unterseite plus Buttons unten (Finish).
-- Suche (oben links): jeder Baustein, jede Überschrift, Seite und Unterseite kommt in einen Suchindex (Beschriftung
-- und Tooltip-Text in der gewählten Sprache); ein Treffer zeigt Reiter und Unterseite, scrollt hin und hebt ihn kurz
-- hervor. Gesucht wird nur beim Tippen (linear über alle Einträge, ein paar hundert). Reihenfolge (LT-634): Beschriftung
-- am Wortanfang, Beschriftung im Wort, Tooltip; erst bei weniger als SEARCH.FUZZY_BELOW Treffern auch Beschriftungen mit
-- Tippfehler (Editierabstand). Pfeiltasten wählen, Enter springt, das erste Esc leert, das zweite schließt; das leere
-- Feld zeigt die letzten gewählten Treffer (db.optionsWindows, nicht im Profil).
-- Zeilen (Roadmap 402, 405, 406): jeder Add*-Aufruf ist ein Eintrag seiner Seite (Höhe, Anker, Widgets, Abschnitt).
-- visible(db) optional bei Reglern, Auswahlzeilen, Auswahllisten, Knöpfen, Eingaben, Schaltern (AddToggles): false = ganz ausgeblendet
-- (statt ausgegraut, wenn der Baustein für die aktuelle Auswahl keinen Sinn hat); geprüft bei jedem Refresh.
-- Ausgeblendete Einträge (advanced = true im Modus "Einfach", visible false, eingeklappter Abschnitt) verschieben die folgenden um
-- ihre Höhe nach oben (relayout); Unterseiten ohne sichtbaren Eintrag fallen aus der Seitenleiste.
-- Zurücksetzen je Seite oder Unterseite: Bausteine mit setting (Schlüssel in den Einstellungen) oder reset = { get, set, default } liefern,
-- was der Knopf "Seite zurücksetzen (n)" im Seitenkopf zurücksetzt (Rückfrage, danach "Rückgängig").
-- Zurücksetzen je Einstellung: weicht ein Baustein vom Standard ab, steht ein kleines Symbol hinter ihm (Tooltip nennt den
-- Standard); Klick darauf oder Rechtsklick auf den Baustein setzt nur ihn zurück. Der Platz dafür ist immer reserviert.
-- Fenster (LT-654): Größe am Griff unten rechts ziehbar (nie schmaler als fitWidth, höchstens MAX_PANEL_WIDTH x
-- maxPanelHeight); Größe, Position und zuletzt gezeigte Seite stehen in db.optionsWindows[Fenstername] (nicht im Profil)
-- und gelten ab dem ersten Refresh nach /reload.
-- Look (DESIGN.md): das Fenster nutzt immer den neutralen Look (Theme.NEUTRAL: Panel #08080a deckend, Rahmen #555,
-- Knöpfe #1d1d1d), unabhängig vom HUD-Preset; Akzent und Schrift kommen aus dem Preset. Raster 4/8/16: Zeilen 28,
-- Abschnittskopf 32 in Schrift "heading", Gruppenabstand 16; Regler höchstens 280 breit, Knöpfe so breit wie ihr Text,
-- Fußknöpfe rechtsbündig.
-- Anbindung an das Addon (Sprache, Einstellungen, Chat) über einen host (OptionsBuilder.New({ host }), Toggle);
-- ohne Angabe gilt Level Time (DEFAULT_HOST).
LevelTimerCore.Define("OptionsBuilder", function(_, ns)
  local Widgets = ns.Widgets

  local OptionsBuilder = {}
  ns.OptionsBuilder = OptionsBuilder

  -- host = { L = Texte, db() -> Einstellungen, set(key, value), apply(), default(key) -> Standardwert,
  --          copy(value) -> Kopie eines Werts (Rückgängig), print(message) }
  local DEFAULT_HOST = {
    L = ns.L,
    db = function() return ns.db end,
    set = function(key, value) ns.Set(key, value) end,
    apply = function() ns.ApplySettings() end,
    default = function(key) return ns.SettingDefault(key) end,
    copy = function(value) return ns.CopyValue(value) end,
    print = function(message) ns.Print(message) end,
  }
  OptionsBuilder.DEFAULT_HOST = DEFAULT_HOST
  local staticL = DEFAULT_HOST.L  -- statische Helfer (Localized); im Fenster gilt host.L

  -- Einstellungen V2 (LT-796, docs/clickdummy/project/OptionsV2.dc.html): links eine Navigation (Suche, Seiten in Gruppen,
  -- die gezeigte Seite klappt ihre Unterseiten auf, unten der Schalter "Erweitert"), rechts ein fester Seitenkopf und
  -- darunter der scrollende Inhalt; Abschnitte sind Karten. Konstanten in einer Tabelle: OptionsBuilder.New darf in Lua
  -- 5.1 höchstens 60 Upvalues haben.
  local V2 = {}
  V2.NAV_WIDTH = 232          -- Navigation links
  V2.NAV_PAD = 12             -- Rand der Navigation um Suche, Liste und Schalter
  V2.NAV_ROW = Widgets.ROW_COMPACT  -- Zeile der Navigation (Seite, Unterseite)
  V2.NAV_INDENT = 12          -- Unterseiten stehen eingerückt unter ihrer Seite
  V2.NAV_GROUP_ROW = 24       -- Gruppenüberschrift
  V2.NAV_SCROLLBAR = 16       -- Platz der Bildlaufleiste rechts in der Navigation
  V2.NAV_LABEL_RESERVE = 40   -- Eintrag der Navigation: Symbol 16, Abstand 4 und Rand für Punkt und Luft
  V2.PAGE_HEADER = 56         -- Seitenkopf: Pfad, Titel, Seite zurücksetzen
V2.HITS_DIM = 0.4 -- Eintrag der Navigation ohne Suchtreffer
  V2.CARD_X = Widgets.CARD_PADDING   -- Rand der Karte zum Seitenrand
  V2.PAGE_X = 2 * Widgets.CARD_PADDING  -- Inhalt von Karten und Seite: Kartenrand plus Karten-Padding
  V2.CARD_BOTTOM = Widgets.CARD_PADDING  -- Luft unter dem letzten Baustein einer Karte
  V2.ROUND_MASK = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"  -- macht den Geändert-Punkt der Navigation rund
  V2.SECTION_TOGGLE = 16  -- Plus/Minus rechts im Kopf einklappbarer Abschnitte
  V2.SECTION_TOGGLE_TEXTURE = {
    collapsed = "Interface\\Buttons\\UI-PlusButton-Up", expanded = "Interface\\Buttons\\UI-MinusButton-Up",
  }
  V2.MIN_HEIGHT = 560         -- die Navigation soll ohne Bildlauf Platz haben
  V2.HEADER_TOP = Widgets.HEADER_HEIGHT  -- Fensterkopf; darunter beginnen Navigation und Seitenkopf
  local MIN_WIDTH = 320
  local MARGIN = Widgets.WINDOW_PAD_X
  local CONTENT_TOP = -(V2.HEADER_TOP + V2.PAGE_HEADER + 8)
  local FOOTER_GAP = 8         -- Abstand zwischen Reiterinhalt und den Buttons unten
  local MIN_COLUMN_WIDTH = 144
  local SCROLL_TOP = CONTENT_TOP + 8  -- Oberkante des scrollbaren Bereichs unter dem Seitenkopf
  local SCROLL_STEP = 40               -- Pixel je Mausrad-Raste
  local MAX_SCREEN_FRACTION = 0.9      -- höher als dieser Anteil des Bildschirms wird das Fenster nicht
  local MAX_PANEL_HEIGHT = 680         -- und nie höher als DESIGN.md erlaubt; der Inhalt scrollt
  local MAX_PANEL_WIDTH = 1000         -- breiter zieht der Griff nicht (DESIGN.md "groß"), außer die Texte brauchen es
  local MIN_PANEL_HEIGHT = 300         -- kleiner zieht der Griff nicht
  local BUTTON_ROW_GAP = 8          -- Abstand zwischen Buttons einer Zeile
  local BUTTON_ROW_MIN_WIDTH = 60
  local BUTTON_TEXT_PADDING = Widgets.BUTTON_TEXT_PADDING  -- Rand im Button links und rechts zusammen
  local FOOTER_COLUMN_GAP = 8     -- Abstand zwischen den beiden Button-Spalten unten
  local COLUMN_GAP = 12        -- Mindestabstand zwischen einer Beschriftung und der rechten Spalte
  -- Raster 4 / 8 / 16 (DESIGN.md): Zeilen 28 (Controls kompakt), Abschnittskopf 32, Gruppenabstand 16
  local ROW_SECTION = Widgets.SECTION_HEADER_LARGE_HEIGHT
  local ROW_CHECKBOX = Widgets.ROW_COMPACT
  -- Regler 32 (Beschriftung + Balken) plus 12 Luft: der Griff ragt über den Balken hinaus und darf die nächste Zeile
  -- nicht berühren; kleiner würde der Regler beschnitten
  local ROW_SLIDER = 44
  local MIN_LABEL_COLUMN = 96  -- Mindestbreite der gemeinsamen Beschriftungsspalte eines Abschnitts
  local SLIDER_VALUE_GAP = 12  -- Mindestabstand zwischen Regler-Beschriftung und Wert
  local ROW_CHOOSER = 28
  local SECTION_GAP = 2 * Widgets.CARD_PADDING  -- Karten-Padding unten plus Abstand zur nächsten Karte (je 12)
  local MAX_CHOOSER_TABS = 4   -- mehr Möglichkeiten zeigt AddChooser als Auswahlliste (AddDropdown) statt als Reiter
  -- Auswahlpfeil-Konstanten in einer Tabelle: OptionsBuilder.New darf in Lua 5.1 höchstens 60 Upvalues haben
  local DROPDOWN = {}
  DROPDOWN.ARROW = "Interface\\Buttons\\Arrow-Down-Up"
  DROPDOWN.ARROW_SIZE = 14
  DROPDOWN.ARROW_INSET = 6
  -- Abstand über der ersten Auswahlliste einer Folge: der Knopf ist höher als die Beschriftung und ragte sonst in die
  -- Schalterzeile darüber (Hauptfenster > Fenster: XP-Balken / Sichtbarkeit)
  DROPDOWN.RUN_GAP = 8
  local DISABLED_ALPHA = 0.4   -- ausgegraute Bausteine (enabled(db) == false)

  -- Bausteine nach enabled(db) bedienbar oder ausgegraut; ohne enabled immer bedienbar
  local function applyEnabled(enabled, db, ...)
    if not enabled then return end
    local on = enabled(db) and true or false
    for index = 1, select("#", ...) do
      local widget = select(index, ...)
      widget:SetAlpha(on and 1 or DISABLED_ALPHA)
      widget:EnableMouse(on)
    end
  end
  local TEXT_INPUT_WIDTH = 120 -- Standardbreite eines Eingabefelds (AddTextInput)
  OptionsBuilder.WIDTH_FILL = "fill"  -- AddTextInput: Feld bis zum rechten Rand
  OptionsBuilder.TEXT_INPUT_BORDER = 6  -- InputBoxTemplate zeichnet seinen Rand links außerhalb (Vorlage, kein Raster)
  local TEXT_INPUT_BORDER = OptionsBuilder.TEXT_INPUT_BORDER
  -- Suche-Konstanten in einer Tabelle: OptionsBuilder.New darf in Lua 5.1 höchstens 60 Upvalues haben
  local SEARCH = {}
  SEARCH.HEIGHT = Widgets.ROW_COMPACT  -- Suchfeld oben in der Navigation
  SEARCH.MIN_CHARS = 2       -- kürzere Eingaben suchen nicht (zu viele Treffer)
  SEARCH.MAX_RESULTS = 30    -- so viele Treffer listet die Ergebnisliste, der Rest als "... und n weitere"
  SEARCH.FUZZY_BELOW = 3     -- weniger genaue Treffer: auch Beschriftungen mit Tippfehler
  SEARCH.FUZZY_MIN_CHARS = 4 -- kürzere Eingaben suchen nicht unscharf (zu beliebig)
  SEARCH.FUZZY_LONG = 7      -- ab dieser Länge sind zwei Tippfehler erlaubt, sonst einer
  SEARCH.RECENT = 5          -- so viele zuletzt gewählte Treffer zeigt das leere Feld
  SEARCH.ROW = 24
  SEARCH.PADDING = 8
  SEARCH.RESULTS_TOP = -(V2.HEADER_TOP + V2.NAV_PAD + SEARCH.HEIGHT + Widgets.LINE_GAP)  -- Liste unter dem Suchfeld
  SEARCH.WHERE_GAP = 12     -- Abstand zwischen Beschriftung und "Reiter > Unterseite" in der Ergebnisliste
  -- Hervorhebung-Konstanten in einer Tabelle: OptionsBuilder.New darf in Lua 5.1 höchstens 60 Upvalues haben
  local HIGHLIGHT = {}
  HIGHLIGHT.PADDING = 4      -- Rand der Hervorhebung um einen gefundenen Baustein
  HIGHLIGHT.SECONDS = 2
  HIGHLIGHT.ALPHA = 0.3
  local RESET_BUTTON_MIN_WIDTH = 80  -- "Seite zurücksetzen" und "Rückgängig" im Seitenkopf
  local COLLAPSED_MARK, EXPANDED_MARK = "+", "-"  -- vor der Zeile "Erweitert (n)"
  local NAV_DOT_SIZE = 6  -- Punkt an Reitern und Unterseiten, deren Einstellungen vom Standard abweichen
  -- Geändert-Markierung-Konstanten in einer Tabelle: OptionsBuilder.New darf in Lua 5.1 höchstens 60 Upvalues haben
  local CHANGED = {}
  CHANGED.ICON = "Interface\\Buttons\\UI-RefreshButton"  -- "geändert": in allen Clients vorhanden
  CHANGED.SIZE = 16
  CHANGED.GAP = 4
  CHANGED.SPACE = CHANGED.GAP + CHANGED.SIZE  -- immer reserviert, damit nichts springt

  -- Für eigene Bausteine des Fensters (z.B. Profil-Liste)
  OptionsBuilder.MARGIN = V2.PAGE_X  -- linker Rand der Bausteine auf einer Seite
  OptionsBuilder.BUTTON_HEIGHT = Widgets.ROW_COMPACT
  OptionsBuilder.ROW_BUTTON = OptionsBuilder.BUTTON_HEIGHT + Widgets.GROUP_GAP  -- Button plus Abstand zur nächsten Zeile
  OptionsBuilder.CHOOSER_TAB_GAP = 8
  local ROW_BUTTON = OptionsBuilder.ROW_BUTTON
  local BUTTON_HEIGHT = OptionsBuilder.BUTTON_HEIGHT
  local CHOOSER_TAB_GAP = OptionsBuilder.CHOOSER_TAB_GAP

  -- Schalter für eine Einstellung; available() optional (z.B. nur in WoW Forever), host optional (Standard: Level Time)
  function OptionsBuilder.Toggle(label, key, available, host)
    host = host or DEFAULT_HOST
    return {
      label = label,
      get = function(db) return db[key] end,
      set = function(checked) host.set(key, checked) end,
      available = available,
      setting = key,  -- Zurücksetzen je Unterseite
    }
  end

  -- Baustein nur bedienbar, wenn eine (mode "any") bzw. alle (mode "all") Einstellungen an sind; requires nennt sie
  -- für den Tooltip des gesperrten Bausteins
  function OptionsBuilder.Requires(definition, mode, settings)
    definition.requires = settings
    definition.enabled = function(db)
      for _, setting in ipairs(settings) do
        local on = db[setting] and true or false
        if on == (mode == "any") then return on end
      end
      return mode ~= "any"
    end
    return definition
  end

  -- Zurücksetzen eines Bausteins: Schlüssel in den Einstellungen (Standard aus host.default) oder eigene Funktionen
  -- reset = { get() -> Wert, set(Wert), default() -> Wert }. Liste, da ein Baustein mehrere Einstellungen tragen kann.
  local function resetsOf(definition, host)
    local list = {}
    if not definition then return list end
    local keys = definition.resetKeys or (definition.setting and { definition.setting }) or {}
    for _, key in ipairs(keys) do
      table.insert(list, {
        get = function() return host.copy(host.db()[key]) end,
        set = function(value) host.db()[key] = value end,
        default = function() return host.default(key) end,
        apply = host.apply,  -- das Addon, dem die Einstellung gehört (nicht nur der Fensterbesitzer)
      })
    end
    if definition.reset then table.insert(list, definition.reset) end
    return list
  end

  -- Gleicher Wert; Tabellen (z.B. minimap) inhaltlich verglichen
  local function sameValue(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for key, value in pairs(a) do
      if not sameValue(value, b[key]) then return false end
    end
    for key in pairs(b) do
      if a[key] == nil then return false end
    end
    return true
  end

  -- Editierabstand (Levenshtein) bis limit; darüber limit + 1 (bricht früh ab)
  local function editDistance(a, b, limit)
    if math.abs(#a - #b) > limit then return limit + 1 end
    local previous = {}
    for j = 0, #b do previous[j] = j end
    for i = 1, #a do
      local current = { [0] = i }
      local best = i
      for j = 1, #b do
        local cost = a:byte(i) == b:byte(j) and 0 or 1
        current[j] = math.min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost)
        best = math.min(best, current[j])
      end
      if best > limit then return limit + 1 end
      previous = current
    end
    return previous[#b]
  end

  -- Steht needle am Anfang eines Worts von text (beides klein)?
  local function atWordStart(text, needle)
    local position = text:find(needle, 1, true)
    while position do
      if position == 1 or text:sub(position - 1, position - 1):match("[%s%p]") then return true end
      position = text:find(needle, position + 1, true)
    end
    return false
  end

  local function wordsOf(text)
    local words = {}
    for word in text:gmatch("[^%s%p]+") do table.insert(words, word) end
    return words
  end

  -- Ein Suchwort steht in text oder ein Wort von text beginnt fast wie es (Tippfehler; kurze Suchwörter nur genau)
  local function wordMatches(words, text, needle)
    if text:find(needle, 1, true) then return true end
    if #needle < SEARCH.FUZZY_MIN_CHARS then return false end
    local limit = #needle >= SEARCH.FUZZY_LONG and 2 or 1
    for _, word in ipairs(words) do
      if #word >= #needle - limit and editDistance(needle, word:sub(1, #needle), limit) <= limit then return true end
    end
    return false
  end

  -- Jedes Suchwort passt (genau oder mit Tippfehler) zu text
  local function fuzzyMatch(text, needle)
    local words = wordsOf(text)
    for _, part in ipairs(wordsOf(needle)) do
      if not wordMatches(words, text, part) then return false end
    end
    return true
  end

  local function isChanged(resets)
    for _, reset in ipairs(resets) do
      if not sameValue(reset.get(), reset.default()) then return true end
    end
    return false
  end

  -- Text aus den Locales zum Zeitpunkt der Anzeige (Sprachwechsel live)
  function OptionsBuilder.Localized(key)
    return function() return staticL[key] end
  end

  -- Neues Fenster: options = { name (globaler Frame-Name), alpha, title() -> Text, host (optional, siehe DEFAULT_HOST),
  --   hideSingleTab (optional: bei nur einer Seite keine Reiterzeile) }
  function OptionsBuilder.New(options)
    local builder = {}
    local host = options.host or DEFAULT_HOST
    local L = host.L

    local panel = Widgets.CreatePanel(options.name, options.alpha, true)  -- immer neutraler Look (DESIGN.md)
    panel:SetWidth(MIN_WIDTH)  -- wächst mit den Texten der gewählten Sprache (fitWidth)
    panel:SetPoint("CENTER")
    panel:SetFrameStrata("DIALOG")
    panel:SetScript("OnDragStart", panel.StartMoving)
    panel:Hide()
    table.insert(UISpecialFrames, options.name)  -- mit ESC schließen
    builder.panel = panel

    -- Fensterkopf wie bei allen Fenstern: Titel links, rechts Schließen, davor Suchfeld und Schalter "Erweitert"
    local windowHeader = Widgets.CreateWindowHeader(panel, "")
    local title = windowHeader.title
    title:SetFontObject(ns.Theme.Font("heading"))  -- DESIGN.md: Fenstertitel 16

    -- { run(db), owner }: owner = Seite oder Unterseite, auf der das Steuerelement steht (nil = immer sichtbar: Reiter,
    -- Fuß-Buttons). Bei offenem Fenster aktualisiert ein Apply nur die sichtbaren (Roadmap 395); verborgene Seiten
    -- merken sich das (stale) und holen es beim Umschalten nach.
    local refreshers = {}
    local stale = {}          -- [owner] = true: Einstellungen geändert, während die Seite verborgen war
    local toggleCells = {}    -- { checkbox, column, y } aller Schalter; Spaltenbreite setzt fitWidth
    local chooserRows = {}    -- { label, tabs, minWidth } je Auswahlzeile; Breite prüft fitWidth
    local page                -- Seite, auf der die Bausteine gerade anlegen
    local wantedHeight        -- Höhe der längsten Seite (Finish); begrenzt auf maxPanelHeight

    -- Gespeicherter Zustand des Fensters (Größe, Position, Seite); nil vor dem Login
    local function windowState()
      local db = host.db()
      if not db then return nil end
      db.optionsWindows = db.optionsWindows or {}
      db.optionsWindows[options.name] = db.optionsWindows[options.name] or {}
      return db.optionsWindows[options.name]
    end
    local stateRestored = false  -- erst nach dem Wiederherstellen wird die gezeigte Seite gespeichert

    local function addRefresher(refresh, owner)
      table.insert(refreshers, { run = refresh, owner = owner })
    end

    function builder.OnRefresh(refresh)
      addRefresher(refresh, page)
    end
    local onRefresh = builder.OnRefresh

    -- Texte, deren Breite fitWidth misst (Reiter, Schalter, Auswahlzeilen, Buttons): nur bei geändertem Text setzen;
    -- Messen und neu Anordnen (fitWidth) nur, wenn sich mindestens einer geändert hat (Sprachwechsel, Werte in
    -- Beschriftungen), nicht bei jeder Einstellungsänderung. true = Text hat sich geändert.
    local measuredTexts = {}  -- [Widget] = zuletzt gesetzter Text
    local layoutStale = true
    local function setMeasuredText(widget, method, text)
      if measuredTexts[widget] == text then return false end
      measuredTexts[widget] = text
      widget[method](widget, text)
      layoutStale = true
      return true
    end

    -------------------------------------------------------------------------
    -- Navigation links und Seitenkopf (V2). Die Einträge legen AddPage/AddSubPage an, layoutNav ordnet sie; je Seite ein
    -- scrollender Inhalt, Steuerelemente hängen an ihrer Seite
    -------------------------------------------------------------------------
    local nav = { groupLabels = {}, bottomInset = V2.NAV_PAD, listWidth = V2.NAV_WIDTH - Widgets.GROUP_GAP - V2.NAV_SCROLLBAR }
    nav.frame = CreateFrame("Frame", nil, panel)
    nav.frame:SetWidth(V2.NAV_WIDTH)
    nav.frame:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -V2.HEADER_TOP)
    nav.frame:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT")
    nav.divider = nav.frame:CreateTexture(nil, "ARTWORK")
    nav.divider:SetWidth(1)
    nav.divider:SetPoint("TOPRIGHT", nav.frame, "TOPRIGHT")
    nav.divider:SetPoint("BOTTOMRIGHT", nav.frame, "BOTTOMRIGHT")
    nav.scroll = Widgets.CreateScrollArea(nav.frame, { step = SCROLL_STEP, top = 0 })
    nav.content = CreateFrame("Frame", nil, nav.scroll)
    nav.content:SetSize(nav.listWidth, 1)
    nav.scroll:SetScrollChild(nav.content)
    local function anchorNavScroll()
      nav.scroll:ClearAllPoints()
      nav.scroll:SetPoint("TOPLEFT", nav.frame, "TOPLEFT", Widgets.GROUP_GAP,
        -(V2.NAV_PAD + SEARCH.HEIGHT + Widgets.GROUP_GAP))
      nav.scroll:SetPoint("BOTTOMRIGHT", nav.frame, "BOTTOMRIGHT", -V2.NAV_SCROLLBAR, nav.bottomInset)
    end
    anchorNavScroll()

    -- Seitenkopf: Pfad (Gruppe oder Seite), Titel, rechts "Seite zurücksetzen (n)" und "Rückgängig" (createHeaderButtons)
    local pageHeader = CreateFrame("Frame", nil, panel)
    pageHeader:SetHeight(V2.PAGE_HEADER)
    pageHeader:SetPoint("TOPLEFT", panel, "TOPLEFT", V2.NAV_WIDTH, -V2.HEADER_TOP)
    pageHeader:SetPoint("TOPRIGHT", panel, "TOPRIGHT", 0, -V2.HEADER_TOP)
    pageHeader.path = pageHeader:CreateFontString(nil, "OVERLAY", ns.Theme.Font("note"))
    pageHeader.path:SetPoint("TOPLEFT", V2.PAGE_X, -Widgets.SECTION_GAP + Widgets.LINE_GAP)
    pageHeader.title = pageHeader:CreateFontString(nil, "OVERLAY", ns.Theme.Font("heading"))
    pageHeader.title:SetPoint("TOPLEFT", V2.PAGE_X, -(Widgets.SECTION_GAP + Widgets.GROUP_GAP + Widgets.LINE_GAP))
    pageHeader.title:SetJustifyH("LEFT")
    pageHeader.line = pageHeader:CreateTexture(nil, "ARTWORK")
    pageHeader.line:SetHeight(1)
    pageHeader.line:SetPoint("BOTTOMLEFT")
    pageHeader.line:SetPoint("BOTTOMRIGHT")

    -- Trenner und Pfad in den Farben des Themes (Preset-Wechsel zeigt sich beim nächsten Refresh), Gruppentexte der Navigation
    addRefresher(function()
      for _, text in ipairs(nav.groupLabels) do
        if text.group then text:SetText(L[text.group.label]) end
      end
      local c = ns.Theme.COLORS
      nav.divider:SetColorTexture(c.divider[1], c.divider[2], c.divider[3], 1)
      pageHeader.line:SetColorTexture(c.divider[1], c.divider[2], c.divider[3], 1)
      pageHeader.path:SetTextColor(c.note[1], c.note[2], c.note[3])
    end, nil)

    local pages = {}          -- { key, tabButton, frame, bottom } in Reihenfolge
    -- options.hideSingleTab: bei genau einer Seite kein Eintrag für sie in der Navigation (nur ihre Unterseiten, Finish)
    local tabsHidden = false
    local nextRowY = CONTENT_TOP
    local sidebars = {}       -- { startY, entries = { { button, frame, bottom } } } je Seite mit Unterseiten
    local sidebar             -- Seitenleiste, deren Unterseiten gerade angelegt werden
    local currentTab, currentSub  -- Reiter und Unterseite der Bausteine, die gerade angelegt werden (Suchindex)
    local shownTab            -- gezeigter Reiter; bleibt beim Schließen erhalten (zuletzt offene Seite)

    local catchUp  -- unten definiert: verborgene Seiten nachholen, die jetzt sichtbar sind
    local layoutNav, updateHeader  -- unten definiert: Einträge der Navigation anordnen, Seitenkopf aktualisieren
    local placeFooter  -- unten definiert: Fußknöpfe anordnen (je Reiter verschieden sichtbar)

    -------------------------------------------------------------------------
    -- Einträge je Seite: { owner, startY, height, anchors = { { widget, y, stretch } }, widgets, section, advanced,
    -- resets, cells (Schalter), shift (aktueller Versatz nach oben), hidden }
    -------------------------------------------------------------------------
    local itemsOf = {}           -- [Seite] = { Eintrag, ... } in Reihenfolge
    local currentItem            -- Eintrag, der gerade angelegt wird
    local sectionOf = {}         -- [Seite] = Abschnitts-Eintrag, unter dem neue Einträge landen
    local sectionHeaders = {}    -- [Seite] = { header, labelKey, hints } des letzten Abschnitts (AddHint)
    local pendingHints = {}      -- [Seite] = Hinweis-Schlüssel vor dem ersten Abschnitt
    local collapsed = {}         -- [Abschnitts-Eintrag] = true: eingeklappt (nur bis /reload)
    local advancedOpen = {}      -- [Abschnitts-Eintrag] = true: seine erweiterten Bausteine sind aufgeklappt (bis /reload)
    local openPlainCard          -- unten definiert: Karte ohne Kopf für Bausteine vor dem ersten Abschnitt
    local closeSection           -- unten definiert: Zeile "Erweitert (n)" am Ende eines Abschnitts anlegen

    -- Anzahl der Einstellungen einer Seite, die vom Standard abweichen (Punkt am Reiter, "Standard (n)")
    local function changedCount(owner)
      local count = 0
      if not host.db() then return 0 end  -- vor dem Login gibt es keine Einstellungen
      for _, item in ipairs(itemsOf[owner] or {}) do
        for _, reset in ipairs(item.resets) do
          if not sameValue(reset.get(), reset.default()) then count = count + 1 end
        end
      end
      return count
    end

    -- Kleiner goldener Punkt oben rechts am Reiter oder Eintrag der Seitenleiste (ändert die Breite nicht)
    local function createNavDot(button)
      local dot = button:CreateTexture(nil, "OVERLAY")
      dot:SetSize(NAV_DOT_SIZE, NAV_DOT_SIZE)
      dot:SetColorTexture(unpack(ns.Theme.COLORS.accent))
      dot:SetPoint("RIGHT", button, "RIGHT", -8, 0)
      -- rund wie im Klickdummy: ein eckiger Fleck oben rechts sah aus wie ein Darstellungsfehler
      local mask = button:CreateMaskTexture()
      mask:SetTexture(V2.ROUND_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
      mask:SetAllPoints(dot)
      dot:AddMaskTexture(mask)
      dot:Hide()
      return dot
    end

    -- Abweichungen auf einem Reiter: seine Seite und alle Unterseiten
    local function tabChangedCount(tab)
      local count = changedCount(tab.frame)
      for _, bar in ipairs(sidebars) do
        if bar.tab == tab then
          for _, entry in ipairs(bar.entries) do count = count + changedCount(entry.frame) end
        end
      end
      return count
    end

    local function beginItem(definition, isSection)
      if not isSection and page and not sectionOf[page] then openPlainCard() end
      local item = {
        owner = page, startY = nextRowY, anchors = {}, widgets = {}, shift = 0, placedShift = 0, hidden = false,
        advanced = definition and definition.advanced or false, visible = definition and definition.visible,
        resets = resetsOf(definition, definition and definition.host or host),
        section = not isSection and sectionOf[page] or nil, isSection = isSection,
      }
      itemsOf[page] = itemsOf[page] or {}
      table.insert(itemsOf[page], item)
      if isSection then sectionOf[page] = item end
      currentItem = item
      return item
    end

    local function endItem()
      currentItem.height = currentItem.startY - nextRowY
      currentItem = nil
    end

    -- Widget gehört zum laufenden Eintrag (wird mit ihm aus- und eingeblendet)
    local function track(widget)
      if currentItem then table.insert(currentItem.widgets, widget) end
      return widget
    end

    local function savePage()
      local state = stateRestored and windowState()
      if state then state.tab, state.sub = builder.CurrentPage() end
    end

    local stopPreviews  -- unten definiert: laufende Vorschauen beenden

    -- Feste Seitenfelder (builder.SetSidePanel): rechts neben dem Scrollbereich, nur solange ihre Seite sichtbar ist; der
    -- Scrollbereich und die Inhaltsbreite des Reiters schrumpfen um die Breite des gezeigten Felds
    local sidePanels = {}  -- { owner = Seiten-Rahmen, tab, width, frame }
    local layoutDone = false  -- Finish hat die Scrollbereiche verankert
    local scrollBottomInset = 0

    local function layoutSidePanels()
      if not layoutDone then return end
      for _, tab in ipairs(pages) do tab.sideWidth = 0 end
      for _, side in ipairs(sidePanels) do
        local visible = side.owner:IsVisible()
        side.frame:SetShown(visible)
        if visible then side.tab.sideWidth = side.width end
      end
      for _, tab in ipairs(pages) do
        tab.scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -tab.sideWidth, scrollBottomInset)
        tab.frame:SetWidth(panel:GetWidth() - V2.NAV_WIDTH - tab.sideWidth)
      end
    end

    local function showPage(selected)
      stopPreviews()
      shownTab = selected
      if placeFooter then placeFooter() end
      for _, entry in ipairs(pages) do
        entry.scroll:SetShown(entry == selected)
        entry.tabButton:SetActive(entry == selected)
      end
      layoutSidePanels()
      layoutNav()
      updateHeader()
      savePage()
      catchUp()
    end

    -- Seite nach oben scrollen bzw. so weit, dass die Zeile y oben steht (Inhalt in Fensterkoordinaten, s. AddPage)
    local function scrollTo(tab, y)
      tab.scroll:ScrollTo(-SCROLL_TOP + (CONTENT_TOP - (y or CONTENT_TOP)))
    end

    -- Unterseite wählen; der Reiter springt nach oben, weil Unterseiten verschieden lang sind
    local function showSubPage(bar, selected)
      stopPreviews()
      bar.shown = selected
      for _, entry in ipairs(bar.entries) do
        entry.frame:SetShown(entry == selected)
        entry.button:SetActive(entry == selected)
      end
      layoutNav()
      updateHeader()
      layoutSidePanels()
      scrollTo(bar.tab)
      savePage()
      catchUp()
    end

    -- Reiter oder Unterseite nach dem Locale-Key zeigen (z.B. "Einstellungen" einer Anzeige im Edit-Modus); eine
    -- Unterseite zeigt auch ihren Reiter. false = unbekannt
    function builder.ShowPage(labelKey)
      for _, entry in ipairs(pages) do
        if entry.key == labelKey then
          showPage(entry)
          return true
        end
      end
      for _, bar in ipairs(sidebars) do
        for _, entry in ipairs(bar.entries) do
          if entry.key == labelKey then
            showPage(bar.tab)
            showSubPage(bar, entry)
            return true
          end
        end
      end
      return false
    end

    -- Gezeigter Reiter und, falls er Unterseiten hat, die gezeigte Unterseite (Locale-Keys)
    function builder.CurrentPage()
      if not shownTab then return nil end
      for _, bar in ipairs(sidebars) do
        if bar.tab == shownTab then return shownTab.key, bar.shown and bar.shown.key end
      end
      return shownTab.key
    end

    -- Alle Reiter und Unterseiten als { tab = Key, sub = Key oder nil } in Fensterreihenfolge (Tests, Suche)
    function builder.PageKeys()
      local list = {}
      for _, tab in ipairs(pages) do
        local bar
        for _, candidate in ipairs(sidebars) do
          if candidate.tab == tab then bar = candidate end
        end
        if bar then
          for _, entry in ipairs(bar.entries) do table.insert(list, { tab = tab.key, sub = entry.key }) end
        else
          table.insert(list, { tab = tab.key })
        end
      end
      return list
    end

    -------------------------------------------------------------------------
    -- Suchindex: { title() -> Text, tipKey, left/right (Ränder der Hervorhebung), parent, y, tab, sub, isPage }
    -------------------------------------------------------------------------
    local searchEntries = {}
    local localized = OptionsBuilder.Localized

    local function index(textOf, tipKey, left, right, y, cell)
      table.insert(searchEntries, {
        title = textOf, tipKey = tipKey, left = left, right = right or left, parent = page, y = y or nextRowY,
        tab = currentTab, sub = currentSub, item = currentItem, cell = cell,
      })
    end

    -- Aktuelle Zeile eines Treffers (Einträge können nach oben gerückt sein)
    local function entryY(entry)
      if entry.cell then return entry.cell.y end
      return entry.y + (entry.item and entry.item.shift or 0)
    end

    local function contains(text, needle)
      return text ~= nil and text:lower():find(needle, 1, true) ~= nil
    end

    -- Treffer zu query (Groß-/Kleinschreibung egal), je Rang in Fensterreihenfolge: Beschriftung am Wortanfang, im
    -- Wort, Tooltip-Text; bei weniger als SEARCH.FUZZY_BELOW Treffern danach Beschriftungen mit Tippfehler
    function builder.Search(query)
      local needle = strtrim(query or ""):lower()
      if needle == "" then return {} end
      local ranks = { {}, {}, {}, {} }
      local count = 0
      for _, entry in ipairs(searchEntries) do
        local label = (entry.title() or ""):lower()
        local rank
        if (entry.item and entry.item.visibleHidden) or (entry.cell and entry.cell.visibleHidden) then
          rank = nil  -- passt nicht zur aktuellen Auswahl: kein Treffer
        elseif label:find(needle, 1, true) then
          rank = atWordStart(label, needle) and 1 or 2
        elseif entry.tipKey and L[entry.tipKey] ~= entry.tipKey and contains(L[entry.tipKey], needle) then
          rank = 3
        elseif #needle >= SEARCH.FUZZY_MIN_CHARS and fuzzyMatch(label, needle) then
          rank = 4
        end
        if rank then
          table.insert(ranks[rank], entry)
          if rank < 4 then count = count + 1 end
        end
      end
      local found = {}
      for rank = 1, (count < SEARCH.FUZZY_BELOW) and 4 or 3 do
        for _, entry in ipairs(ranks[rank]) do table.insert(found, entry) end
      end
      return found
    end

    -- Wo ein Treffer liegt: "Reiter > Unterseite"
    function builder.WhereOf(entry)
      if entry.where then return entry.where() end
      local where = L[entry.tab.key]
      if entry.sub then where = where .. " > " .. L[entry.sub.key] end
      local section = entry.item and entry.item.section
      if section and section.title then where = where .. " · " .. section.title() end
      return where
    end

    -- Gefundenen Baustein kurz hervorheben: eine Fläche über ihm, nach HIGHLIGHT.SECONDS wieder weg
    local highlight = CreateFrame("Frame", nil, panel)
    highlight.texture = highlight:CreateTexture(nil, "OVERLAY")
    highlight.texture:SetAllPoints(highlight)
    highlight:Hide()
    local highlightToken = 0

    local function showHighlight(entry)
      highlight:SetParent(entry.parent)
      highlight:ClearAllPoints()
      highlight:SetPoint("TOPLEFT", entry.left, "TOPLEFT", -HIGHLIGHT.PADDING, HIGHLIGHT.PADDING)
      highlight:SetPoint("BOTTOMRIGHT", entry.right, "BOTTOMRIGHT", HIGHLIGHT.PADDING, -HIGHLIGHT.PADDING)
      local r, g, b = unpack(Widgets.COLORS.highlight)
      highlight.texture:SetColorTexture(r, g, b, HIGHLIGHT.ALPHA)
      highlight:Show()
      highlightToken = highlightToken + 1
      local token = highlightToken
      C_Timer.After(HIGHLIGHT.SECONDS, function()
        if token == highlightToken then highlight:Hide() end
      end)
    end

    -- Treffer zeigen: Reiter, Unterseite, Zeile oben im sichtbaren Bereich, kurz hervorgehoben
    local unhide  -- unten definiert: Eintrag sichtbar machen (Modus "Erweitert", Abschnitt aufklappen)

    function builder.Reveal(entry)
      unhide(entry)
      if entry.sub then builder.ShowPage(entry.sub.key) else showPage(entry.tab) end
      if entry.isPage then return end
      scrollTo(entry.tab, entryY(entry))
      showHighlight(entry)
    end

    function builder.Highlighted()
      return highlight:IsShown() and highlight or nil
    end

    -------------------------------------------------------------------------
    -- Suchfeld oben in der Navigation und Ergebnisliste darunter (über Navigation und Inhalt); Klick oder Enter zeigt den Treffer
    -------------------------------------------------------------------------
    -- Trefferzahl am Eintrag der Navigation (anstelle des Geändert-Punkts), Einträge ohne Treffer gedimmt; matches = nil: keine Suche
    local function setNavHits(matches)
      local perPage, perTab = {}, {}
      for _, found in ipairs(matches or {}) do
        if not found.isPage then
          local owner = found.sub or found.tab
          perPage[owner] = (perPage[owner] or 0) + 1
          perTab[found.tab] = (perTab[found.tab] or 0) + 1
        end
      end
      nav.hitsActive = matches ~= nil
      local function mark(button, owner, count)
        if not owner.hitsText then
          owner.hitsText = button:CreateFontString(nil, "OVERLAY", ns.Theme.Font("note"))
          owner.hitsText:SetPoint("RIGHT", button, "RIGHT", -8, 0)
          owner.hitsText:SetTextColor(unpack(ns.Theme.COLORS.accent))
        end
        owner.hitsText:SetText(count > 0 and tostring(count) or "")
        owner.hitsAlpha = (matches and count == 0) and V2.HITS_DIM or 1
        button:SetAlpha(owner.hitsAlpha)
        owner.updateDot()
      end
      for _, tab in ipairs(pages) do mark(tab.tabButton, tab, perTab[tab] or 0) end
      for _, bar in ipairs(sidebars) do
        for _, sub in ipairs(bar.entries) do mark(sub.button, sub, perPage[sub] or 0) end
      end
    end

    local searchBox = CreateFrame("EditBox", options.name .. "Search", panel, "InputBoxTemplate")
    searchBox:SetSize(V2.NAV_WIDTH - 2 * V2.NAV_PAD - TEXT_INPUT_BORDER, SEARCH.HEIGHT)
    searchBox:SetAutoFocus(false)
    searchBox:SetPoint("TOPLEFT", nav.frame, "TOPLEFT", V2.NAV_PAD + TEXT_INPUT_BORDER, -V2.NAV_PAD)
    local placeholder = searchBox:CreateFontString(nil, "OVERLAY", ns.Theme.Font("note"))
    placeholder:SetPoint("LEFT", 2, 0)
    placeholder:SetTextColor(unpack(Widgets.COLORS.muted))

    local results = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    results:SetFrameStrata("FULLSCREEN_DIALOG")
    results:SetPoint("TOPLEFT", V2.NAV_PAD, SEARCH.RESULTS_TOP)
    results:SetPoint("TOPRIGHT", -MARGIN, SEARCH.RESULTS_TOP)
    results:Hide()
    ns.Theme.RegisterPanel(results, 1, true)
    local resultRows = {}  -- angelegt bei Bedarf, höchstens SEARCH.MAX_RESULTS + 1 (Zeile "... und n weitere")
    local rowEntries = {}  -- [Zeilennummer] = Treffer; false = Zeile ohne Sprung ("nichts gefunden", "... weitere")
    local selected         -- mit den Pfeiltasten gewählte Zeile (Enter)

    local function clearSearch()
      searchBox:SetText("")
      searchBox:ClearFocus()
      placeholder:Show()
      results:Hide()
      setNavHits(nil)
    end

    -- Zuletzt gewählte Treffer (Tooltip-Key und Reiter, neuester zuerst): Bausteine ohne Tooltip-Key zählen nicht
    local function rememberResult(entry)
      local state = windowState()
      if not (state and entry.tipKey) then return end
      local recent = { { tip = entry.tipKey, tab = entry.tab.key } }
      for _, old in ipairs(state.recent or {}) do
        if #recent < SEARCH.RECENT and not (old.tip == entry.tipKey and old.tab == entry.tab.key) then
          table.insert(recent, old)
        end
      end
      state.recent = recent
    end

    local function recentEntries()
      local state = windowState()
      local list = {}
      for _, saved in ipairs(state and state.recent or {}) do
        for _, entry in ipairs(searchEntries) do
          if entry.tipKey == saved.tip and entry.tab.key == saved.tab then
            table.insert(list, entry)
            break
          end
        end
      end
      return list
    end

    -- Klick auf eine Zeile: Feld leeren, Treffer zeigen (Zeilen ohne Treffer tun nichts)
    local function openResult(rowIndex)
      local entry = rowEntries[rowIndex]
      if not entry then return end
      rememberResult(entry)
      clearSearch()
      builder.Reveal(entry)
    end

    local function paintSelection()
      for i, row in ipairs(resultRows) do row.selected:SetShown(i == selected) end
    end

    -- Pfeiltasten: nächste bzw. vorige Zeile mit Treffer, am Ende wieder von vorn
    local function moveSelection(step)
      local count = 0
      for i = 1, #rowEntries do
        if rowEntries[i] and resultRows[i]:IsShown() then count = i end
      end
      if count == 0 then return end
      selected = ((selected or (step > 0 and 0 or 1)) - 1 + step) % count + 1
      paintSelection()
    end

    -- Text mit den gefundenen Buchstaben in Gold
    local function marked(text, query)
      local position = query ~= "" and text:lower():find(query:lower(), 1, true)
      if not position then return text end
      local finish = position + #query - 1
      return text:sub(1, position - 1) .. ns.Theme.Hex("gold") .. text:sub(position, finish) .. "|r"
        .. text:sub(finish + 1)
    end

    local function resultRow(rowIndex)
      local row = resultRows[rowIndex]
      if row then return row end
      row = CreateFrame("Button", nil, results)
      row:SetHeight(SEARCH.ROW)
      row:SetPoint("TOPLEFT", SEARCH.PADDING, -SEARCH.PADDING - (rowIndex - 1) * SEARCH.ROW)
      row:SetPoint("TOPRIGHT", -SEARCH.PADDING, -SEARCH.PADDING - (rowIndex - 1) * SEARCH.ROW)
      row.where = row:CreateFontString(nil, "OVERLAY", ns.Theme.Font("note"))
      row.where:SetPoint("RIGHT")
      row.where:SetTextColor(unpack(Widgets.COLORS.muted))
      row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
      row.text:SetPoint("LEFT")
      row.text:SetPoint("RIGHT", row.where, "LEFT", -SEARCH.WHERE_GAP, 0)
      row.text:SetJustifyH("LEFT")
      local hover = row:CreateTexture(nil, "HIGHLIGHT")
      hover:SetAllPoints(row)
      local r, g, b = unpack(Widgets.COLORS.highlight)
      hover:SetColorTexture(r, g, b, HIGHLIGHT.ALPHA / 2)
      row.selected = row:CreateTexture(nil, "BACKGROUND")
      row.selected:SetAllPoints(row)
      row.selected:SetColorTexture(r, g, b, HIGHLIGHT.ALPHA / 2)
      row.selected:Hide()
      row:SetScript("OnClick", function() openResult(rowIndex) end)
      resultRows[rowIndex] = row
      return row
    end

    local matches = {}
    local function updateResults()
      local query = strtrim(searchBox:GetText() or "")
      placeholder:SetShown(query == "" and not searchBox:HasFocus())
      selected, rowEntries = nil, {}
      local recent = query == "" and searchBox:HasFocus()
      if #query < SEARCH.MIN_CHARS and not recent then
        matches = {}
        results:Hide()
        setNavHits(nil)
        return
      end
      matches = recent and recentEntries() or builder.Search(query)
      setNavHits(not recent and matches or nil)
      if recent and #matches == 0 then
        results:Hide()
        return
      end
      -- nicht unter den Fensterrand: so viele Zeilen, wie unter das Suchfeld passen (eine bleibt für "... weitere")
      local height = panel:GetHeight() or 0
      local room = height > 0 and math.floor((height + SEARCH.RESULTS_TOP - MARGIN - 2 * SEARCH.PADDING) / SEARCH.ROW) - 1
        or SEARCH.MAX_RESULTS
      local shown = math.min(#matches, SEARCH.MAX_RESULTS, math.max(1, room))
      for i = 1, shown do
        local row = resultRow(i)
        rowEntries[i] = matches[i]
        row.text:SetText(marked(matches[i].title() or "", query))
        row.where:SetText(builder.WhereOf(matches[i]))
        row:Show()
      end
      local lines = shown
      if #matches == 0 or #matches > shown then
        lines = shown + 1
        local row = resultRow(lines)
        rowEntries[lines] = false
        row.text:SetText(#matches == 0 and L.OPTIONS_SEARCH_NONE or string.format(L.OPTIONS_SEARCH_MORE, #matches - shown))
        row.where:SetText("")
        row:Show()
      end
      for i = lines + 1, #resultRows do resultRows[i]:Hide() end
      paintSelection()
      results:SetHeight(lines * SEARCH.ROW + 2 * SEARCH.PADDING)
      results:Show()
    end

    searchBox:SetScript("OnTextChanged", updateResults)
    searchBox:SetScript("OnEditFocusGained", function()
      placeholder:Hide()
      updateResults()  -- leeres Feld: letzte Treffer
    end)
    searchBox:SetScript("OnEditFocusLost", function() placeholder:SetShown((searchBox:GetText() or "") == "") end)
    -- Erstes Esc leert das Feld, das zweite (leeres Feld) schließt das Fenster
    searchBox:SetScript("OnEscapePressed", function()
      local wasEmpty = (searchBox:GetText() or "") == ""
      clearSearch()
      if wasEmpty then panel:Hide() end
    end)
    searchBox:SetScript("OnArrowPressed", function(_, key)
      if key == "UP" then moveSelection(-1) elseif key == "DOWN" then moveSelection(1) end
    end)
    searchBox:SetScript("OnEnterPressed", function()
      local rowIndex = selected or (rowEntries[1] and 1)
      if rowIndex and rowEntries[rowIndex] then openResult(rowIndex) else clearSearch() end
    end)
    Widgets.AttachTooltip(searchBox, localized("OPTIONS_SEARCH"), localized("OPTIONS_SEARCH_TIP"))
    panel:HookScript("OnHide", clearSearch)
    panel:HookScript("OnHide", function() stopPreviews() end)

    -- Für Tests: Suchtext setzen wie beim Tippen, Zeilen der Ergebnisliste
    function builder.SetSearchText(text)
      searchBox:SetText(text)
      updateResults()
    end
    function builder.SearchResultRows()
      local rows = {}
      for i, row in ipairs(resultRows) do
        if row:IsShown() and results:IsShown() then
          table.insert(rows, {
            text = row.text:GetText(), where = row.where:GetText(), entry = rowEntries[i] or nil,
            click = function() openResult(i) end,
          })
        end
      end
      return rows
    end

    -- Neue Seite beginnen; folgende Add*-Aufrufe landen darauf
    function builder.AddPage(labelKey)
      closeSection()
      -- Jede Seite scrollt: Inhalt (frame) in einem Scrollbereich zwischen Reitern und Buttons. Die Inhaltskoordinaten
      -- bleiben die des Fensters (y ab Fensteroberkante); der Bereich beginnt bei SCROLL_TOP, daher steht er
      -- ruhend um -SCROLL_TOP verschoben.
      local scroll = Widgets.CreateScrollArea(panel, { step = SCROLL_STEP, top = -SCROLL_TOP, keepInRange = true })
      local entry = { key = labelKey, scroll = scroll, frame = CreateFrame("Frame", nil, scroll) }
      -- Gültige Breite von Anfang an (fitWidth setzt die endgültige): Texte, die der Client bei Breite 0 setzt, zeichnet
      -- er nicht, bis sich der Text ändert (Seitenleiste und "Standard" blieben nach /reload leer)
      entry.frame:SetWidth(panel:GetWidth())
      currentTab, currentSub = entry, nil
      scroll:SetScrollChild(entry.frame)
      entry.tabButton = Widgets.CreateTab(nav.content, "GameFontNormal", function() showPage(entry) end, true)
      entry.tabButton:SetIcon(ns.OptionsIcons and ns.OptionsIcons[labelKey])
      table.insert(pages, entry)
      page = entry.frame
      nextRowY = CONTENT_TOP
      index(localized(labelKey), nil, entry.tabButton)
      searchEntries[#searchEntries].isPage = true
      entry.navDot = createNavDot(entry.tabButton)
      entry.updateDot = function() entry.navDot:SetShown(not nav.hitsActive and tabChangedCount(entry) > 0) end
      addRefresher(function()
        setMeasuredText(entry.tabButton, "SetLabel", L[labelKey])
        entry.updateDot()
      end, nil)
    end

    -- Neue Unterseite der aktuellen Seite mit Eintrag in der Navigation (unter der Seite); folgende Add*-Aufrufe landen
    -- darauf. Die Unterseite deckt die Seite ab (gleiche y-Koordinaten).
    function builder.AddSubPage(labelKey)
      closeSection()
      if not sidebar then
        sidebar = { parent = page, tab = currentTab, startY = nextRowY, entries = {} }
        table.insert(sidebars, sidebar)
      else
        sidebar.entries[#sidebar.entries].bottom = nextRowY
      end
      local bar = sidebar
      local entry = { key = labelKey, frame = CreateFrame("Frame", nil, bar.parent) }
      entry.frame:SetPoint("TOPLEFT")
      entry.frame:SetPoint("BOTTOMRIGHT")
      entry.button = Widgets.CreateTab(nav.content, "GameFontNormal", function()
        if shownTab ~= bar.tab then showPage(bar.tab) end
        showSubPage(bar, entry)
      end, true)
      entry.button:SetIcon(ns.OptionsIcons and ns.OptionsIcons[labelKey])
      table.insert(bar.entries, entry)
      page = entry.frame
      nextRowY = bar.startY
      currentSub = entry
      index(localized(labelKey), nil, entry.button)
      searchEntries[#searchEntries].isPage = true
      entry.navDot = createNavDot(entry.button)
      entry.updateDot = function() entry.navDot:SetShown(not nav.hitsActive and changedCount(entry.frame) > 0) end
      addRefresher(function()
        setMeasuredText(entry.button, "SetLabel", L[labelKey])
        entry.updateDot()
      end, nil)  -- die Navigation ist immer sichtbar: Beschriftung und Punkt auch bei verborgener Seite
    end

    -- Unterseiten abschließen: weiter auf der Seite unter der längsten Unterseite
    function builder.FinishSubPages()
      closeSection()
      local entries = sidebar.entries
      entries[#entries].bottom = nextRowY
      local lowest = sidebar.startY
      for _, entry in ipairs(entries) do lowest = math.min(lowest, entry.bottom) end
      page = sidebar.parent
      nextRowY = lowest
      showSubPage(sidebar, entries[1])
      sidebar, currentSub = nil, nil
    end

    -- Seite abschließen: wie weit sie nach unten reicht (für die Fensterhöhe)
    function builder.FinishPage()
      closeSection()
      pages[#pages].bottom = nextRowY - V2.CARD_BOTTOM  -- Luft unter der letzten Karte
    end

    -- Für eigene Bausteine: aktuelle Seite, y der nächsten Zeile, Zeile weiterschieben
    function builder.Page() return page end
    function builder.RowY() return nextRowY end
    function builder.Advance(height) nextRowY = nextRowY - height end

    -------------------------------------------------------------------------
    -- Bausteine: legen Steuerelemente auf der aktuellen Seite von oben nach unten an
    -------------------------------------------------------------------------

    -- Tooltip aus L[tipKey]; L liefert bei fehlendem Text den Schlüssel, dann kein Tooltip
    function builder.AddTooltip(frame, tipKey, tooltipTitle)
      Widgets.AttachTooltip(frame, tooltipTitle, function()
        local text = L[tipKey]
        if text == tipKey then return nil end
        return text
      end)
    end
    local addTooltip = builder.AddTooltip

    -------------------------------------------------------------------------
    -- Zurücksetzen je Einstellung (LT-653)
    -------------------------------------------------------------------------
    -- Einstellungen, wie sie im Standard aussähen: get(defaultsDb) eines Bausteins mit setting liefert seinen Standard
    -- Ein Baustein kann ein eigenes host tragen (Cooldown Time als Reiter in Level Time: Texte aus Level Time, aber
    -- Einstellungen, Standardwerte und Setzen aus dem eigenen Addon); ohne Angabe gilt das host des Fensters
    local function hostOf(definition) return definition.host or host end
    local defaultsDbs = {}  -- [host] = Stand der Standardwerte
    local function defaultsFor(definition)
      local owner = hostOf(definition)
      defaultsDbs[owner] = defaultsDbs[owner] or setmetatable({}, { __index = function(_, key) return owner.default(key) end })
      return defaultsDbs[owner]
    end
    local changedMarks = {}  -- alle Symbole (Tests)

    -- Jedes betroffene Addon einmal anwenden (eigenes apply der Einträge) plus den Fensterbesitzer
    local function applyResets(resets)
      local seen = { [host.apply] = true }
      for _, reset in ipairs(resets) do
        if reset.apply and not seen[reset.apply] then
          seen[reset.apply] = true
          reset.apply()
        end
      end
      host.apply()
    end

    local function resetValues(resets)
      for _, reset in ipairs(resets) do reset.set(reset.default()) end
      applyResets(resets)
    end

    -- Symbol "geändert" rechts neben anchor (Kind von parent, verschwindet mit ihm); targets = Frames, deren Rechtsklick
    -- zurücksetzt; defaultText() -> Standard als Text oder nil. Rückgabe: Aktualisierung für den Refresh.
    local function attachChanged(parent, anchor, resets, targets, defaultText)
      if #resets == 0 then return function() end end
      local mark = CreateFrame("Button", nil, parent)
      mark:SetSize(CHANGED.SIZE, CHANGED.SIZE)
      mark:SetPoint("LEFT", anchor, "RIGHT", CHANGED.GAP, 0)
      mark:SetNormalTexture(CHANGED.ICON)
      mark:Hide()
      local function reset() resetValues(resets) end
      mark:SetScript("OnClick", reset)
      Widgets.AttachTooltip(mark, localized("OPTIONS_CHANGED"), function()
        local value = defaultText and defaultText()
        if value == nil then return L.OPTIONS_CHANGED_TIP end
        return string.format(L.OPTIONS_CHANGED_DEFAULT, tostring(value)) .. "\n" .. L.OPTIONS_CHANGED_TIP
      end)
      for _, target in ipairs(targets) do
        target:HookScript("OnMouseUp", function(_, button)
          if button == "RightButton" and mark:IsShown() then reset() end
        end)
      end
      table.insert(changedMarks, mark)
      return function() mark:SetShown(isChanged(resets)) end
    end

    function builder.ChangedMarks() return changedMarks end

    -------------------------------------------------------------------------
    -- Gesperrte Bausteine erklären (LT-655)
    -------------------------------------------------------------------------
    local settingLabels = {}  -- [Schlüssel] = Locale-Key des Schalters dafür (Grund "Erst „X“ einschalten")

    local function disabledReason(definition, db)
      if definition.disabledTip then return L[definition.disabledTip] end
      for _, key in ipairs(definition.requires or {}) do
        if not db[key] and settingLabels[key] then return string.format(L.OPTIONS_REQUIRES, L[settingLabels[key]]) end
      end
      return L.OPTIONS_REQUIRES_OTHER
    end

    -- Der ausgegraute Baustein bekommt keine Maus (EnableMouse(false)); eine unsichtbare Sperre von left bis right (Kind
    -- von parent, verschwindet mit ihm) fängt Klicks ab und zeigt den Tooltip mit Grund. Rückgabe: update(db).
    local function attachLock(definition, parent, left, right, lockTitle, tipKey)
      if not (definition and definition.enabled) then return function() end end
      local lock = CreateFrame("Frame", nil, parent)
      lock:SetPoint("TOPLEFT", left, "TOPLEFT")
      lock:SetPoint("BOTTOMLEFT", left, "BOTTOMLEFT")
      lock:SetPoint("RIGHT", right, "RIGHT")
      lock:EnableMouse(true)
      lock:Hide()
      Widgets.AttachTooltip(lock, lockTitle, function()
        local reason = ns.Theme.Hex("note") .. disabledReason(definition, host.db()) .. "|r"
        local tip = L[tipKey]
        if tip == tipKey then return reason end
        return tip .. "\n\n" .. reason
      end)
      return function(db) lock:SetShown(not definition.enabled(db)) end
    end

    function builder.AddRow(widget, height, stretch)
      widget:SetPoint("TOPLEFT", V2.PAGE_X, nextRowY)
      if stretch then widget:SetPoint("TOPRIGHT", -V2.PAGE_X, nextRowY) end
      if currentItem then
        table.insert(currentItem.anchors, { widget = widget, y = nextRowY, stretch = stretch })
        track(widget)
      end
      nextRowY = nextRowY - height
    end
    local addRow = builder.AddRow

    -- Am Ende eines Abschnitts mit erweiterten Bausteinen: eine Zeile "Erweitert (n)", die nur seine erweiterten Bausteine
    -- aufklappt (der Schalter "Alle Optionen" im Fensterkopf zeigt weiterhin alles). Die Höhe ist immer reserviert; die
    -- Zeile fällt weg (applyMode), wenn alles gezeigt wird.
    -- shortcut: Bausteine, die erst nach FinishSubPages in einen schon abgeschlossenen Abschnitt kommen, bekommen keine Zeile
    function closeSection()
      local section = page and sectionOf[page]
      if not section or section.closed then return end
      section.closed = true
      if section.advanced then return end
      local any = false
      for _, item in ipairs(itemsOf[page]) do
        if item.section == section then
          any = any or item.advanced
          for _, cell in ipairs(item.cells or {}) do any = any or cell.advanced end
        end
      end
      if not any then return end
      local more = beginItem(nil)
      more.isMore = true
      local button = track(Widgets.CreateButton(page, BUTTON_ROW_MIN_WIDTH, BUTTON_HEIGHT, function()
        builder.SetAdvancedOpen(section, not advancedOpen[section])
      end))
      button:SetNeutral(true)
      addRow(button, ROW_BUTTON)
      addTooltip(button, "OPTIONS_SECTION_ADVANCED_TIP", function() return string.format(L.OPTIONS_SECTION_ADVANCED, more.count or 0) end)
      more.refreshHeader = function()
        local text = (advancedOpen[section] and EXPANDED_MARK or COLLAPSED_MARK) .. " "
          .. string.format(L.OPTIONS_SECTION_ADVANCED, more.count or 0)
        if setMeasuredText(button, "SetText", text) then Widgets.SetButtonText(button, text, BUTTON_ROW_MIN_WIDTH) end
      end
      onRefresh(more.refreshHeader)
      endItem()
    end

    -- Karte hinter einem Abschnitt: Fläche (surface) und 1-px-Rand (Trenner) als Texturen der Seite selbst, damit die
    -- Beschriftungen der Seite (FontStrings) darüber liegen; place(top, bottom) setzt sie nach jedem Neuanordnen
    local function createCard(parent)
      local card = { fill = parent:CreateTexture(nil, "BACKGROUND", nil, -2), edges = {} }
      for i = 1, 4 do card.edges[i] = parent:CreateTexture(nil, "BACKGROUND", nil, -1) end
      function card.place(top, bottom)
        local left, right = V2.CARD_X, -V2.CARD_X
        card.fill:ClearAllPoints()
        card.fill:SetPoint("TOPLEFT", parent, "TOPLEFT", left, top)
        card.fill:SetPoint("BOTTOMRIGHT", parent, "TOPRIGHT", right, bottom)
        local top1, bottom1, left1, right1 = unpack(card.edges)
        top1:ClearAllPoints()
        top1:SetPoint("TOPLEFT", card.fill, "TOPLEFT")
        top1:SetPoint("TOPRIGHT", card.fill, "TOPRIGHT")
        bottom1:ClearAllPoints()
        bottom1:SetPoint("BOTTOMLEFT", card.fill, "BOTTOMLEFT")
        bottom1:SetPoint("BOTTOMRIGHT", card.fill, "BOTTOMRIGHT")
        left1:ClearAllPoints()
        left1:SetPoint("TOPLEFT", card.fill, "TOPLEFT")
        left1:SetPoint("BOTTOMLEFT", card.fill, "BOTTOMLEFT")
        right1:ClearAllPoints()
        right1:SetPoint("TOPRIGHT", card.fill, "TOPRIGHT")
        right1:SetPoint("BOTTOMRIGHT", card.fill, "BOTTOMRIGHT")
        top1:SetHeight(1)
        bottom1:SetHeight(1)
        left1:SetWidth(1)
        right1:SetWidth(1)
      end
      function card.setShown(shown)
        card.fill:SetShown(shown)
        for _, edge in ipairs(card.edges) do edge:SetShown(shown) end
      end
      function card.paint()
        local c = ns.Theme.COLORS
        -- das Fenster ist neutral: die Karte auch (Preset "bronze" färbt c.surface bläulich-dunkel, sie verschwände)
        local surface = ns.Theme.NEUTRAL.surface
        card.fill:SetColorTexture(surface[1], surface[2], surface[3], 1)
        for _, edge in ipairs(card.edges) do edge:SetColorTexture(c.divider[1], c.divider[2], c.divider[3], 1) end
      end
      card.paint()
      return card
    end

    -- Bausteine vor dem ersten Abschnitt einer Seite (z.B. Hauptfenster > Fenster) stehen in einer Karte ohne Kopf, sonst
    -- lägen sie frei auf der Seite bzw. auf dem Rand der Karte darüber (Preset-Karte der Elternseite)
    function openPlainCard()
      if nextRowY ~= CONTENT_TOP then nextRowY = nextRowY - SECTION_GAP end
      local item = {
        owner = page, startY = nextRowY, anchors = {}, widgets = {}, shift = 0, placedShift = 0, hidden = false,
        isSection = true, plain = true, height = V2.CARD_BOTTOM, card = createCard(page), resets = {},
      }
      itemsOf[page] = itemsOf[page] or {}
      table.insert(itemsOf[page], item)
      sectionOf[page] = item
      nextRowY = nextRowY - V2.CARD_BOTTOM  -- Luft über dem ersten Baustein wie unter dem letzten
      onRefresh(function() item.card.paint() end)
    end

    -- Abschnitt; options = { collapsible = true (Klick klappt ein/aus), advanced = true } optional
    function builder.AddSection(labelKey, itemOptions)
      closeSection()
      local item = beginItem(itemOptions, true)
      item.card = createCard(page)
      if nextRowY ~= CONTENT_TOP then nextRowY = nextRowY - SECTION_GAP end
      local header = Widgets.CreateSectionHeader(page, true)
      header.line:Hide()
      header:SetIcon(ns.OptionsIcons and ns.OptionsIcons[labelKey])
      index(localized(labelKey), nil, header)
      item.title = localized(labelKey)  -- Ort eines Treffers: "Reiter > Unterseite · Abschnitt"
      addRow(header, ROW_SECTION, true)
      item.hints = {}  -- Hinweis-Schlüssel des "?" am Kopf (AddHint, Tests)
      sectionHeaders[page] = { header = header, labelKey = labelKey, hints = item.hints }
      for _, hintKey in ipairs(pendingHints[page] or {}) do builder.AddHint(hintKey) end
      pendingHints[page] = nil
      local collapsible = itemOptions and itemOptions.collapsible
      -- Eingeklappt: Titel plus "n von m an"; auf/zu zeigt das Plus/Minus rechts im Kopf (ein Strich vor dem Titel las sich
      -- wie ein Bindestrich)
      local function text()
        if not (collapsible and collapsed[item]) then return L[labelKey] end
        local count = builder.SectionCount(item)
        return L[labelKey] .. (count and "  " .. ns.Theme.Hex("note") .. count .. "|r" or "")
      end
      if collapsible then
        item.collapsible = true
        header:EnableMouse(true)
        header:SetScript("OnMouseUp", function() builder.SetCollapsed(item, not collapsed[item]) end)
        addTooltip(header, "SECTION_COLLAPSE_TIP", localized(labelKey))
        local toggle = header:CreateTexture(nil, "ARTWORK")
        header.toggle = toggle
        toggle:SetSize(V2.SECTION_TOGGLE, V2.SECTION_TOGGLE)
        toggle:SetPoint("RIGHT")
        item.refreshHeader = function()
          header:SetText(text())
          toggle:SetTexture(collapsed[item] and V2.SECTION_TOGGLE_TEXTURE.collapsed or V2.SECTION_TOGGLE_TEXTURE.expanded)
        end
      end
      onRefresh(function()
        header:SetText(text())
        item.card.paint()
      end)
      endItem()
      return item
    end

    -- slider = { label, min, max, step, get(db) -> Wert, set(Wert), format(Wert) -> Anzeigetext, setting/reset optional }
    function builder.AddSlider(slider)
      beginItem(slider)
      local control = Widgets.CreateSlider(page, slider.min, slider.max, slider.step, slider.set)
      index(localized(slider.label), slider.label .. "_TIP", control)
      control.label:SetFontObject(ns.Theme.Font("body"))  -- Beschriftung weiß wie bei den Schaltern, Wert leiser
      control.valueText:SetTextColor(unpack(ns.Theme.COLORS.textSecondary))
      control:SetWidth(Widgets.SLIDER_MAX_WIDTH)
      addRow(control, ROW_SLIDER)
      addTooltip(control.slider, slider.label .. "_TIP", localized(slider.label))
      local updateChanged = attachChanged(control, control.label, currentItem.resets, { control.slider },
        slider.setting and function() return slider.format(slider.get(defaultsFor(slider))) end)
      local updateLock = attachLock(slider, control, control, control, localized(slider.label), slider.label .. "_TIP")
      onRefresh(function(db)
        local value = slider.get(db)
        control.label:SetText(L[slider.label])
        control:SetValueSilently(value, slider.format(value))
        -- lange Beschriftungen (fr/es) dürfen den Wert nicht überdecken: der Regler wird dann breiter
        control:SetWidth(math.max(Widgets.SLIDER_MAX_WIDTH, (control.label:GetStringWidth() or 0) + SLIDER_VALUE_GAP
          + (control.valueText:GetStringWidth() or 0)))
        applyEnabled(slider.enabled, db, control, control.slider)
        updateLock(db)
        updateChanged()
      end)
      endItem()
    end

    -- Spalte und Zeile des Schalters nummer von insgesamt count (spaltenweise: die linke Spalte ist die längere)
    local function cellPosition(number, count)
      local rows = math.ceil(count / 2)
      return math.floor((number - 1) / rows), (number - 1) % rows
    end

    -- Schalter in zwei Spalten, spaltenweise gefüllt (erst links von oben nach unten);
    --   toggle = { label, get(db) -> bool, set(checked), available() optional,
    --   text() optional statt L[label], z.B. für Beschriftungen mit Werten, tip = Locale-Key optional,
    --   advanced optional (nur im Modus "Erweitert"), setting/reset optional (Zurücksetzen) }
    -- Ein ausgeblendeter Schalter (advanced) rückt die folgenden der Gruppe nach (relayout)

    function builder.AddToggles(allToggles)
      local toggles = {}
      for _, toggle in ipairs(allToggles) do
        if not toggle.available or toggle.available() then table.insert(toggles, toggle) end
      end
      local item = beginItem(nil)
      item.cells = {}
      for i, toggle in ipairs(toggles) do
        local column, row = cellPosition(i, #toggles)
        local checkbox = Widgets.CreateSwitch(page, toggle.set)
        local y = nextRowY - row * ROW_CHECKBOX
        local cell = { checkbox = checkbox, column = column, y = y, advanced = toggle.advanced, visible = toggle.visible }
        table.insert(toggleCells, cell)
        table.insert(item.cells, cell)
        local resets = resetsOf(toggle, hostOf(toggle))
        for _, reset in ipairs(resets) do table.insert(item.resets, reset) end
        local tipKey = toggle.tip or (toggle.label .. "_TIP")
        local function labelText() return checkbox.label:GetText() end
        addTooltip(checkbox, tipKey, labelText)
        index(labelText, tipKey, checkbox, checkbox.label, y, cell)
        local updateChanged = attachChanged(checkbox, checkbox.label, resets, { checkbox }, toggle.setting and function()
          return toggle.get(defaultsFor(toggle)) and L.OPTIONS_VALUE_ON or L.OPTIONS_VALUE_OFF
        end)
        local updateLock = attachLock(toggle, checkbox, checkbox, checkbox.label, labelText, tipKey)
        cell.isOn = function(db) return toggle.get(db) and true or false end  -- Zähler eingeklappter Abschnitte
        if toggle.setting then settingLabels[toggle.setting] = settingLabels[toggle.setting] or toggle.label end
        onRefresh(function(db)
          checkbox:SetChecked(toggle.get(db))
          applyEnabled(toggle.enabled, db, checkbox)
          updateLock(db)
          updateChanged()
          if setMeasuredText(checkbox.label, "SetText", toggle.text and toggle.text() or L[toggle.label]) then
            -- Beschriftung gehört zur Klick- und Tooltip-Fläche
            checkbox:SetHitRectInsets(0, -(Widgets.CHECKBOX_LABEL_GAP + checkbox.label:GetStringWidth()), 0, 0)
          end
        end)
      end
      nextRowY = nextRowY - math.ceil(#toggles / 2) * ROW_CHECKBOX
      endItem()
    end

    -- Eine Zeile gleich breiter Buttons: buttons = { { label = Locale-Key, onClick }, ... }; Tooltip aus <label>_TIP;
    -- options = { advanced } optional
    local buttonRows = {}
    function builder.AddButtonRow(buttons, itemOptions)
      beginItem(itemOptions)
      local row = CreateFrame("Frame", nil, page)
      row:SetHeight(BUTTON_HEIGHT)
      addRow(row, ROW_BUTTON, true)
      local widgets = {}
      for i, definition in ipairs(buttons) do
        local button = Widgets.CreateButton(row, BUTTON_ROW_MIN_WIDTH, BUTTON_HEIGHT, definition.onClick)
        button:SetNeutral(true)
        if i == 1 then
          button:SetPoint("TOPLEFT", row, "TOPLEFT")
        else
          button:SetPoint("LEFT", widgets[i - 1], "RIGHT", BUTTON_ROW_GAP, 0)
        end
        addTooltip(button, definition.label .. "_TIP", localized(definition.label))
        index(localized(definition.label), definition.label .. "_TIP", button)
        onRefresh(function()
          if setMeasuredText(button, "SetText", L[definition.label]) then Widgets.FitButton(button, BUTTON_ROW_MIN_WIDTH) end
        end)
        widgets[i] = button
      end
      table.insert(buttonRows, widgets)
      endItem()
    end

    -- options = { advanced, text = function() -> Beschriftung statt L[labelKey], enabled = function(db) } optional
    function builder.AddButton(labelKey, onClick, itemOptions)
      beginItem(itemOptions)
      local button = Widgets.CreateButton(page, BUTTON_ROW_MIN_WIDTH, BUTTON_HEIGHT, onClick)
      button:SetNeutral(true)
      index(localized(labelKey), labelKey .. "_TIP", button)
      addRow(button, ROW_BUTTON)  -- Breite folgt dem Text (SetButtonText)
      addTooltip(button, labelKey .. "_TIP", localized(labelKey))
      local updateLock = attachLock(itemOptions, button, button, button, localized(labelKey), labelKey .. "_TIP")
      onRefresh(function(db)
        Widgets.SetButtonText(button, itemOptions and itemOptions.text and itemOptions.text() or L[labelKey],
          BUTTON_ROW_MIN_WIDTH)
        if itemOptions and itemOptions.enabled then applyEnabled(itemOptions.enabled, db, button) end
        updateLock(db)
      end)
      endItem()
      return button
    end

    -- Vorschau als Umschalter: preview = { start(), stop(), active() -> bool, next() optional }; der Knopf heißt solange
    -- "Vorschau beenden". Mit next (mehrere Beispiele, z.B. Schlachtfelder) schaltet jeder Klick weiter und der Knopf
    -- behält seinen Text. Eine hier gestartete Vorschau endet beim Wechsel von Reiter oder Unterseite und beim Schließen
    -- (stopPreviews); eine anderswo gestartete (Befehl, Schnellmenü) bleibt.
    local previews = {}
    function stopPreviews()
      for _, entry in ipairs(previews) do
        if entry.started and entry.preview.active() then
          entry.preview.stop()
          Widgets.SetButtonText(entry.button, entry.text(), BUTTON_ROW_MIN_WIDTH)
        end
        entry.started = false
      end
    end

    function builder.AddPreviewButton(labelKey, preview, itemOptions)
      local definition = {}
      for key, value in pairs(itemOptions or {}) do definition[key] = value end
      -- aktiv: eigene Beschriftung (preview.label, z. B. nächster Schritt einer durchschaltenden Vorschau) oder "beenden"
      definition.text = function()
        if not preview.active() then return L[labelKey] end
        if preview.label then return preview.label() or L[labelKey] end
        return preview.next and L[labelKey] or L.OPTIONS_PREVIEW_STOP
      end
      local entry = { preview = preview, text = definition.text, started = false }
      entry.button = builder.AddButton(labelKey, function()
        if preview.next then
          preview.next()
        elseif preview.active() then
          preview.stop()
        else
          preview.start()
        end
        entry.started = preview.active()
        Widgets.SetButtonText(entry.button, definition.text(), BUTTON_ROW_MIN_WIDTH)
      end, definition)
      table.insert(previews, entry)
    end

    -- Buttons unten auf allen Reitern rechtsbündig in zwei Spalten, Zeilen von unten nach oben; Breite = längster Text
    -- (alle gleich breit), Anordnung setzt placeFooter (fitWidth)
    local footerButtons = {}
    local footerHint = panel:CreateFontString(nil, "OVERLAY", ns.Theme.Font("note"))
    footerHint:SetJustifyH("LEFT")
    footerHint:SetWordWrap(false)
    addRefresher(function()
      footerHint:SetText(L.OPTIONS_APPLIES_INSTANTLY)
      footerHint:SetTextColor(unpack(ns.Theme.COLORS.note))
    end, nil)
    local function footerRows()
      return math.ceil(#footerButtons / 2)
    end
    -- visibleOn(Reiter-Key) -> Bool optional: der Knopf erscheint nur auf passenden Reitern (z.B. Knöpfe von Level Time nicht
    -- auf den Reitern eingebetteter Addons)
    function builder.AddFooterButton(labelKey, onClick, visibleOn)
      local button = Widgets.CreateButton(panel, BUTTON_ROW_MIN_WIDTH, BUTTON_HEIGHT, onClick)
      button:SetNeutral(true)
      button.visibleOn = visibleOn
      table.insert(footerButtons, button)
      addTooltip(button, labelKey .. "_TIP", localized(labelKey))
      addRefresher(function() setMeasuredText(button, "SetText", L[labelKey]) end, nil)
      return button
    end

    -- Eine Beschriftungskante je Abschnitt: Auswahl-, Dropdown- und Eingabezeilen eines Abschnitts (ohne Abschnitt: der
    -- Seite) teilen sich die Breite der längsten Beschriftung in der gewählten Sprache (nie unter MIN_LABEL_COLUMN)
    local labelColumns = {}  -- [Abschnitts-Eintrag oder Seite] = { Beschriftung, ... }
    local labelColumnWidth = {}  -- [Beschriftung] = gesetzte Breite
    local function registerLabel(label)
      local key = sectionOf[page] or page
      labelColumns[key] = labelColumns[key] or {}
      table.insert(labelColumns[key], label)
      label:SetJustifyH("LEFT")
    end

    -- Für Tests: je Abschnitt die gesetzten Breiten seiner Beschriftungen
    function builder.LabelColumnWidths()
      local result = {}
      for _, labels in pairs(labelColumns) do
        local widths = {}
        for _, label in ipairs(labels) do widths[#widths + 1] = labelColumnWidth[label] end
        result[#result + 1] = widths
      end
      return result
    end

    local function alignLabelColumns()
      for _, labels in pairs(labelColumns) do
        local width = MIN_LABEL_COLUMN
        for _, label in ipairs(labels) do width = math.max(width, math.ceil(label:GetStringWidth())) end
        for _, label in ipairs(labels) do
          label:SetWidth(width)
          labelColumnWidth[label] = width
        end
      end
    end

    -- Auswahl als Zeile von Reitern: chooser = { label = Locale-Key, setting, choices = { { value, name() }, ... },
    -- advanced optional }
    -- Mehr als MAX_CHOOSER_TABS Auswahlmöglichkeiten passen nicht mehr als Reiter in eine Zeile: dann AddDropdown
    function builder.AddChooser(chooser)
      if #chooser.choices > MAX_CHOOSER_TABS then
        local names = {}
        local choices = {}
        for i, choice in ipairs(chooser.choices) do
          choices[i] = { key = choice.value }
          names[choice.value] = choice.name
        end
        return builder.AddDropdown({
          label = chooser.label, setting = chooser.setting, advanced = chooser.advanced, enabled = chooser.enabled,
          visible = chooser.visible, requires = chooser.requires, disabledTip = chooser.disabledTip,
          choices = function()
            -- group (optional, Funktion -> Überschrift) wird erst beim Öffnen aufgelöst (Sprachwechsel)
            for i, choice in ipairs(chooser.choices) do choices[i].group = choice.group and choice.group() end
            return choices
          end,
          host = chooser.host,
          get = function(db)
            -- eigenes host: dessen Stand statt des Fensters, die Standardwerte bleiben die Standardwerte
            if chooser.host and db ~= defaultsFor(chooser) then db = chooser.host.db() end
            return db[chooser.setting]
          end,
          set = function(value) hostOf(chooser).set(chooser.setting, value) end,
          nameOf = function(value) return names[value] and names[value]() or tostring(value) end,
        })
      end
      beginItem(chooser)
      local label = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
      registerLabel(label)
      addRow(label, 0)
      local row = { label = label, tabs = {} }
      table.insert(chooserRows, row)
      local anchor = label
      for _, choice in ipairs(chooser.choices) do
        local tab = track(Widgets.CreateTab(page, "GameFontHighlight", function()
          hostOf(chooser).set(chooser.setting, choice.value)
        end))
        tab:SetPoint("LEFT", anchor, "RIGHT", CHOOSER_TAB_GAP, 0)
        anchor = tab
        table.insert(row.tabs, tab)
        addTooltip(tab, chooser.label .. "_TIP", localized(chooser.label))
        onRefresh(function(db)
          setMeasuredText(tab, "SetLabel", choice.name())
          tab:SetActive((chooser.host and chooser.host.db() or db)[chooser.setting] == choice.value)
          applyEnabled(chooser.enabled, db, tab)
        end)
      end
      index(localized(chooser.label), chooser.label .. "_TIP", label, row.tabs[#row.tabs])
      nextRowY = nextRowY - ROW_CHOOSER
      local updateChanged = attachChanged(row.tabs[#row.tabs], row.tabs[#row.tabs], currentItem.resets, row.tabs, function()
        local default = hostOf(chooser).default(chooser.setting)
        for _, choice in ipairs(chooser.choices) do
          if choice.value == default then return choice.name() end
        end
      end)
      local updateLock = attachLock(chooser, row.tabs[1], label, row.tabs[#row.tabs], localized(chooser.label),
        chooser.label .. "_TIP")
      onRefresh(function(db)
        setMeasuredText(label, "SetText", L[chooser.label])
        updateLock(db)
        updateChanged()
      end)
      endItem()
    end

    -- Auswahl aus einer langen oder veränderlichen Liste als Button hinter der Beschriftung (Roadmap 477): ein Klick öffnet
    -- die Liste (LevelTimer_Core/Lib/Dropdown.lua) mit Suchfeld ab 8 Einträgen, Gruppen-Überschriften und Pfeiltasten.
    -- dropdown = { label = Locale-Key, choices() -> { { key, name optional, group optional, font optional } }, get(db) -> key,
    -- set(key), nameOf(key) -> Text für Anzeige und Liste (wenn name fehlt), setting/reset/advanced/enabled optional };
    -- group = Überschrift (Text) über dem ersten Eintrag der Gruppe, die Einträge einer Gruppe stehen nebeneinander;
    -- font = Schriftpfad, in dem der Eintrag in der Liste steht; Tooltip aus <label>_TIP
    -- Direkt untereinander stehende Dropdowns bilden eine Gruppe: ihre Knöpfe beginnen in einer Spalte hinter der
    -- längsten Beschriftung und sind gleich breit (sonst steht jede Auswahl an anderer Stelle)
    local dropdownRun  -- { page, nextY = Zeile nach dem letzten Dropdown, members = { { label, button, width } } }

    local function alignDropdownRun(run)
      local buttonWidth = 0
      for _, member in ipairs(run.members) do buttonWidth = math.max(buttonWidth, member.width or 0) end
      if buttonWidth == 0 then return end
      for _, member in ipairs(run.members) do member.button:SetWidth(buttonWidth) end
    end

    function builder.AddDropdown(dropdown)
      beginItem(dropdown)
      local label = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
      registerLabel(label)
      if not (dropdownRun and dropdownRun.page == page and dropdownRun.nextY == nextRowY) then
        dropdownRun = { page = page, members = {} }
        nextRowY = nextRowY - DROPDOWN.RUN_GAP
      end
      local run = dropdownRun
      addRow(label, 0)
      local button
      button = track(Widgets.CreateButton(page, BUTTON_ROW_MIN_WIDTH, BUTTON_HEIGHT, function()
        if ns.Dropdown.IsOpen() then return ns.Dropdown.Close() end
        local entries = {}
        for i, choice in ipairs(dropdown.choices()) do
          entries[i] = { key = choice.key, text = choice.name or dropdown.nameOf(choice.key), group = choice.group,
            font = choice.font }
        end
        ns.Dropdown.Open(button, {
          entries = entries,
          current = dropdown.get(hostOf(dropdown).db()),
          onPick = dropdown.set,
        })
      end))
      local arrow = button:CreateTexture(nil, "OVERLAY")
      arrow:SetTexture(DROPDOWN.ARROW)
      arrow:SetSize(DROPDOWN.ARROW_SIZE, DROPDOWN.ARROW_SIZE)
      arrow:SetPoint("RIGHT", -DROPDOWN.ARROW_INSET, 0)
      button.label:ClearAllPoints()
      button.label:SetPoint("CENTER", -DROPDOWN.ARROW_SIZE / 2, 0)
      button:SetPoint("LEFT", label, "RIGHT", CHOOSER_TAB_GAP, 0)
      addTooltip(button, dropdown.label .. "_TIP", localized(dropdown.label))
      table.insert(chooserRows, { label = label, tabs = { button } })
      index(localized(dropdown.label), dropdown.label .. "_TIP", label, button)
      nextRowY = nextRowY - ROW_CHOOSER
      local member = { label = label, button = button }
      table.insert(run.members, member)
      run.nextY = nextRowY
      local updateChanged = attachChanged(button, button, currentItem.resets, { button },
        dropdown.setting and function() return dropdown.nameOf(dropdown.get(defaultsFor(dropdown))) end)
      local updateLock = attachLock(dropdown, button, label, button, localized(dropdown.label), dropdown.label .. "_TIP")
      onRefresh(function(db)
        updateLock(db)
        updateChanged()
        setMeasuredText(label, "SetText", L[dropdown.label])
        if setMeasuredText(button, "SetText", dropdown.nameOf(dropdown.get(db))) then
          Widgets.SetButtonText(button, button:GetText(), BUTTON_ROW_MIN_WIDTH)
          member.width = button:GetWidth() + DROPDOWN.ARROW_SIZE
        end
        alignDropdownRun(run)
        applyEnabled(dropdown.enabled, db, label, button)
      end)
      endItem()
    end

    -- Eingabefeld hinter einer Beschriftung: input = { label = Locale-Key, get(db) -> Text, set(Text), width optional
    -- (Zahl oder OptionsBuilder.WIDTH_FILL: bis zum rechten Rand, wächst mit dem Fenster), setting/advanced/enabled
    -- optional }; übernommen mit Enter oder beim Verlassen des Felds, Esc verwirft; Tooltip aus <label>_TIP
    function builder.AddTextInput(input)
      beginItem(input)
      local label = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
      registerLabel(label)
      addRow(label, 0)
      local box = track(CreateFrame("EditBox", nil, page, "InputBoxTemplate"))
      local fill = input.width == OptionsBuilder.WIDTH_FILL
      box:SetSize(not fill and input.width or TEXT_INPUT_WIDTH, BUTTON_HEIGHT)
      box:SetAutoFocus(false)
      box:SetPoint("LEFT", label, "RIGHT", CHOOSER_TAB_GAP + TEXT_INPUT_BORDER, 0)
      if fill then box:SetPoint("RIGHT", page, "RIGHT", -V2.PAGE_X, 0) end
      local current = ""
      box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
      box:SetScript("OnEscapePressed", function(self)
        self:SetText(current)
        self:ClearFocus()
      end)
      box:SetScript("OnEditFocusLost", function(self)
        if self:GetText() ~= current then input.set(self:GetText()) end
      end)
      addTooltip(box, input.label .. "_TIP", localized(input.label))
      -- Breite prüft fitWidth wie bei Auswahlzeilen; ein mitwachsendes Feld zählt nur mit seiner Mindestbreite
      table.insert(chooserRows, { label = label, tabs = fill and {} or { box },
        minWidth = fill and CHOOSER_TAB_GAP + TEXT_INPUT_WIDTH or nil })
      index(localized(input.label), input.label .. "_TIP", label, box)
      nextRowY = nextRowY - ROW_CHOOSER
      local updateChanged = attachChanged(box, box, currentItem.resets, { box },
        input.setting and function() return input.get(defaultsFor(input)) end)
      local updateLock = attachLock(input, box, label, box, localized(input.label), input.label .. "_TIP")
      onRefresh(function(db)
        updateLock(db)
        updateChanged()
        setMeasuredText(label, "SetText", L[input.label])
        -- Mit Fokus nur ersetzen, wenn nichts getippt ist: sonst speicherte das Verlassen den alten Text erneut
        local untouched = box:GetText() == current
        current = input.get(db) or ""
        if untouched or not box:HasFocus() then box:SetText(current) end
        applyEnabled(input.enabled, db, label, box)
      end)
      endItem()
    end

    -- Festes Feld rechts neben dem Scrollbereich der aktuellen (Unter-)Seite, z.B. die Vorschau im Alarm-Editor:
    -- side = { width, build(frame) einmalig, refresh(frame, db) bei jedem Refresh der Seite }; es bleibt beim Scrollen stehen
    -- und ist nur sichtbar, solange seine Seite es ist. Rückgabe: der Rahmen.
    function builder.SetSidePanel(side)
      local frame = CreateFrame("Frame", nil, panel)
      frame:SetWidth(side.width)
      frame:Hide()
      table.insert(sidePanels, { owner = page, tab = currentTab, width = side.width + 2 * MARGIN, frame = frame })
      side.build(frame)
      if side.refresh then onRefresh(function(db) side.refresh(frame, db) end) end
      return frame
    end

    -- Erklärung als "?" am Kopf des letzten Abschnitts der Seite (Tooltip) statt als dauerhafter Text; mehrere Hinweise
    -- eines Abschnitts stehen untereinander im selben Tooltip. Steht der Hinweis vor dem ersten Abschnitt, gehört er zu
    -- diesem. Hinweis ohne Abschnitt auf der Seite: AddSection davor setzen.
    function builder.AddHint(labelKey)
      local section = sectionHeaders[page]
      if not section then
        pendingHints[page] = pendingHints[page] or {}
        table.insert(pendingHints[page], labelKey)
        return
      end
      table.insert(section.hints, labelKey)
      section.header:SetHelp(function() return L[section.labelKey] end, function()
        local texts = {}
        for i, key in ipairs(section.hints) do texts[i] = L[key] end
        return table.concat(texts, "\n\n")
      end)
    end

    -- Höher als der Bildschirm wird das Fenster nicht; der Rest scrollt (Mausrad)
    local function maxPanelHeight()
      return math.min(MAX_PANEL_HEIGHT, math.floor(UIParent:GetHeight() * MAX_SCREEN_FRACTION / panel:GetScale()))
    end

    -- Grenzen des Griffs: Breite ab der Textbreite (fitWidth), Höhe bis zur Bildschirmgrenze
    local fittedWidth = MIN_WIDTH
    local function sizeBounds()
      local maxHeight = maxPanelHeight()
      return fittedWidth, math.min(MIN_PANEL_HEIGHT, maxHeight), math.max(fittedWidth, MAX_PANEL_WIDTH), maxHeight
    end

    -- Gezogene Größe begrenzt (Sprache und UI-Skalierung können sich seitdem geändert haben), sonst die passende
    local function panelWidth()
      local state = windowState()
      local minWidth, _, maxWidth = sizeBounds()
      return math.max(minWidth, math.min(maxWidth, state and state.width or minWidth))
    end

    local function panelHeight()
      local state = windowState()
      local _, minHeight, _, maxHeight = sizeBounds()
      if state and state.height then return math.max(minHeight, math.min(maxHeight, state.height)) end
      return math.min(wantedHeight, maxHeight)
    end

    -- Nach dem letzten Baustein: Höhe für die längste Seite, damit das Fenster beim Reiterwechsel
    -- nicht springt; erste Seite zeigen
    -- Für Tests: Reiterzeile verborgen (hideSingleTab mit genau einer Seite)
    function builder.TabsHidden()
      return tabsHidden
    end

    function builder.Finish()
      local lowestBottom = CONTENT_TOP
      for _, entry in ipairs(pages) do
        lowestBottom = math.min(lowestBottom, entry.bottom)
      end
      -- Eine einzige Seite (hideSingleTab): ihr Eintrag fehlt in der Navigation (layoutNav), nur ihre Unterseiten stehen dort
      tabsHidden = options.hideSingleTab == true and #pages == 1
      nav.order = builder.NavOrder()
      local footerHeight = footerRows() * ROW_BUTTON + MARGIN
      local wanted = math.max(-lowestBottom + FOOTER_GAP + footerHeight, V2.MIN_HEIGHT)
      wantedHeight = wanted
      panel:SetHeight(math.min(wanted, maxPanelHeight()))  -- noch ohne db; der erste Refresh nimmt die gespeicherte
      scrollBottomInset = footerHeight
      for _, side in ipairs(sidePanels) do
        side.frame:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -MARGIN, SCROLL_TOP)
        side.frame:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -MARGIN, footerHeight)
      end
      for _, entry in ipairs(pages) do
        entry.scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", V2.NAV_WIDTH, SCROLL_TOP)
        entry.scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, footerHeight)
        entry.frame:SetHeight(-lowestBottom + FOOTER_GAP)
        entry.scroll:SetVerticalScroll(-SCROLL_TOP)
      end
      -- Schalter "Erweitert" in der Suche: liegt unten in der Navigation, Treffer zeigt die erste Seite
      if builder.modeCheckbox then
        table.insert(searchEntries, {
          title = localized(options.advanced.label), tipKey = options.advanced.label .. "_TIP",
          left = builder.modeCheckbox, right = builder.modeCheckbox.label, parent = panel, y = CONTENT_TOP,
          tab = pages[1], where = options.title,
        })
      end
      layoutDone = true
      showPage(pages[1])
    end

    -------------------------------------------------------------------------
    -- Aktualisierung
    -------------------------------------------------------------------------

    -- Zwei Schalter-Spalten so breit wie die längste Beschriftung, damit sich nichts überlappt
    local function columnWidth()
      local width = MIN_COLUMN_WIDTH
      for _, cell in ipairs(toggleCells) do
        local checkbox = cell.checkbox
        width = math.max(width, checkbox:GetWidth() + Widgets.CHECKBOX_LABEL_GAP + checkbox.label:GetStringWidth()
          + CHANGED.SPACE + COLUMN_GAP)
      end
      return width
    end

    local function widestChooserRow()
      local widest = 0
      for _, row in ipairs(chooserRows) do
        local width = (labelColumnWidth[row.label] or row.label:GetStringWidth()) + CHANGED.SPACE + (row.minWidth or 0)
        for _, tab in ipairs(row.tabs) do
          width = width + CHOOSER_TAB_GAP + tab:GetWidth()
        end
        widest = math.max(widest, width)
      end
      return widest
    end

    -- Platz, den ein Button für seinen Text braucht
    local function fitButton(button)
      return button:GetTextWidth() + BUTTON_TEXT_PADDING
    end

    -- Beide Button-Spalten sind gleich breit: so breit wie der längste Text (nie unter BUTTON_ROW_MIN_WIDTH)
    local function footerButtonWidth()
      local widest = BUTTON_ROW_MIN_WIDTH
      for _, button in ipairs(footerButtons) do widest = math.max(widest, fitButton(button)) end
      return math.ceil(widest)
    end

    local function footerWidth()
      return 2 * footerButtonWidth() + FOOTER_COLUMN_GAP
    end

    -- Fußknöpfe rechtsbündig: rechte Spalte am Rand, linke daneben
    function placeFooter()
      footerHint:ClearAllPoints()
      footerHint:SetPoint("LEFT", panel, "BOTTOMLEFT", V2.NAV_WIDTH + V2.PAGE_X, MARGIN + BUTTON_HEIGHT / 2)
      -- endet vor den Fußknöpfen (fr/es sind länger): lieber gekürzt als darunter
      footerHint:SetPoint("RIGHT", panel, "BOTTOMRIGHT", -(MARGIN + footerWidth() + FOOTER_COLUMN_GAP),
        MARGIN + BUTTON_HEIGHT / 2)
      local width = footerButtonWidth()
      local tabKey = shownTab and shownTab.key
      local slot = 0
      for _, button in ipairs(footerButtons) do
        local shown = not button.visibleOn or button.visibleOn(tabKey)
        button:SetShown(shown and true or false)
        if shown then slot = slot + 1 end
        local position = math.max(slot - 1, 0)
        local y = MARGIN + math.floor(position / 2) * ROW_BUTTON
        local column = position % 2  -- 1 = rechts
        button:SetWidth(width)
        button:ClearAllPoints()
        button:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -(MARGIN + (1 - column) * (width + FOOTER_COLUMN_GAP)), y)
      end
    end

    -- Eine Button-Zeile braucht Platz für alle Texte nebeneinander
    local function buttonRowsWidth()
      local widest = 0
      for _, widgets in ipairs(buttonRows) do
        local width = BUTTON_ROW_GAP * (#widgets - 1)
        for _, button in ipairs(widgets) do width = width + fitButton(button) end
        widest = math.max(widest, width)
      end
      return widest
    end

    -- Fensterbreite aus den Texten der gewählten Sprache; Abschnitte, Regler und Buttons strecken sich mit
    local function fitWidth()
      alignLabelColumns()
      local column = columnWidth()
      for _, cell in ipairs(toggleCells) do
        cell.checkbox:ClearAllPoints()
        cell.checkbox:SetPoint("TOPLEFT", V2.PAGE_X + cell.column * column, cell.y)
      end
      placeFooter()
      layoutNav()
      local sideWidth = 0
      for _, side in ipairs(sidePanels) do sideWidth = math.max(sideWidth, side.width) end
      local resetWidth = pageHeader.resetButton and pageHeader.resetButton:GetWidth() + BUTTON_ROW_GAP
        + pageHeader.undoButton:GetWidth() or 0
      -- Breite des Inhalts rechts der Navigation ohne seinen Rand (PAGE_X)
      local content = math.max(2 * column + sideWidth, widestChooserRow(), footerWidth(), buttonRowsWidth(), resetWidth)
      fittedWidth = math.max(MIN_WIDTH, V2.NAV_WIDTH + content + 2 * V2.PAGE_X)
      panel:SetWidth(panelWidth())
      for _, entry in ipairs(pages) do entry.frame:SetWidth(panel:GetWidth() - V2.NAV_WIDTH - (entry.sideWidth or 0)) end
    end

    local refreshPending = false  -- Einstellungen haben sich bei geschlossenem Fenster geändert

    local refreshedLanguage  -- Sprache der letzten vollständigen Aktualisierung

    local function finishRefresh()
      if layoutStale then
        layoutStale = false
        fitWidth()
      end
      -- Bildschirmgröße oder UI-Skalierung können sich geändert haben
      if wantedHeight then panel:SetHeight(panelHeight()) end
    end

    -------------------------------------------------------------------------
    -- Größe, Position und Seite merken (LT-654)
    -------------------------------------------------------------------------
    local function savePosition()
      local state = windowState()
      if not state then return end
      local point, _, relativePoint, x, y = panel:GetPoint(1)
      state.point, state.relativePoint, state.x, state.y = point, relativePoint, x, y
    end

    panel:SetScript("OnDragStop", function()
      panel:StopMovingOrSizing()
      savePosition()
    end)

    -- Beim Ziehen nur die Seiten mitziehen (Abschnitte und Regler strecken sich); fitWidth bleibt die Untergrenze
    panel:HookScript("OnSizeChanged", function(_, width)
      for _, entry in ipairs(pages) do entry.frame:SetWidth(width - V2.NAV_WIDTH - (entry.sideWidth or 0)) end
    end)

    builder.sizeGrip = Widgets.CreateSizeGrip(panel, sizeBounds, function(width, height)
      local state = windowState()
      if not state then return end
      state.width, state.height = math.floor(width + 0.5), math.floor(height + 0.5)
      savePosition()
    end)


    -------------------------------------------------------------------------
    -- Zeilen neu anordnen (Modus "Einfach", eingeklappte Abschnitte): ausgeblendete Einträge rücken die folgenden um
    -- ihre Höhe nach oben; nur bei Moduswechsel und Klick auf einen Abschnitt, nie im Takt
    -------------------------------------------------------------------------
    local modeApplied = false   -- mindestens einmal angeordnet
    local advancedShown = true  -- zuletzt angewendeter Modus (ohne Schalter immer "Erweitert")
    local visibleDb             -- Einstellungen für visible(db) beim letzten Refresh
    local hasShownItems = {}    -- [Seite] = false: kein sichtbarer Eintrag (fällt aus der Seitenleiste)

    local function isAdvanced(db)
      if not options.advanced or not db then return true end
      return options.advanced.get(db) and true or false
    end

    local function setItemHidden(item, hidden)
      if item.hidden == hidden then return end
      item.hidden = hidden
      for _, widget in ipairs(item.widgets) do widget:SetShown(not hidden) end
      if item.cells then
        for _, cell in ipairs(item.cells) do cell.checkbox:SetShown(not hidden and not cell.modeHidden) end
      end
    end

    -- Schalter einer Gruppe: ausgeblendete fallen weg, die übrigen rücken in zwei Spalten nach; Rückgabe: Höhe
    local function layoutCells(item, top)
      local count = 0
      for _, cell in ipairs(item.cells) do
        if not cell.modeHidden then count = count + 1 end
      end
      local shown = 0
      for _, cell in ipairs(item.cells) do
        cell.checkbox:SetShown(not item.hidden and not cell.modeHidden)
        if not cell.modeHidden then
          shown = shown + 1
          local column, row = cellPosition(shown, count)
          cell.column, cell.y = column, top - row * ROW_CHECKBOX
        end
      end
      layoutStale = true  -- fitWidth setzt die Schalter an ihre (neuen) Zeilen
      return math.ceil(shown / 2) * ROW_CHECKBOX
    end

    -- Sichtbarkeit nach Modus: advanced-Einträge und -Schalter nur im Modus "Erweitert"; ein Abschnitt fällt weg, wenn
    -- alle seine Einträge weggefallen sind
    local function applyMode(list)
      local sectionHasShown = {}
      local advancedCount = {}  -- [Abschnitt] = Zahl der erweiterten Bausteine, die zur Auswahl passen (Zeile "Erweitert")
      for _, item in ipairs(list) do
        local open = advancedShown or advancedOpen[item.section]  -- erweiterte Bausteine zeigen
        if item.isMore then
          item.count = advancedCount[item.section] or 0
          item.modeHidden = advancedShown or item.count == 0
        else
          -- visibleHidden: passt nicht zur Auswahl (visible(db) false); die Suche findet solche Einträge nicht
          item.visibleHidden = item.visible ~= nil and visibleDb ~= nil and not item.visible(visibleDb) or false
          item.modeHidden = (item.advanced and not open) or item.visibleHidden
          if item.advanced and item.section and not item.visibleHidden then
            advancedCount[item.section] = (advancedCount[item.section] or 0) + 1
          end
          if item.cells and not item.modeHidden then
            local any = false
            for _, cell in ipairs(item.cells) do
              cell.visibleHidden = cell.visible ~= nil and visibleDb ~= nil and not cell.visible(visibleDb) or false
              cell.modeHidden = (cell.advanced and not open) or cell.visibleHidden
              if cell.advanced and not item.advanced and item.section and not cell.visibleHidden then
                advancedCount[item.section] = (advancedCount[item.section] or 0) + 1
              end
              any = any or not cell.modeHidden
            end
            item.modeHidden = not any and #item.cells > 0
          elseif item.cells then
            for _, cell in ipairs(item.cells) do cell.modeHidden = true end
          end
        end
        if item.section and not item.modeHidden then sectionHasShown[item.section] = true end
      end
      for _, item in ipairs(list) do
        if item.isSection and not item.modeHidden then
          local hasItems = false
          for _, other in ipairs(list) do
            if other.section == item then hasItems = true end
          end
          if hasItems and not sectionHasShown[item] then item.modeHidden = true end
        end
      end
    end

    local function relayout(owner)
      local list = itemsOf[owner]
      if not list then return end
      applyMode(list)
      local shift = 0
      local shownCount = 0
      for _, item in ipairs(list) do
        local hidden = item.modeHidden or (item.section ~= nil and collapsed[item.section] == true)
        setItemHidden(item, hidden)
        item.shift = shift
        if hidden then
          shift = shift + item.height
        else
          if not item.isSection and not item.isMore then shownCount = shownCount + 1 end
          if item.placedShift ~= shift then
            item.placedShift = shift
            for _, anchor in ipairs(item.anchors) do
              anchor.widget:ClearAllPoints()
              anchor.widget:SetPoint("TOPLEFT", V2.PAGE_X, anchor.y + shift)
              if anchor.stretch then anchor.widget:SetPoint("TOPRIGHT", -V2.PAGE_X, anchor.y + shift) end
            end
          end
          local height = item.height
          if item.cells then
            height = layoutCells(item, item.startY + shift)
            shift = shift + item.height - height
          end
          -- Karte des Abschnitts reicht bis unter den letzten gezeigten Baustein
          local section = item.isSection and item or item.section
          if section then section.cardBottom = item.startY + item.shift - height end
        end
        if item.refreshHeader then item.refreshHeader() end
      end
      hasShownItems[owner] = shownCount > 0
      for _, item in ipairs(list) do
        if item.card then
          local shown = not item.hidden
          item.card.setShown(shown)
          local top = item.anchors[1] and item.anchors[1].y or item.startY  -- Karte ohne Kopf: ab ihrem Start
          if shown then item.card.place(top + item.shift, item.cardBottom - V2.CARD_BOTTOM) end
        end
      end
    end

    -- Navigation: Unterseiten ohne sichtbaren Eintrag fallen weg (layoutNav); fällt die gezeigte weg, springt sie auf die erste
    local function relayoutSidebar(bar)
      local firstShown
      for _, entry in ipairs(bar.entries) do
        entry.visible = hasShownItems[entry.frame] ~= false
        if entry.visible then firstShown = firstShown or entry end
      end
      if bar.shown and hasShownItems[bar.shown.frame] == false and firstShown then showSubPage(bar, firstShown) end
      layoutNav()
    end

    local function relayoutAll()
      for owner in pairs(itemsOf) do relayout(owner) end
      for _, bar in ipairs(sidebars) do relayoutSidebar(bar) end
    end

    -- visible(db) neu prüfen: nur Seiten neu anordnen, auf denen sich etwas geändert hat
    local function syncVisible(db)
      visibleDb = db
      local changed = false
      for owner, list in pairs(itemsOf) do
        for _, item in ipairs(list) do
          local changedHere = item.visible and (item.visible(db) and true or false) == (item.modeHidden == true)
          for _, cell in ipairs(not changedHere and item.cells or {}) do
            if cell.visible and (cell.visible(db) and true or false) == (cell.visibleHidden == true) then changedHere = true end
          end
          if changedHere then
            relayout(owner)
            changed = true
            break
          end
        end
      end
      if changed then for _, bar in ipairs(sidebars) do relayoutSidebar(bar) end end
    end

    -- Modus der Einstellungen angleichen (nach jedem Apply; neu angeordnet wird nur bei einem Wechsel)
    local function syncMode(db)
      local wanted = isAdvanced(db)
      if wanted == advancedShown and modeApplied then return end
      modeApplied = true  -- die erste Anordnung blendet auch die Zeilen "Erweitert (n)" aus, wenn alles gezeigt wird
      advancedShown = wanted
      relayoutAll()
    end

    -- Abschnitt ein- oder ausklappen (Klick auf die Überschrift, Suche)
    function builder.SetCollapsed(item, isCollapsed)
      collapsed[item] = isCollapsed and true or nil
      relayout(item.owner)
      for _, bar in ipairs(sidebars) do relayoutSidebar(bar) end
      finishRefresh()
    end

    -- Eingeklappter Abschnitt: "n von m an" bzw. "alles aus" über seine gezeigten Schalter; nil ohne Schalter oder db
    function builder.SectionCount(section)
      local db = host.db()
      if not db then return nil end
      local on, total = 0, 0
      for _, item in ipairs(itemsOf[section.owner] or {}) do
        if item.section == section and item.cells and not item.modeHidden then
          for _, cell in ipairs(item.cells) do
            if not cell.modeHidden then
              total = total + 1
              if cell.isOn(db) then on = on + 1 end
            end
          end
        end
      end
      if total == 0 then return nil end
      if on == 0 then return L.OPTIONS_SECTION_ALL_OFF end
      return string.format(L.OPTIONS_SECTION_ON, on, total)
    end

    -- Erweiterte Bausteine eines Abschnitts auf- oder zuklappen (Zeile "Erweitert (n)")
    function builder.SetAdvancedOpen(section, isOpen)
      advancedOpen[section] = isOpen and true or nil
      relayout(section.owner)
      for _, bar in ipairs(sidebars) do relayoutSidebar(bar) end
      finishRefresh()
    end

    function builder.IsAdvancedOpen(section)
      return advancedOpen[section] == true
    end

    function builder.IsCollapsed(item)
      return collapsed[item] == true
    end

    -- Abschnitts-Eintrag zu einer Überschrift (Locale-Key) auf einer Unterseite oder Seite (Tests, Suche)
    function builder.SectionOf(labelKey)
      for _, entry in ipairs(searchEntries) do
        if entry.item and entry.item.isSection and entry.title() == L[labelKey] then return entry.item end
      end
    end

    -- Gefundener Eintrag ist ausgeblendet: Modus "Erweitert" bzw. Abschnitt aufklappen
    function unhide(entry)
      local item = entry.item
      if not item then return end
      if (item.modeHidden and not item.visibleHidden)
        or (entry.cell and entry.cell.modeHidden and not entry.cell.visibleHidden) then
        options.advanced.set(true)
      end
      if item.section and collapsed[item.section] then builder.SetCollapsed(item.section, false) end
      if item.isSection and collapsed[item] then builder.SetCollapsed(item, false) end
    end

    -- Für Tests: Trefferzahl (Text) und Dimmung des Navigationseintrags einer Seite oder Unterseite
    function builder.NavHits(labelKey)
      local function of(entry) return entry.hitsText and entry.hitsText:GetText() or "", entry.hitsAlpha or 1 end
      for _, tab in ipairs(pages) do
        if tab.key == labelKey then return of(tab) end
      end
      for _, bar in ipairs(sidebars) do
        for _, sub in ipairs(bar.entries) do
          if sub.key == labelKey then return of(sub) end
        end
      end
    end

    -- Für Tests: Fußhinweis
    function builder.FooterHint() return footerHint:GetText() end

    -- Für Tests: wird der Baustein gerade angezeigt (nicht per Modus oder Einklappen weg)?
    function builder.IsEntryShown(entry)
      if not entry.item then return true end
      return not entry.item.hidden and not (entry.cell and entry.cell.modeHidden)
    end

    -------------------------------------------------------------------------
    -- Zurücksetzen je Unterseite (Roadmap 405): Werte vorher merken (bis /reload), Standard setzen, ein Apply
    -------------------------------------------------------------------------
    local backups = {}  -- [Unterseiten-Eintrag] = { profile, { reset, value }, ... }

    -- Nach einem Profilwechsel gehören die gemerkten Werte zum anderen Profil: verwerfen
    local function backupOf(entry)
      local backup = backups[entry]
      if backup and backup.profile ~= host.db().activeProfile then
        backups[entry], backup = nil, nil
      end
      return backup
    end
    local RESET_POPUP = options.name .. "_RESET_PAGE"

    local function resetsOfPage(entry)
      local list = {}
      for _, item in ipairs(itemsOf[entry.frame] or {}) do
        for _, reset in ipairs(item.resets) do table.insert(list, reset) end
      end
      return list
    end

    -- Unterseite oder Seite (Locale-Key)
    local function subPageEntry(labelKey)
      for _, bar in ipairs(sidebars) do
        for _, entry in ipairs(bar.entries) do
          if entry.key == labelKey then return entry end
        end
      end
      for _, entry in ipairs(pages) do
        if entry.key == labelKey then return entry end
      end
    end

    -- Für Tests: zeigt die Seite bzw. Unterseite (Locale-Key) in der Navigation den Punkt "weicht vom Standard ab"?
    function builder.IsNavChanged(labelKey)
      for _, entry in ipairs(pages) do
        if entry.key == labelKey then return entry.navDot:IsShown() end
      end
      local entry = subPageEntry(labelKey)
      return entry ~= nil and entry.navDot:IsShown()
    end

    -- Unterseite (Locale-Key) auf Standard; false = unbekannt oder nichts zurückzusetzen
    function builder.ResetPage(labelKey)
      local entry = subPageEntry(labelKey)
      local resets = entry and resetsOfPage(entry) or {}
      if #resets == 0 then return false end
      local backup = { profile = host.db().activeProfile }
      for i, reset in ipairs(resets) do backup[i] = { reset = reset, value = reset.get() } end
      for _, reset in ipairs(resets) do reset.set(reset.default()) end
      backups[entry] = backup
      host.print(string.format(L.OPTIONS_RESET_DONE, L[entry.key]))
      applyResets(resets)
      return true
    end

    -- Letztes Zurücksetzen dieser Unterseite rückgängig machen
    function builder.UndoReset(labelKey)
      local entry = subPageEntry(labelKey)
      local backup = entry and backupOf(entry)
      if not backup then return false end
      local resets = {}
      for i, saved in ipairs(backup) do
        saved.reset.set(saved.value)
        resets[i] = saved.reset
      end
      backups[entry] = nil
      host.print(string.format(L.OPTIONS_RESET_UNDONE, L[entry.key]))
      applyResets(resets)
      return true
    end

    -- Schlüssel, die "Standard" auf einer Unterseite zurücksetzt (Tests)
    function builder.ResetCount(labelKey)
      local entry = subPageEntry(labelKey)
      return entry and #resetsOfPage(entry) or 0
    end

    local confirmReset = Widgets.ConfirmPopup(RESET_POPUP, "OPTIONS_RESET_CONFIRM", function(labelKey) builder.ResetPage(labelKey) end)

    -- Seite oder Unterseite, auf die sich Seitenkopf und "Seite zurücksetzen" beziehen
    local function currentEntry()
      if not shownTab then return nil end
      for _, bar in ipairs(sidebars) do
        if bar.tab == shownTab then return bar.shown or shownTab end
      end
      return shownTab
    end

    -- Gruppen der Navigation aus options.groups/pinned: { label = Locale-Key oder nil, pages = { Seiten } }; Seiten ohne
    -- Gruppe landen in der Gruppe mit rest = true (sonst in einer eigenen ohne Überschrift), angeheftete zuletzt
    function builder.NavOrder()
      local byKey, placed, pinned = {}, {}, {}
      for _, entry in ipairs(pages) do byKey[entry.key] = entry end
      for _, key in ipairs(options.pinned or {}) do pinned[key] = true end
      local order, rest = {}, nil
      for _, definition in ipairs(options.groups or {}) do
        local group = { label = definition.label, pages = {} }
        table.insert(order, group)
        rest = rest or (definition.rest and group or nil)
        for _, key in ipairs(definition.pages or {}) do
          local entry = byKey[key]
          if entry and not placed[entry] and not pinned[key] then
            placed[entry] = true
            table.insert(group.pages, entry)
          end
        end
      end
      if not rest then
        rest = { pages = {} }
        table.insert(order, rest)
      end
      local tail = { pages = {} }
      for _, entry in ipairs(pages) do
        if pinned[entry.key] then
          table.insert(tail.pages, entry)
        elseif not placed[entry] then
          table.insert(rest.pages, entry)
        end
      end
      table.insert(order, tail)
      local result = {}
      for _, group in ipairs(order) do
        if #group.pages > 0 then
          for _, entry in ipairs(group.pages) do entry.group = group end
          table.insert(result, group)
        end
      end
      return result
    end

    -- Eintrag der Navigation: fest breit, Text links, zu lange Texte (fr/es) laufen mit "..." aus
    local function placeNavButton(button, indent, y)
      button:ClearAllPoints()
      button:SetPoint("TOPLEFT", nav.content, "TOPLEFT", indent, -y)
      button:SetSidebar(nav.listWidth - indent)
      button:SetSize(nav.listWidth - indent, V2.NAV_ROW - Widgets.LINE_GAP)
      button.label:SetWidth(nav.listWidth - indent - V2.NAV_LABEL_RESERVE)
      button.label:SetJustifyH("LEFT")
      button.label:SetWordWrap(false)
      button:Show()
    end

    -- Navigation anordnen: Gruppen mit ihren Seiten; die gezeigte Seite klappt ihre Unterseiten darunter auf
    function layoutNav()
      if not nav.order then return end
      local y, labels = 0, 0
      for _, group in ipairs(nav.order) do
        if group.label then
          labels = labels + 1
          if y > 0 then y = y + Widgets.GROUP_GAP end
          local text = nav.groupLabels[labels]
          if not text then
            text = nav.content:CreateFontString(nil, "OVERLAY", ns.Theme.Font("note"))
            text:SetJustifyH("LEFT")
            nav.groupLabels[labels] = text
          end
          text:ClearAllPoints()
          text:SetPoint("TOPLEFT", nav.content, "TOPLEFT", V2.NAV_INDENT, -y - Widgets.LINE_GAP)
          text.group = group
          if host.db() then text:SetText(L[group.label]) end  -- beim Laden noch keine Sprache (der Refresh setzt sie)
          text:SetTextColor(unpack(ns.Theme.COLORS.note))
          text:Show()
          y = y + V2.NAV_GROUP_ROW
        end
        for _, entry in ipairs(group.pages) do
          if tabsHidden then
            entry.tabButton:Hide()
          else
            placeNavButton(entry.tabButton, 0, y)
            y = y + V2.NAV_ROW
          end
          for _, bar in ipairs(sidebars) do
            if bar.tab == entry then
              for _, sub in ipairs(bar.entries) do
                local indent = tabsHidden and 0 or V2.NAV_INDENT
                placeNavButton(sub.button, indent, y)  -- auch verborgene behalten Anker und Breite
                if entry == shownTab and sub.visible ~= false then
                  y = y + V2.NAV_ROW
                else
                  sub.button:Hide()
                end
              end
            end
          end
        end
      end
      for i = labels + 1, #nav.groupLabels do nav.groupLabels[i]:Hide() end
      nav.content:SetHeight(math.max(y, 1))
    end

    -- Seitenkopf: Pfad, Titel und "Seite zurücksetzen (n)" (n = Einstellungen der Seite, die vom Standard abweichen; bei
    -- 0 gesperrt) samt "Rückgängig" nach einem Zurücksetzen
    function updateHeader()
      local entry = currentEntry()
      if not (entry and pageHeader.resetButton) then return end
      local reset, undo = pageHeader.resetButton, pageHeader.undoButton
      local count = changedCount(entry.frame)
      reset:SetShown(#resetsOfPage(entry) > 0)
      reset:SetEnabled(count > 0)
      if not host.db() then return end  -- vor dem Login sind die Texte noch nicht bereit (der erste Refresh setzt sie)
      pageHeader.title:SetText(L[entry.key])
      local group = shownTab.group and shownTab.group.label and L[shownTab.group.label]
      local path = entry ~= shownTab and L[shownTab.key] or nil
      pageHeader.path:SetText(group and path and group .. " > " .. path or group or path or "")
      local text = count > 0 and string.format("%s (%d)", L.OPTIONS_RESET_PAGE, count) or L.OPTIONS_RESET_PAGE
      -- Breite für zwei Ziffern fest (nur bei neuem Text messen): eine Zähleränderung misst und ordnet nichts neu an
      if pageHeader.resetBase ~= L.OPTIONS_RESET_PAGE then
        pageHeader.resetBase = L.OPTIONS_RESET_PAGE
        Widgets.SetButtonText(reset, string.format("%s (%d)", L.OPTIONS_RESET_PAGE, 99), RESET_BUTTON_MIN_WIDTH)
        layoutStale = true
      end
      reset:SetText(text)
      undo:SetShown(backupOf(entry) ~= nil)
    end

    local function createHeaderButtons()
      local reset = Widgets.CreateButton(pageHeader, RESET_BUTTON_MIN_WIDTH, BUTTON_HEIGHT, function()
        local entry = currentEntry()
        if entry then confirmReset(L[entry.key], entry.key) end
      end)
      local undo = Widgets.CreateButton(pageHeader, RESET_BUTTON_MIN_WIDTH, BUTTON_HEIGHT, function()
        local entry = currentEntry()
        if entry then builder.UndoReset(entry.key) end
      end)
      pageHeader.resetButton, pageHeader.undoButton = reset, undo
      reset:SetNeutral(true)
      undo:SetNeutral(true)
      reset:SetPoint("TOPRIGHT", pageHeader, "TOPRIGHT", -V2.PAGE_X, -(Widgets.SECTION_GAP - Widgets.LINE_GAP))
      undo:SetPoint("RIGHT", reset, "LEFT", -BUTTON_ROW_GAP, 0)
      addTooltip(reset, "OPTIONS_RESET_PAGE_TIP", localized("OPTIONS_RESET_PAGE"))
      addTooltip(undo, "OPTIONS_RESET_UNDO_TIP", localized("OPTIONS_RESET_UNDO"))
      addRefresher(function()
        if setMeasuredText(undo, "SetText", L.OPTIONS_RESET_UNDO) then
          Widgets.SetButtonText(undo, L.OPTIONS_RESET_UNDO, RESET_BUTTON_MIN_WIDTH)
        end
        updateHeader()
      end, nil)
    end
    createHeaderButtons()

    -------------------------------------------------------------------------
    -- Schalter "Erweitert" unten in der Navigation (Roadmap 402)
    -------------------------------------------------------------------------
    if options.advanced then
      local mode = Widgets.CreateSwitch(nav.frame, function(checked) options.advanced.set(checked) end)
      builder.modeCheckbox = mode
      mode:SetPoint("BOTTOMLEFT", nav.frame, "BOTTOMLEFT", V2.NAV_PAD, V2.NAV_PAD)
      nav.bottomInset = V2.NAV_PAD + Widgets.ROW_COMPACT + Widgets.GROUP_GAP
      anchorNavScroll()
      addTooltip(mode, options.advanced.label .. "_TIP", localized(options.advanced.label))
      addRefresher(function(db)
        mode:SetChecked(isAdvanced(db))
        if setMeasuredText(mode.label, "SetText", L[options.advanced.label]) then
          mode:SetHitRectInsets(0, -(Widgets.CHECKBOX_LABEL_GAP + mode.label:GetStringWidth()), 0, 0)
        end
      end, nil)
    end

    -- Erster Refresh nach dem Laden: Position und zuletzt gezeigte Seite; fehlt die Seite (anderer Client, Modus
    -- "Einfach", Reiter nicht geladen), bleibt bzw. springt die Seitenleiste auf die erste sichtbare
    local function restoreWindow(state)
      stateRestored = true
      if state.point then
        panel:ClearAllPoints()
        panel:SetPoint(state.point, UIParent, state.relativePoint or state.point, state.x or 0, state.y or 0)
      end
      local key = state.sub or state.tab
      if key and builder.ShowPage(key) then
        for _, bar in ipairs(sidebars) do relayoutSidebar(bar) end
      end
      savePage()
    end

    -- Alle Steuerelemente, auch auf verborgenen Seiten (Öffnen, Sprachwechsel, Profilliste)
    function builder.Refresh(db)
      local restore = not stateRestored and windowState()
      if restore then restore = { point = restore.point, relativePoint = restore.relativePoint, x = restore.x,
        y = restore.y, tab = restore.tab, sub = restore.sub } end  -- vor dem Neuordnen lesen, das die Seite wechseln kann
      refreshPending = false
      refreshedLanguage = db.language
      for owner in pairs(stale) do stale[owner] = nil end
      syncMode(db)
      syncVisible(db)
      setMeasuredText(title, "SetText", options.title())  -- Breite zählt für das Suchfeld daneben (fitWidth)
      placeholder:SetText(L.OPTIONS_SEARCH)
      for _, refresher in ipairs(refreshers) do
        refresher.run(db)
      end
      finishRefresh()
      if restore then restoreWindow(restore) end
    end

    -- Nur die sichtbaren; verborgene Seiten merken sich, dass sie beim Zeigen nachholen müssen
    local function refreshVisible(db)
      syncMode(db)
      syncVisible(db)
      setMeasuredText(title, "SetText", options.title())
      for _, refresher in ipairs(refreshers) do
        local owner = refresher.owner
        if not owner or owner:IsVisible() then
          refresher.run(db)
        else
          stale[owner] = true
        end
      end
      finishRefresh()
    end

    function catchUp()
      if not next(stale) or not host.db() or not panel:IsShown() then return end
      local done
      for _, refresher in ipairs(refreshers) do
        local owner = refresher.owner
        if owner and stale[owner] and owner:IsVisible() then
          refresher.run(host.db())
          done = done or {}
          done[owner] = true
        end
      end
      if not done then return end
      for owner in pairs(done) do stale[owner] = nil end
      finishRefresh()
    end

    -- Für ns.RegisterApply: nur das offene Fenster aktualisieren (jede Einstellungsänderung ruft das, auch bei
    -- geschlossenem Fenster); geschlossen holt OnShow es nach. Offen nur die sichtbare Seite, außer nach einem
    -- Sprachwechsel (alle Texte und Breiten neu).
    function builder.RefreshIfShown(db)
      if not panel:IsShown() then
        refreshPending = true
      elseif db.language ~= refreshedLanguage then
        builder.Refresh(db)
      else
        refreshVisible(db)
      end
    end

    panel:SetScript("OnShow", function()
      if refreshPending and host.db() then builder.Refresh(host.db()) else catchUp() end
      layoutSidePanels()  -- Refresh vor dem ersten Zeigen lief bei verstecktem Fenster: Seitenfelder jetzt sichtbar
    end)

    return builder
  end
end)
