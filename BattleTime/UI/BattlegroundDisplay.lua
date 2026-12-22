-- Schlachtfeld-Anzeige (Daten: Assist/BattlegroundStatus.lua, Einstellung bgDisplay): kleines Fenster im Theme-Stil
-- (Frame LevelTimerBattleground, Edit-Modus-ID "battleground"). Von oben: Kopfzeile (im Schlachtfeld der Kartenname in
-- Akzentfarbe, Spielstand bzw. Start-Countdown rechtsbündig; draußen nur der Abschnittstitel "Warteschlange" gedimmt)
-- mit Trenner, Warteschlangen als Balken gegen die Schätzung (UI/QueueBar.lua, Zeitspalten untereinander), im
-- Alteractal die Stände von Türmen und Friedhöfen je Fraktion, Ziele als Eroberungsbalken (UI/CaptureBar.lua,
-- kürzeste Zeit zuerst, Klick teilt die Zeit) und unter einem Trenner die Marken (Symbol, gedimmt).
-- Start-Countdown (Option, Blizzards eigenen auszublenden: UI/GameStartTimer.lua) und Geistheiler-Welle sind ebenfalls
-- Countdown-Balken, jede Balkenart einzeln abschaltbar. Flaggenträger (Leben) stehen wie die Generäle als Balken, eine
-- fallen gelassene Flagge als Countdown bis zur Rückkehr (Assist/BattlegroundFlags.lua). Einladungen (Einlass bereit)
-- stehen als Countdown-Balken vorn
-- und spielen einmal bei 10 s einen Ton (bgReadySound);
-- tot im Schlachtfeld kommt ein Balken bis zur nächsten Geistheiler-Welle. Ein Klick auf den Kopf klappt das Fenster
-- im Schlachtfeld auf die Kopfzeile ein (Uhr und Spielstand); der Zustand liegt in der Einstellung
-- bgDisplayCollapsed (übersteht Rahmen-Reset und Profilwechsel). Ohne Inhalt bleibt es verborgen. Aktualisierung im Ein-Sekunden-Takt
-- (ns.Every, nur solange die Anzeige an ist), Texte nur bei Änderung gesetzt.
local _, ns = ...
if ns.INERT then return end  -- veraltete Basis oder Level Time: Platzhalter-Namespace, keine Rahmen anlegen
local L = ns.L
local Status = ns.BattlegroundStatus

local BattlegroundDisplay = {}
ns.BattlegroundDisplay = BattlegroundDisplay

local UPDATE_SECONDS = 1
local MIN_LABEL_WIDTH = 140
local MAX_LABEL_WIDTH = 360  -- breitere Zeilen brechen um
local PADDING = 8
local GROUP_GAP = 4  -- zwischen Kopfzeile, Textblöcken, Balken und Marken
local BATTLEGROUND_WIDTH = 240  -- im Schlachtfeld feste Breite (wie die Spalte "Ziele" der Übersicht); Namen kürzen im Balken
local TITLE_STATE_GAP = 12  -- Mindestabstand zwischen Titel und Spielstand
local PANEL_ALPHA = 0.8
local SECONDS_PER_MINUTE = 60
local BAR_HEIGHT = 16
local BAR_GAP = 4
local DIVIDER_HEIGHT = 1
local MARK_ICON = "|T%s:0|t "  -- Markensymbol in Zeilenhöhe vor der Kurzform
local PREVIEW_DURATION = 449
local READY_SOUND = SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959  -- wie Alerts.PlaySound, in allen Clients gleich
local READY_SOUND_SECONDS = 10  -- Ton einmal ab dieser Restzeit
local FRAME_ID = "battleground"
local startTotal = 0  -- größte Restzeit des laufenden Start-Countdowns (Balkenlänge)
local FACTION_TINT = { Horde = "bad", Alliance = "info" }  -- wie die Übersicht (DESIGN.md)
-- Vorschau im Edit-Modus (Texte erst beim Aufruf, damit die Sprache stimmt)
local function previewQueue()
  return {
    { name = L.BG_PREVIEW_MAP, ready = true, seconds = 74, total = 80 },
    { name = L.BG_PREVIEW_MAP, waited = 65, estimated = 180 },
  }
