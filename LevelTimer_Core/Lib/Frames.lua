-- Ein Positionssystem für alle verschiebbaren Anzeigen (Hauptfenster, Split-Liste, Einblendungen, Level-Up-Fenster,
-- Zeit-Anzeigen, Quest-Item-Leiste, Stream-Goal-Tracker). Jede Anzeige meldet sich mit Frames.Register an;
-- gespeichert wird je Anzeige db.frames[id] = { point, relPoint, x, y, scale } (fehlende Position = Standard,
-- fehlende Größe = Standard bzw. fallbackScale). Der Edit-Modus (Lib/EditMode.lua) arbeitet nur über diese Liste.
--   Frames.Register({
--     id, frame, label (Locale-Key für den Edit-Modus), default = { Punkt, Bezugspunkt, x, y },
--     defaultScale (Standard 1), fallbackScale() optional (z.B. Split-Liste: Größe des Hauptfensters),
--     keepTopLeft (Größenwechsel hält die linke obere Ecke fest statt des Ankers), dragWhenUnlocked (auch außerhalb
--     des Edit-Modus ziehbar, solange "locked" aus ist), store = { get(), set(entry) } (eigener Speicher, z.B. Stream
--     Goal), onScale(scale) (weitere Rahmen mitskalieren), available() (gibt es die Anzeige in diesem Client),
--     preview(on) (Beispielinhalt im Edit-Modus), hide() (Anzeige ausschalten), settingsPage (Locale-Key des Reiters oder der Unterseite),
--     protected (sichere Kinder: nicht im Kampf ändern), clickable (Anzeige nimmt sonst keine Maus: für den Rechtsklick
--     einschalten), quickMenu = function() -> Einträge
--     (Rechtsklick öffnet statt der Einstellungen das Schnellmenü, Lib/QuickMenu.lua; die Einstellungen stehen darin),
--     owner = { id, name, lockKey } (Addon, dem die Anzeige gehört; fehlt = dieses Addon: Frames.DefaultOwner. Edit-Modus und
--     Sperre gelten je Besitzer; lockKey = Einstellung "Elemente sperren", Standard "locked"),
--     rightClickSettings = false (Rechtsklick gehört der Anzeige selbst), shiftRightClick = { run, label }
--     (Shift+Rechtsklick führt run statt der Einstellungen aus; label = Locale-Key der Zeile im Bedienhinweis)
--   })
-- Rechtsklick außerhalb des Edit-Modus öffnet die Unterseite settingsPage (Roadmap 404), außer bei geschützten
-- Anzeigen (sichere Knöpfe) und rightClickSettings = false; ein zweiter Rechtsklick schließt sie wieder.
-- Ein Profilwechsel bringt neue Tabellen mit: daran erkennt das Apply, dass eine Anzeige an ihre neue Stelle muss.
LevelTimerCore.Define("Frames", function(_, ns)

  ns.RegisterDefaults({
    settings = {
      locked = false,
    },
  })
  local Widgets = ns.Widgets

  local Frames = {
    MIN_SCALE = 0.5,
    MAX_SCALE = 2,
  }
  ns.Frames = Frames

  -- Standardpositionen der Anzeigen, die sonst übereinander lägen (nur für nie verschobene Anzeigen; wer verschoben hat,
  -- behält die eigene Stelle). Ein Eintrag hier ersetzt das default der Anmeldung. Spalten am oberen Rand: links die
  -- Zeit-Anzeigen (Lagerfeuer/Essen/Schlafsack), rechts Flug und Dungeonquests.
  Frames.DEFAULT_SLOTS = {
    camp = { "TOP", "TOP", -330, -230 },
    food = { "TOP", "TOP", -330, -300 },
    sleep = { "TOP", "TOP", -330, -370 },
    flight = { "TOP", "TOP", 330, -160 },
    dungeonQuestHint = { "TOP", "TOP", 330, -300 },
    levelUp = { "CENTER", "CENTER", 0, 150 },
    swingTimer = { "CENTER", "CENTER", 0, -250 },
    streamGoalBingo = { "LEFT", "LEFT", 40, 100 },
  }

  -- Besitzer der Anzeigen dieses Addons; Battle Time in Level Time meldet mit ns.EDIT_OWNER eigene Anzeigen an
  local defaultOwner
  function Frames.DefaultOwner()
    defaultOwner = defaultOwner or { id = ns.ADDON_ID, name = ns.DISPLAY_NAME, lockKey = "locked" }
    return defaultOwner
  end

  local SCALE_EPSILON = 0.001
  local registry = {}  -- id -> Anmeldung
  local order = {}     -- Anmeldungen in Reihenfolge

  -- Untergrenze: MIN_SCALE oder, mit Mindestschriftgröße (Theme), so groß, dass die kleinste Schrift lesbar bleibt
  function Frames.ClampScale(scale)
    local minimum = math.max(Frames.MIN_SCALE, ns.Theme.MinReadableScale() or 0)
    return math.max(minimum, math.min(Frames.MAX_SCALE, scale))
  end

  function Frames.Get(id)
    return registry[id]
  end

  -- Vorschau aus den Einstellungen: zeigt den Beispielinhalt der Anmeldung (preview wie im Edit-Modus) für
  -- PREVIEW_SECONDS und blendet ihn danach wieder aus, außer der Edit-Modus läuft inzwischen (der steuert dann selbst).
  -- Ein erneuter Klick verlängert die Vorschau. false, wenn die Anzeige keine Vorschau kennt.
  Frames.PREVIEW_SECONDS = 5
  local previewTokens = {}

  function Frames.Preview(id)
    local reg = registry[id]
    if not (reg and reg.preview) then return false end
    previewTokens[id] = (previewTokens[id] or 0) + 1
    local token = previewTokens[id]
    reg.preview(true)
    C_Timer.After(Frames.PREVIEW_SECONDS, function()
      if previewTokens[id] ~= token or (ns.EditMode and ns.EditMode.IsActive(reg)) then return end
      reg.preview(false)
    end)
    return true
  end

  -- Vorschau als Umschalter (Einstellungen, "Vorschau beenden"): bleibt an bis SetPreview(id, false); beendet auch eine
  -- laufende zeitlich begrenzte Vorschau. Beim Ausschalten im Edit-Modus bleibt der Beispielinhalt (der steuert ihn).
  local previewing = {}

  function Frames.SetPreview(id, on)
    local reg = registry[id]
    if not (reg and reg.preview) then return false end
    previewTokens[id] = (previewTokens[id] or 0) + 1
    previewing[id] = on and true or nil
    if on or not (ns.EditMode and ns.EditMode.IsActive(reg)) then reg.preview(on and true or false) end
    return true
  end

  function Frames.IsPreviewing(id)
    return previewing[id] == true
  end

  -- Alle Anmeldungen, die es in diesem Client gibt, in Anmeldereihenfolge
  -- Mit owner nur dessen Anzeigen
  function Frames.All(owner)
    local list = {}
    for _, reg in ipairs(order) do
      if (not owner or reg.owner.id == owner.id) and (not reg.available or reg.available()) then table.insert(list, reg) end
    end
    return list
  end

  ---------------------------------------------------------------------------
  -- Speicher
  ---------------------------------------------------------------------------
  local function entryOf(reg)
    if reg.store then return reg.store.get() end
    local frames = ns.db and ns.db.frames
    return frames and frames[reg.id]
  end

  -- Eintrag anlegen, falls es noch keinen gibt; gilt sofort als angewendet (kein Sprung zum Standard)
  local function ensureEntry(reg)
    local entry = entryOf(reg)
    if entry then return entry end
    entry = {}
    if reg.store then
      reg.store.set(entry)
    else
      ns.db.frames = ns.db.frames or {}
      ns.db.frames[reg.id] = entry
    end
    reg.applied = entry
    return entry
  end

  local function hasPosition(entry)
    return entry ~= nil and entry.point ~= nil
  end

  function Frames.GetScale(id)
    local reg = registry[id]
    local entry = entryOf(reg)
    local scale = entry and entry.scale or (reg.fallbackScale and reg.fallbackScale()) or reg.defaultScale or 1
    return Frames.ClampScale(scale)
  end

  -- true, sobald der Spieler die Anzeige verschoben hat (sonst gilt die Standardposition)
  function Frames.HasPosition(id)
    return hasPosition(entryOf(registry[id]))
  end

  -- Gespeicherte Position { point, relPoint, x, y } oder die Standardposition
  function Frames.GetPosition(id)
    local reg = registry[id]
    local entry = entryOf(reg)
    if hasPosition(entry) then return entry.point, entry.relPoint, entry.x, entry.y end
    return unpack(reg.default)
  end

  local function blocked(reg)
    if reg.protected and InCombatLockdown() then
      reg.pending = true  -- nach dem Kampf nachholen
      return true
    end
    return false
  end

  ---------------------------------------------------------------------------
  -- Anwenden
  ---------------------------------------------------------------------------
  -- Ankerabstände zählen in der Skalierung des Rahmens. Die Standardposition ist für die Standardgröße gedacht: ohne
  -- gespeicherte Position wird ihr Abstand umgerechnet, sonst spränge eine nie verschobene Anzeige mit dem Größenregler
  -- (Level-Up-Fenster bei 200 % von 150 auf 300 px über der Mitte).
  local function placeAt(reg)
    local point, relPoint, x, y = Frames.GetPosition(reg.id)
    if not hasPosition(entryOf(reg)) then
      local factor = (reg.defaultScale or 1) / reg.frame:GetScale()
      x, y = x * factor, y * factor
    end
    reg.frame:ClearAllPoints()
    reg.frame:SetPoint(point, UIParent, relPoint, x, y)
  end

  -- Gespeicherte Abstände gelten in der Skalierung des Rahmens, daher zuerst skalieren, dann setzen
  function Frames.Restore(id)
    local reg = registry[id]
    if blocked(reg) then return end
    reg.applied, reg.positioned = entryOf(reg), true
    local scale = Frames.GetScale(id)
    reg.frame:SetScale(scale)
    placeAt(reg)
    if reg.onScale then reg.onScale(scale) end
  end

  local function savePosition(reg)
    local point, _, relPoint, x, y = reg.frame:GetPoint()
    local entry = ensureEntry(reg)
    entry.point, entry.relPoint, entry.x, entry.y = point, relPoint, x, y
  end

  -- Neue Größe bei stehender Position: Ankerabstände umrechnen, damit die Anzeige stehen bleibt (bzw. ihre linke
  -- obere Ecke bei keepTopLeft)
  local function rescale(reg, scale)
    local frame = reg.frame
    local old = frame:GetScale()
    if math.abs(old - scale) <= SCALE_EPSILON then return end
    if reg.keepTopLeft then
      Widgets.SetScaleKeepingTopLeft(frame, scale)
      savePosition(reg)
    else
      local entry = entryOf(reg)
      frame:SetScale(scale)
      if hasPosition(entry) then
        entry.x, entry.y = entry.x * old / scale, entry.y * old / scale
      end
      placeAt(reg)
    end
    if reg.onScale then reg.onScale(scale) end
  end

  -- Nach einer Einstellungsänderung: anderes Profil (neue Tabelle) = neu setzen, sonst nur die Größe nachführen
  local function sync(reg)
    if blocked(reg) then return end
    if not reg.positioned or entryOf(reg) ~= reg.applied then
      Frames.Restore(reg.id)
    else
      rescale(reg, Frames.GetScale(reg.id))
    end
  end

  -- Größe setzen (Regler, Mausrad im Edit-Modus, Ziehgriff); die Anzeige folgt sofort, das Apply der übrigen
  -- Module (Regler-Anzeige) läuft verzögert
  function Frames.SetScale(id, scale)
    local reg = registry[id]
    if blocked(reg) then return end
    ensureEntry(reg).scale = Frames.ClampScale(scale)
    rescale(reg, Frames.GetScale(id))
    for _, other in ipairs(order) do
      if other ~= reg and other.fallbackScale then sync(other) end  -- z.B. Split-Liste ohne eigene Größe
    end
    ns.RequestApply()
  end

  -- Gespeicherte eigene Größe (nil = Standard bzw. die des Hauptfensters); für Zurücksetzen und Rückgängig in den
  -- Einstellungen, die Position bleibt dabei stehen
  function Frames.GetStoredScale(id)
    local entry = entryOf(registry[id])
    return entry and entry.scale
  end

  function Frames.SetStoredScale(id, scale)
    local reg = registry[id]
    ensureEntry(reg).scale = scale and Frames.ClampScale(scale) or nil
    if blocked(reg) then return end
    rescale(reg, Frames.GetScale(id))
    ns.RequestApply()
  end

  -- Position übernehmen, wie sie der Rahmen gerade hat (nach dem Ziehen)
  function Frames.SavePosition(id)
    savePosition(registry[id])
  end

  -- Position setzen (Edit-Modus: Einrasten, Pfeiltasten)
  function Frames.SetPosition(id, point, relPoint, x, y)
    local reg = registry[id]
    if blocked(reg) then return end
    local entry = ensureEntry(reg)
    entry.point, entry.relPoint, entry.x, entry.y = point, relPoint, x, y
    placeAt(reg)
  end

  -- Position und Größe auf Standard; der Eintrag fällt sofort weg, nur das Setzen wartet ggf. auf das Kampfende
  function Frames.Reset(id)
    local reg = registry[id]
    if reg.store then
      reg.store.set(nil)
    elseif ns.db.frames then
      ns.db.frames[id] = nil
    end
    Frames.Restore(id)
  end

  -- /lt reset: alle Anzeigen des Besitzers (Standard: dieses Addon)
  function Frames.ResetAll(owner)
    owner = owner or Frames.DefaultOwner()
    for _, reg in ipairs(order) do
      if reg.owner.id == owner.id then Frames.Reset(reg.id) end
    end
    ns.ApplySettings()
  end

  -- Ziehen außerhalb des Edit-Modus nur bei Anzeigen mit dragWhenUnlocked und ohne "locked"; Anzeigen mit sicheren
  -- Kindern nie im Kampf (StartMoving ist dort gesperrt)
  function Frames.CanDrag(reg)
    if reg.protected and InCombatLockdown() then return false end
    if ns.EditMode and ns.EditMode.IsActive(reg) then return true end
    return reg.dragWhenUnlocked == true and not (ns.db and ns.db[reg.owner.lockKey])
  end

  -- true während des Ziehens und bis zum nächsten Frame danach: Linksklick-Aktionen (OnMouseUp) der Anzeige springen
  -- dann nicht an (z.B. Einklappen über den Kopf der Schlachtfeld-Anzeige)
  function Frames.IsDragging(id)
    local reg = registry[id]
    return reg ~= nil and reg.dragging == true
  end

  ---------------------------------------------------------------------------
  -- Bedienhinweis (UX W22): was Rechtsklick, Ziehen, Griff und /lt edit bei dieser Anzeige tun, je eine Zeile
  ---------------------------------------------------------------------------
  function Frames.ActionsText(id)
    local reg = registry[id]
    if not reg then return nil end
    local L = ns.L
    local lines = {}
    if reg.settingsPage and not reg.protected and reg.rightClickSettings ~= false then
      table.insert(lines, reg.quickMenu and L.FRAME_ACTION_QUICKMENU or L.FRAME_ACTION_SETTINGS)
      if reg.shiftRightClick then table.insert(lines, L[reg.shiftRightClick.label]) end
    end
    if Frames.CanDrag(reg) then table.insert(lines, L.FRAME_ACTION_DRAG) end
    if reg.resizable then table.insert(lines, L.FRAME_ACTION_RESIZE) end
    table.insert(lines, L.FRAME_ACTION_EDIT)
    return table.concat(lines, "\n")
  end

  -- actionsTip = true (nur der Bedienhinweis) oder function() -> Erklärung davor (nil = nur der Hinweis); Titel aus
  -- actionsTitle() oder dem Namen der Anzeige; noTipInCombat = im Kampf kein Tooltip. Im Edit-Modus kein Tooltip (die Leiste erklärt)
  local function attachActionsTip(reg)
    local title = reg.actionsTitle or function() return ns.L[reg.label] end
    Widgets.AttachTooltip(reg.frame, title, function()
      if ns.EditMode and ns.EditMode.IsActive(reg) then return nil end
      -- mehrzeiliger Hinweis stört im Kampf
      if reg.noTipInCombat and UnitAffectingCombat("player") then return nil end
      local actions = Frames.ActionsText(reg.id)
      local intro = type(reg.actionsTip) == "function" and reg.actionsTip() or nil
      if not intro then return actions end
      return intro .. "\n\n" .. actions
    end)
  end

  ---------------------------------------------------------------------------
  -- Anmeldung
  ---------------------------------------------------------------------------
  function Frames.Register(config)
    assert(not registry[config.id], "frame id registered twice: " .. config.id)
    local reg = config
    reg.owner = reg.owner or Frames.DefaultOwner()
    reg.default = Frames.DEFAULT_SLOTS[reg.id] or reg.default
    registry[reg.id] = reg
    table.insert(order, reg)
    local frame = reg.frame
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    if reg.settingsPage and not reg.protected and reg.rightClickSettings ~= false then
      if reg.clickable then frame:EnableMouse(true) end
      frame:HookScript("OnMouseUp", function(_, mouseButton)
        if mouseButton ~= "RightButton" or (ns.EditMode and ns.EditMode.IsActive(reg)) then return end
        if reg.shiftRightClick and IsShiftKeyDown() then
          reg.shiftRightClick.run()
          return
        end
        if reg.quickMenu and ns.QuickMenu then
          ns.QuickMenu.Toggle(reg)
        elseif ns.ToggleOptionsPage then
          ns.ToggleOptionsPage(reg.settingsPage)
        end
      end)
    end
    if reg.actionsTip then attachActionsTip(reg) end
    if reg.dragWhenUnlocked then
      frame:RegisterForDrag("LeftButton")
      frame:SetScript("OnDragStart", function(self)
        if not Frames.CanDrag(reg) then return end
        reg.dragging = true
        self:StartMoving()
      end)
      frame:SetScript("OnDragStop", function(self)
        -- Kampf begann während des Ziehens: Loslassen nach dem Kampf nachholen (PLAYER_REGEN_ENABLED)
        if reg.protected and InCombatLockdown() then
          reg.dragStopPending = true
          return
        end
        self:StopMovingOrSizing()
        savePosition(reg)
        -- erst nach dem OnMouseUp desselben Loslassens zurücksetzen
        C_Timer.After(0, function() reg.dragging = false end)
      end)
    end
    return reg
  end

  ns.OnLogin(function()
    for _, reg in ipairs(order) do
      reg.positioned = false  -- auch nach ns.DeleteCharacter neu setzen
      Frames.Restore(reg.id)
    end
  end)

  ns.RegisterApply(function()
    for _, reg in ipairs(order) do sync(reg) end
  end)

  ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
    for _, reg in ipairs(order) do
      if reg.dragStopPending then
        reg.dragStopPending = false
        reg.dragging = false
        reg.frame:StopMovingOrSizing()
        savePosition(reg)
      end
      if reg.pending then
        reg.pending = false
        sync(reg)
      end
    end
  end)
end)