end
local function previewObjectives()
  return {
    { name = L.BG_PREVIEW_STABLES, seconds = 12, total = 60, attacker = "Alliance" },
    { name = L.BG_PREVIEW_FORGE, seconds = 41, total = 60, attacker = "Horde" },
  }
end

-- Balkenarten einzeln abschaltbar (LT-647); Warteschlange: bgDisplayQueue, Start: bgBarStart (UI/GameStartTimer.lua)
ns.RegisterDefaults({ settings = { bgBarReady = true, bgBarSpirit = true, bgGroupQueueWindow = false, battleTimeLocked = false } })

local frame = CreateFrame("Frame", ns.GlobalName("Battleground"), UIParent, "BackdropTemplate")
frame:SetSize(MIN_LABEL_WIDTH + 2 * PADDING, 40)
frame:Hide()
ns.Theme.RegisterPanel(frame, PANEL_ALPHA)
local function newText(justify, colorName)
  local fontString = frame:CreateFontString(nil, "OVERLAY", ns.Theme.Font("body"))
  fontString:SetJustifyH(justify)
  if colorName then fontString:SetTextColor(ns.Theme.RGB(colorName)) end
  return fontString
end
local title = newText("LEFT", "accent")
-- Zeichen für ein-/ausgeklappt als Textur (Pfeil-Zeichen fehlen in Standardschriften): "+" = eingeklappt, "-" = ausgeklappt
local COLLAPSE_ICON_SIZE = 12
local COLLAPSED_TEXTURE = "Interface\\Buttons\\UI-PlusButton-Up"
local EXPANDED_TEXTURE = "Interface\\Buttons\\UI-MinusButton-Up"
local collapseIcon = frame:CreateTexture(nil, "OVERLAY")
collapseIcon:SetSize(COLLAPSE_ICON_SIZE, COLLAPSE_ICON_SIZE)
local state = newText("RIGHT")        -- Spielstand bzw. Countdown, rechtsbündig in der Kopfzeile
local queueBars = {}
local function newDivider()
  local line = frame:CreateTexture(nil, "ARTWORK")
  line:SetHeight(DIVIDER_HEIGHT)
  line:SetColorTexture(ns.Theme.RGB("divider"))
  return line
end
local headerLine, footLine, groupLine = newDivider(), newDivider(), newDivider()
local standingText = newText("LEFT")
local groupText = newText("LEFT")  -- Warteschlangen von Gilde und Freunden (UI/BattlegroundGroupQueueLines.lua)
local tail = newText("LEFT", "muted")  -- Marken, gedimmt
local bars = {}
local bossBars = {}  -- Gesundheitsbalken der Generäle (Alteractal)
local shownText = ""

local previewing = false

-- "m:ss"
local function minutes(seconds)
  seconds = math.max(0, math.floor(seconds + 0.5))
  return string.format("%d:%02d", math.floor(seconds / SECONDS_PER_MINUTE), seconds % SECONDS_PER_MINUTE)
end
BattlegroundDisplay.Minutes = minutes

-- Restzeit eines Ziels; "~" vor einer geschätzten Zeit (Standarddauer unbekannter Schlachtfelder)
local function timeText(entry)
  return (entry.estimated and "~" or "") .. minutes(entry.seconds)
end
BattlegroundDisplay.TimeText = timeText

local function queueLine(queue)
  if queue.seconds then
    return string.format(L.BG_OBJECTIVE_LINE, queue.ready and string.format(L.BG_QUEUE_READY, queue.name) or queue.name,
      minutes(queue.seconds))
  end
  if queue.estimated then
    return string.format(L.BG_QUEUE_LINE_ESTIMATE, queue.name, minutes(queue.waited), minutes(queue.estimated))
  end
  return string.format(L.BG_QUEUE_LINE, queue.name, minutes(queue.waited))
end

-- Spielstand: voller Text (Zeilen, Tests) und kurzer Text für die Kopfzeile (läuft: nur die Dauer)
local function matchLine()
  if Status.IsPreparing() then
    local left = Status.StartSecondsLeft()
    local text = left and string.format(L.BG_STATE_PREPARING_TIME, minutes(left)) or L.BG_STATE_PREPARING
    return text, text
  end
  if Status.IsEngaged() then
    local duration = Status.Duration()
    return duration and string.format(L.BG_STATE_RUNNING, minutes(duration)) or nil, duration and minutes(duration) or nil
  end
  if Status.IsEnded() then
    local winner = Status.Winner()
    local text = winner and string.format(L.BG_STATE_ENDED_WINNER, winner == "Horde" and L.THEME_HORDE or L.THEME_ALLIANCE)
      or L.BG_STATE_ENDED
    return text, text
  end
  return nil
end

BattlegroundDisplay.MatchLine = matchLine  -- Spielstandtext (auch von der Übersicht genutzt)

-- Fraktionsname in der Farbe der Fraktion
local function factionName(faction)
  local text = faction == "Horde" and L.THEME_HORDE or L.THEME_ALLIANCE
  return ns.Theme.Hex(FACTION_TINT[faction]) .. text .. "|r"
end

-- Türme und Friedhöfe je Fraktion (nur Alteractal) als zwei Zeilen, Fraktionsnamen farbig; leer ohne Stand.
-- Auch von der Shift+Tab-Übersicht genutzt.
function BattlegroundDisplay.StandingLines()
  local standing = Status.Standing()
  if not standing then return {} end
  local horde, alliance = standing.towers.Horde, standing.towers.Alliance
  return {
    string.format(L.BG_OVERVIEW_TOWERS, factionName("Horde"), horde.standing, horde.total, factionName("Alliance"),
      alliance.standing, alliance.total),
    string.format(L.BG_OVERVIEW_GRAVEYARDS, factionName("Horde"), standing.graveyards.Horde, factionName("Alliance"),
      standing.graveyards.Alliance),
  }
end

-- Spielstand der Teams als eine Zeile ("Allianz 1130 : 960 Horde", im Alteractal als Verstärkung); nil ohne lesbaren
-- Stand oder bei abgeschalteter Einstellung. Auch von der Shift+Tab-Übersicht genutzt.
function BattlegroundDisplay.ScoreLine()
  if not ns.BattlegroundSettings.Get("bgDisplayScore") then return nil end
  local scores, reinforcements = Status.ShownScores()
  if not scores then return nil end
  return string.format(reinforcements and L.BG_REINFORCEMENTS_LINE or L.BG_SCORE_LINE, factionName("Alliance"), scores.Alliance,
    scores.Horde, factionName("Horde"))
end

-- Siegprognose als Zeilen (Sieger, Zeit, Endstand; "braucht N Basen"; Hinweis bei angenommenen Raten); leer ohne
-- Prognose, ohne laufendes Spiel oder bei abgeschalteter Einstellung
function BattlegroundDisplay.ForecastLines()
  local lines = {}
  local running = Status.IsEngaged()
  if Status.MatchState() == nil then  -- Classic Era: läuft, solange weder Countdown noch Sieger
    local winner = GetBattlefieldWinner and GetBattlefieldWinner()
    running = Status.ShowsBattleground() and not Status.IsPreparing() and not ns.IsSecret(winner) and winner == nil
  end
  if not (ns.BattlegroundSettings.Get("bgDisplayForecast") and running) then return lines end
  local forecast = ns.BattlegroundForecast.Current()
  if not forecast or forecast.done then return lines end
  table.insert(lines, string.format(L.BG_FORECAST_WINS, factionName(forecast.side), minutes(forecast.left), forecast.Alliance,
    forecast.Horde))
  if forecast.need then
    local behind = forecast.side == "Horde" and "Alliance" or "Horde"
    table.insert(lines, string.format(forecast.need == 1 and L.BG_FORECAST_NEED_ONE or L.BG_FORECAST_NEED, factionName(behind),
      forecast.need))
  end
  return lines
end

local function objectiveLine(objective)
  return string.format(L.BG_OBJECTIVE_LINE, objective.name, timeText(objective))
end

-- Inhalt: { queue, state, stateShort, standing, bosses, objectives, foot }; Listen leer, state/stateShort nil ohne Spielstand
local function sections()
  local content = { queue = {}, standing = {}, bosses = {}, objectives = {}, foot = {} }
  for _, queue in ipairs(Status.Queues()) do
    if (queue.ready and ns.db.bgBarReady) or (not queue.ready and ns.db.bgDisplayQueue) then table.insert(content.queue, queue) end
  end
  -- mit eigenem Fenster stehen die Gruppen dort, nicht hier (UI/BattlegroundGroupQueueWindow.lua)
  content.group = ns.db.bgGroupQueueWindow and {} or ns.BattlegroundGroupQueueLines.Lines()
  if Status.ShowsBattleground() then
    local wave = ns.db.bgBarSpirit and Status.SpiritHealerSeconds()
    if wave then
      table.insert(content.queue, { name = L.BG_SPIRIT_HEALER, seconds = wave, total = Status.SPIRIT_WAVE_SECONDS, spirit = true })
    end
    local startLeft = ns.db.bgBarStart and Status.IsPreparing() and Status.StartSecondsLeft()
    startTotal = startLeft and math.max(startTotal, startLeft) or 0
    if startLeft then
      table.insert(content.queue, { name = L.BG_STATE_PREPARING, seconds = startLeft, total = startTotal, start = true })
    end
    if ns.db.bgBarFlagReturn then
      for _, bar in ipairs(ns.BattlegroundFlags.Returns()) do table.insert(content.queue, bar) end
    end
    content.state, content.stateShort = matchLine()
    if startLeft then content.state, content.stateShort = nil, nil end  -- die Zeit steht im Balken
    if ns.BattlegroundSettings.Get("bgDisplayObjectives") then
      content.objectives = Status.Objectives()
      content.standing = BattlegroundDisplay.StandingLines()
    end
    if ns.BattlegroundSettings.Get("bgDisplayBosses") then content.bosses = ns.BattlegroundBosses.Seen() end
    if ns.BattlegroundSettings.Get("bgDisplayCarriers") then  -- Flaggenträger als Balken wie die Generäle
      for _, entry in ipairs(ns.BattlegroundFlags.Carriers()) do table.insert(content.bosses, entry) end
    end
    local scoreLine = BattlegroundDisplay.ScoreLine()
    if scoreLine then table.insert(content.standing, 1, scoreLine) end
    for _, line in ipairs(BattlegroundDisplay.ForecastLines()) do table.insert(content.standing, line) end
  end
  -- Marken im Schlachtfeld oder solange eine Warteschlange läuft; sonst wäre das Fenster mit Marken im Beutel nie weg
  local active = #content.queue + #content.objectives + (content.state and 1 or 0) > 0
  if ns.BattlegroundMarks.IsEnabled() and (active or Status.ShowsBattleground()) then
    local marks, total, rate = ns.BattlegroundMarks.Get()
    local parts = {}
    for _, mark in ipairs(marks) do
      if mark.count > 0 or mark.gained > 0 then
        table.insert(parts, (mark.icon and string.format(MARK_ICON, mark.icon) or "") .. L[mark.label] .. " " .. mark.count)
      end
    end
    if #parts > 0 then
      table.insert(content.foot, string.format(L.BG_MARKS_LINE, table.concat(parts, " · ")))
      if total > 0 then
        local single = total == 1  -- "+1 Marke" statt "+1 Marken"
        table.insert(content.foot, rate and string.format(single and L.BG_MARKS_GAINED_RATE_ONE or L.BG_MARKS_GAINED_RATE, total, rate)
          or string.format(single and L.BG_MARKS_GAINED_ONE or L.BG_MARKS_GAINED, total))
      end
    end
  end
  return content
end

-- Alle Zeilen der Anzeige als Text in der Reihenfolge des Fensters (ohne Kopfzeilentitel und Farbcodes)
local function textLines(content)
  local lines = {}
  for _, queue in ipairs(content.queue) do table.insert(lines, queueLine(queue)) end
  for _, line in ipairs(content.group or {}) do
    table.insert(lines, (line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t ", "")))
  end
  if content.state then table.insert(lines, content.state) end
  for _, line in ipairs(content.standing) do
    table.insert(lines, (line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")))
  end
  for _, entry in ipairs(content.bosses) do table.insert(lines, entry.boss.name) end
  for _, objective in ipairs(content.objectives) do table.insert(lines, objectiveLine(objective)) end
  for _, line in ipairs(content.foot) do table.insert(lines, (line:gsub("|T.-|t ", ""))) end
  return lines
end

-- Alle Zeilen der Anzeige als Text (Liste von Strings, leer = nichts zu zeigen)
function BattlegroundDisplay.Lines()
  return textLines(sections())
end

local function barAt(index)
  if not bars[index] then bars[index] = ns.CaptureBar.Create(frame, { height = BAR_HEIGHT, share = true }) end
  return bars[index]
end

local function bossBarAt(index)
  if not bossBars[index] then bossBars[index] = ns.BossBar.Create(frame, BAR_HEIGHT) end
  return bossBars[index]
end

local function queueBarAt(index)
  if not queueBars[index] then queueBars[index] = ns.QueueBar.Create(frame, BAR_HEIGHT) end
  return queueBars[index]
end

-- Warteschlangen-Balken füllen; liefert natürliche Breite und die gemeinsamen Breiten der beiden Zeitspalten
local function measureQueue(queues)
  local nameWidth, waitedWidth, estimateWidth = 0, 0, 0
  for index, queue in ipairs(queues) do
    local name, waited, estimate = queueBarAt(index):Measure(queue)
    nameWidth, waitedWidth = math.max(nameWidth, name), math.max(waitedWidth, waited)
    estimateWidth = math.max(estimateWidth, estimate)
  end
  if #queues == 0 then return 0, 0, 0 end
  return ns.QueueBar.Width(nameWidth, waitedWidth, estimateWidth), waitedWidth, estimateWidth
end

-- Warteschlangen-Balken unter y setzen; liefert das neue y
local function placeQueue(queues, width, waitedWidth, estimateWidth, y)
  for index, bar in ipairs(queueBars) do
    local queue = queues[index]
    bar:SetShown(queue ~= nil)
    if queue then
      bar:Layout(queue, width, waitedWidth, estimateWidth)
      bar:ClearAllPoints()
      bar:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, -y)
      y = y + BAR_HEIGHT + BAR_GAP
    end
  end
  return #queues > 0 and y - BAR_GAP + GROUP_GAP or y
end

-- Trenner über die Innenbreite bei y; liefert das neue y
local function placeDivider(line, shown, y)
  line:SetShown(shown)
  if not shown then return y end
  line:ClearAllPoints()
  line:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, -y)
  line:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PADDING, -y)
  return y + DIVIDER_HEIGHT + GROUP_GAP
end

-- Textblock setzen und natürliche Breite messen
local function measure(fontString, lines)
  fontString:SetWidth(0)
  ns.Widgets.SetTextIfChanged(fontString, table.concat(lines, "\n"))
  fontString:SetShown(#lines > 0)
  return #lines > 0 and (fontString:GetStringWidth() or 0) or 0
end

-- Textblock unter y (Abstand vom oberen Rand) setzen; liefert das neue y
local function place(fontString, width, y)
  if not fontString:IsShown() then return y end
  fontString:SetWidth(width)
  fontString:ClearAllPoints()
  fontString:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, -y)
  return y + (fontString:GetStringHeight() or 0) + GROUP_GAP
end

-- Einmaliger Ton, wenn eine Einladung unter READY_SOUND_SECONDS fällt; vergessen, sobald sie weg ist
local soundPlayed = {}
local function playReadySound(queues)
  local ready = {}
  for _, queue in ipairs(queues) do
    if queue.ready then
      ready[queue.name] = true
      if queue.seconds <= READY_SOUND_SECONDS and not soundPlayed[queue.name] then
        soundPlayed[queue.name] = true
        if ns.db.bgReadySound and PlaySound then PlaySound(READY_SOUND) end
      end
    end
  end
  for name in pairs(soundPlayed) do
    if not ready[name] then soundPlayed[name] = nil end
  end
end

-- Eingeklappt gilt nur im Schlachtfeld (draußen stehen dort nur Einladungen und Warteschlangen)
local function isCollapsed()
  return ns.db.bgDisplayCollapsed == true
end

local function refresh()
  local content = { queue = {}, standing = {}, bosses = {}, objectives = {}, foot = {} }
  if previewing then
    content.queue, content.objectives = previewQueue(), previewObjectives()
    content.state = string.format(L.BG_STATE_RUNNING, minutes(PREVIEW_DURATION))
    content.stateShort = minutes(PREVIEW_DURATION)
  elseif Status.IsEnabled() then
    content = sections()
    -- Ton auch bei ausgeblendeten Warteschlangen und Einladungsbalken (Option hängt nur an der Schlachtfeld-Anzeige)
    playReadySound(Status.Queues())
  else
    playReadySound({})
  end
  local lines = textLines(content)
  if #lines == 0 then
    shownText = ""
    frame:Hide()
    return
  end
  shownText = table.concat(lines, "\n")
  if not previewing and isCollapsed() and Status.ShowsBattleground() then
    -- Einladung und Geistheiler-Welle bleiben sichtbar: ihre Zeit ist dringend, auch wenn das Fenster zugeklappt ist
    local urgent = {}
    for _, queue in ipairs(content.queue) do
      if queue.ready or queue.spirit or queue.start or queue.flag then table.insert(urgent, queue) end
    end
    content = { queue = urgent, standing = {}, bosses = {}, objectives = {}, foot = {}, state = content.state,
      stateShort = content.stateShort }
    lines = textLines(content)
  end

  -- Kopf: im Schlachtfeld (und in der Vorschau) Fenstertitel, draußen gibt es nur Warteschlangen und Marken
  local inBattleground = previewing or Status.ShowsBattleground()
  title:SetWidth(0)
  ns.Widgets.SetTextIfChanged(title, inBattleground and (Status.MapName() or L.EDIT_FRAME_BATTLEGROUND) or L.BG_QUEUE_HEADER)
  title:SetTextColor(ns.Theme.RGB(inBattleground and "accent" or "labelText"))
  -- Breite folgt dem Inhalt (natürliche Breite von Text und Balken messen, dann begrenzen)
  state:SetWidth(0)
  ns.Widgets.SetTextIfChanged(state, content.stateShort or "")
  local showIcon = Status.ShowsBattleground() and not previewing
  local titleX = showIcon and PADDING + COLLAPSE_ICON_SIZE + TITLE_STATE_GAP / 2 or PADDING
  collapseIcon:SetShown(showIcon)
  collapseIcon:SetTexture(isCollapsed() and COLLAPSED_TEXTURE or EXPANDED_TEXTURE)
  collapseIcon:ClearAllPoints()
  collapseIcon:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, -PADDING)
  local headerWidth = (titleX - PADDING) + (title:GetStringWidth() or 0)
    + (content.stateShort and TITLE_STATE_GAP + (state:GetStringWidth() or 0) or 0)
  local queueWidth, waitedWidth, estimateWidth = measureQueue(content.queue)
  local labelWidth = math.max(MIN_LABEL_WIDTH, headerWidth, queueWidth,
    measure(standingText, content.standing), measure(tail, content.foot), measure(groupText, content.group or {}))
  if Status.ShowsBattleground() then
    -- Namen der Ziele ändern die Breite nicht (sonst springt der linke Rand); breiterer Text darf sie vergrößern
    labelWidth = math.max(BATTLEGROUND_WIDTH, labelWidth)
  end
  for index in ipairs(content.bosses) do bossBarAt(index) end  -- Balken vor dem Platzieren anlegen
  for index, objective in ipairs(content.objectives) do
    local bar = barAt(index)
    if not Status.ShowsBattleground() then
      bar:SetEntry(objective)
      labelWidth = math.max(labelWidth, bar:GetWidth() or 0)
    end
  end
  labelWidth = math.min(MAX_LABEL_WIDTH, labelWidth)

  title:ClearAllPoints()
  title:SetPoint("TOPLEFT", frame, "TOPLEFT", titleX, -PADDING)
  state:SetShown(content.stateShort ~= nil)
  state:ClearAllPoints()
  state:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PADDING, -PADDING)
  local below = #lines > (content.state and 1 or 0)  -- Spielstand steht im Kopf; Trenner nur mit Inhalt darunter
  local y = placeDivider(headerLine, below, PADDING + (title:GetStringHeight() or 0) + GROUP_GAP)
  y = placeQueue(content.queue, labelWidth, waitedWidth, estimateWidth, y)
  y = placeDivider(groupLine, #(content.group or {}) > 0, y)  -- Gilde & Freunde abgesetzt von den eigenen Schlangen
  y = place(groupText, labelWidth, y)
  y = place(standingText, labelWidth, y)
  for index, bar in ipairs(bossBars) do
    local entry = content.bosses[index]
    bar:SetShown(entry ~= nil)
    if entry then
      bar:SetEntry(entry, labelWidth)
      bar:ClearAllPoints()
      bar:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, -y)
      y = y + BAR_HEIGHT + BAR_GAP
    end
  end
  if #content.bosses > 0 then y = y - BAR_GAP + GROUP_GAP end
  for index, bar in ipairs(bars) do
    local objective = content.objectives[index]
    bar:SetShown(objective ~= nil)
    if objective then
      bar:EnableMouse(not previewing and not Status.PreviewKey())  -- in der Vorschau bleibt das Fenster im Edit-Modus greifbar
      bar:SetEntry(objective, labelWidth)
      bar:ClearAllPoints()
      bar:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, -y)
      y = y + BAR_HEIGHT + BAR_GAP
    end
  end
  if #content.objectives > 0 then y = y - BAR_GAP + GROUP_GAP end
  y = placeDivider(footLine, #content.foot > 0, y)
  y = place(tail, labelWidth, y)
  frame:SetWidth(labelWidth + 2 * PADDING)
  frame:SetHeight(y - GROUP_GAP + PADDING)
  frame:Show()
end

function BattlegroundDisplay.IsCollapsed() return isCollapsed() end

function BattlegroundDisplay.ToggleCollapsed()
  -- draußen wirkt Einklappen nicht; sonst startete das nächste Schlachtfeld unerwartet eingeklappt
  if not Status.ShowsBattleground() then return end
  ns.Set("bgDisplayCollapsed", not isCollapsed())
  refresh()
end

function BattlegroundDisplay.Shown() return frame:IsShown() end
-- Angezeigter Inhalt als Text (Ziele als "Name: m:ss"-Zeilen)
function BattlegroundDisplay.Text() return shownText end
-- Sichtbare Warteschlangen-Balken (Tests): { { name, waited, estimate, waitedRight, fill, overdue } }
function BattlegroundDisplay.QueueRows()
  local shown = {}
  for _, bar in ipairs(queueBars) do
    if bar:IsShown() then
      local point = bar.waited._points[#bar.waited._points]
      table.insert(shown, { name = bar.label._text, waited = bar.waited._text, estimate = bar.estimate._text,
        waitedRight = point[4], fill = bar.progressBar:GetProgress(), overdue = bar.overdue })
    end
  end
  return shown
end

-- Kopfzeilentitel (Tests)
function BattlegroundDisplay.Title() return title._text end

-- Sichtbare Gesundheitsbalken der Generäle (Tests): { { key } }
function BattlegroundDisplay.BossBars()
  local shown = {}
  for _, bar in ipairs(bossBars) do
    if bar:IsShown() then table.insert(shown, bar) end
  end
  return shown
end

function BattlegroundDisplay.Bars()
  local shown = {}
  for _, bar in ipairs(bars) do
    if bar:IsShown() then table.insert(shown, bar) end
  end
  return shown
end

ns.Frames.Register({
  id = "battleground", frame = frame, owner = ns.EDIT_OWNER, label = "EDIT_FRAME_BATTLEGROUND",
  default = { "TOPRIGHT", "TOPRIGHT", -20, -330 },
  settingsPage = ns.HOSTED and "OPTIONS_TAB_BATTLETIME" or "BT_SECTION_WINDOW", clickable = true,
  dragWhenUnlocked = true,
  actionsTip = function() return L.BG_ACTIONS_TIP end,
  -- Rechtsklick: Schalter der Anzeige direkt am Fenster (Lib/QuickMenu.lua), dazu Ausblenden und alle Einstellungen
  quickMenu = function()
    local items = {
      { label = "BG_QUEUE_TOGGLE", setting = "bgDisplayQueue" },
      { label = "BG_OBJECTIVES_TOGGLE", setting = "bgDisplayObjectives" },
      { label = "BG_MARKS_TOGGLE", setting = "bgDisplayMarks" },
      { label = "BG_MAP_HUD_TOGGLE", setting = "bgDisplayMap" },  -- Standard aus, hier mit einem Klick an
      { label = "BG_READY_SOUND_TOGGLE", setting = "bgReadySound" },
    }
    -- im echten Schlachtfeld gibt es keine Vorschau
    if not Status.IsInBattleground() then table.insert(items, { label = "BT_PREVIEW", run = function() Status.CyclePreview() end }) end
    return items
  end,
  preview = function(on)
    previewing = on and true or false
    refresh()
  end,
  hide = function()
    Status.SetPreview(nil)  -- sonst hielte die Vorschau das Fenster sichtbar
    ns.SetBatch(function(db) db.bgDisplay = false end)
  end,
})

-- Linksklick auf den Kopf (oberste Zeile) klappt ein oder aus, nicht im Edit-Modus
frame:HookScript("OnMouseUp", function(self, mouseButton)
  if mouseButton ~= "LeftButton" or previewing or (ns.EditMode and ns.EditMode.IsActive()) then return end
  -- Loslassen nach dem Verschieben klappt nicht um (IsDragging fehlt in älterem Level Time als Gastgeber)
  if ns.Frames.IsDragging and ns.Frames.IsDragging(FRAME_ID) then return end
  local _, cursorY = GetCursorPosition()
  local top = self:GetTop()
  if top and (top - cursorY / self:GetEffectiveScale()) <= PADDING + (title:GetStringHeight() or 0) + GROUP_GAP then
    BattlegroundDisplay.ToggleCollapsed()
  end
end)

-- Altes Feld aus v4.1.0 (db.frames.battleground.collapsed) einmal in die Einstellung übernehmen
ns.OnLogin(function()
  local stored = ns.db.frames and ns.db.frames[FRAME_ID]
  if stored and stored.collapsed ~= nil then
    if stored.collapsed == true then ns.db.bgDisplayCollapsed = true end
    stored.collapsed = nil
  end
end)

ns.Every(UPDATE_SECONDS, refresh, function() return Status.IsEnabled() or frame:IsShown() end)
ns.RegisterApply(refresh)
