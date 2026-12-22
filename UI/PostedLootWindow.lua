-- Fenster "Gepostete Beute" (Einstellung postedLoot): zeigt, was ein Beutemeister im Chat gepostet hat
-- (Tracking/PostedLoot.lua), und bei einer Würfel-Aufforderung den Gegenstand mit Symbol, Restzeit, Knöpfen zum
-- Würfeln und der Übersicht aller Würfe (höchster zuerst, eigener markiert). Frühere Gegenstände stehen darunter mit
-- Gewinner. RandomRoll ist keine geschützte Funktion; das Fenster funktioniert daher auch im Kampf.
-- Knöpfe: 1-100 und 1-99 (Hauptwurf/Nebenwurf, wie bei Beutemeistern üblich), Schließen beendet die Aufforderung und
-- blendet das Fenster aus, bis etwas Neues gepostet wird. Position/Größe über Lib/Frames.lua (Id "postedLoot").
local _, ns = ...
local L = ns.L
local PostedLoot = ns.PostedLoot
local Theme = ns.Theme

local PostedLootWindow = {}
ns.PostedLootWindow = PostedLootWindow

local MAX_ROLL_LINES = 8
local MAX_HISTORY_LINES = 4
local ROLL_MAIN, ROLL_OFF = 100, 99
local BUTTON_HEIGHT = ns.Widgets.ROW_COMPACT
local BUTTON_GAP = 8
local DEFAULT_POS = { "RIGHT", "RIGHT", -40, 0 }
local FALLBACK_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

local card, buttons
local previewing = false

local function colored(color, text)
  return Theme.Hex(color) .. text .. "|r"
end

local function itemID(link)
  return tonumber((link:match("item:(%d+)")))
end

-- Zeilen der Würfel-Übersicht; Rückgabe: Text
function PostedLootWindow.RollLines(entry, me)
  local rolls = PostedLoot.SortedRolls(entry)
  if #rolls == 0 then return colored("muted", L.POSTED_LOOT_NO_ROLLS) end
  local lines = {}
  for index, roll in ipairs(rolls) do
    if index > MAX_ROLL_LINES then
      lines[#lines + 1] = colored("muted", string.format(L.POSTED_LOOT_MORE, #rolls - MAX_ROLL_LINES))
      break
    end
    local line = string.format("%d  %s  (%d-%d)", roll.roll, roll.name, roll.min, roll.max)
    if index == 1 then line = colored("good", line) elseif roll.name == me then line = colored("accent", line) end
    lines[#lines + 1] = line
  end
  return table.concat(lines, "\n")
end

local function historyLines(skip)
  local lines, shown = {}, 0
  local list = PostedLoot.All()
  for index = #list, 1, -1 do
    local entry = list[index]
    if entry ~= skip and shown < MAX_HISTORY_LINES then
      shown = shown + 1
      local winner = PostedLoot.Winner(entry)
      local detail = winner and string.format(L.POSTED_LOOT_WINNER, winner.name, winner.roll)
        or (entry.poster and string.format(L.POSTED_LOOT_BY, entry.poster) or "")
      lines[#lines + 1] = entry.link .. " " .. colored("muted", detail)
    end
  end
  return table.concat(lines, "\n")
end

-- Sichtbarer Eintrag (nil = nichts zu zeigen): die offene Aufforderung, sonst der zuletzt gepostete
local function current()
  local list = PostedLoot.All()
  local entry = PostedLoot.Active() or list[#list]
  if not entry or entry.dismissed then return nil end
  local limit = PostedLoot.Active() == entry and PostedLoot.SHOW_SECONDS or PostedLoot.IDLE_SECONDS
  if GetTime() - entry.at > limit then return nil end
  return entry
end

local function sample()
  local entry = { link = L.LOOT_ROLL_SAMPLE_ITEM_1, at = GetTime(), poster = "A", rolls = {} }
  for index, roll in ipairs({ { "A", 87, 100 }, { "B", 54, 100 }, { "C", 99, 99 } }) do
    entry.rolls[index] = { name = roll[1], roll = roll[2], min = 1, max = roll[3], order = index }
  end
  return entry
end

function PostedLootWindow.Refresh()
  if not ns.db then return end
  local wasShown = card.frame:IsShown()
  local entry = previewing and sample() or current()
  if not entry or not ns.db.postedLoot then
    card.frame:Hide()
    if wasShown then ns.RefreshTasks() end
    return
  end
  local isRequest = previewing or PostedLoot.Active() == entry
  local body = isRequest and (PostedLootWindow.RollLines(entry, ns.Client.FullName("player")) .. "\n") or ""
  local history = historyLines(entry)
  if history ~= "" then body = body .. "\n" .. colored("muted", L.POSTED_LOOT_HISTORY) .. "\n" .. history end
  local note = entry.poster and string.format(L.POSTED_LOOT_BY, entry.poster) or ""
  if isRequest and entry.endsAt then
    note = string.format(L.POSTED_LOOT_COUNTDOWN, math.max(0, math.ceil(entry.endsAt - GetTime()))) .. "  " .. note
  end
  local id = itemID(entry.link)
  card.Set({ color = { Theme.RGB("accent") }, texture = id and ns.Items.GetIcon(id) or FALLBACK_ICON,
    title = entry.link, body = (note ~= "" and (colored("muted", note) .. "\n") or "") .. body,
    content = { frame = buttons.frame, height = BUTTON_HEIGHT } })
  for _, button in ipairs(buttons.roll) do button:SetEnabled(isRequest) end
  card.frame:Show()
  if not wasShown then ns.RefreshTasks() end  -- Sekundentakt (ns.Every) nur bei sichtbarem Fenster
end

local function doRoll(max)
  if RandomRoll then RandomRoll(1, max) end
end

local function createButtons()
  local frame = CreateFrame("Frame", nil, card.frame)
  local list = {}
  local previous
  for _, max in ipairs({ ROLL_MAIN, ROLL_OFF }) do
    local button = ns.Widgets.CreateButton(frame, 70, BUTTON_HEIGHT, function() doRoll(max) end)
    button.max = max
    ns.Widgets.AttachTooltip(button, function() return string.format(L.POSTED_LOOT_ROLL, max) end,
      function() return max == ROLL_MAIN and L.POSTED_LOOT_ROLL_MAIN_TIP or L.POSTED_LOOT_ROLL_OFF_TIP end)
    button:SetPoint("LEFT", previous or frame, previous and "RIGHT" or "LEFT", previous and BUTTON_GAP or 0, 0)
    list[#list + 1] = button
    previous = button
  end
  local close = ns.Widgets.CreateButton(frame, 70, BUTTON_HEIGHT, function()
    local entry = current()
    if entry then entry.dismissed = true end  -- eine neue Würfel-Aufforderung hebt das auf
    PostedLoot.CloseRequest()
    PostedLootWindow.Refresh()
  end)
  close:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
  return { frame = frame, roll = list, close = close }
end

card = ns.Card.Create(ns.GlobalName("PostedLoot"), { bodySpacing = ns.Widgets.LINE_GAP, width = 340 })
card.frame:SetFrameStrata("DIALOG")
ns.Widgets.EnableItemLinks(card.frame)  -- Links im Text: Tooltip, Shift-Klick
buttons = createButtons()
PostedLootWindow.buttons = buttons

ns.Frames.Register({
  id = "postedLoot", frame = card.frame, label = "EDIT_FRAME_POSTED_LOOT", default = DEFAULT_POS,
  settingsPage = "OPTIONS_PAGE_LOOT_ROLLS", clickable = true, dragWhenUnlocked = true,
  preview = function(on)
    previewing = on and true or false
    PostedLootWindow.Refresh()
  end,
  hide = function()
    ns.SetBatch(function(db) db.postedLoot = false end)
  end,
})

PostedLoot.OnChange(PostedLootWindow.Refresh)

-- Restzeit und Ablauf: Sekundentakt nur, solange das Fenster steht
ns.Every(1, PostedLootWindow.Refresh, function() return card.frame:IsShown() and not previewing end)

-- Knopftexte erst mit geladenen Texten (und bei jedem Sprachwechsel)
ns.RegisterApply(function()
  for _, button in ipairs(buttons.roll) do
    ns.Widgets.SetButtonText(button, string.format(L.POSTED_LOOT_ROLL, button.max), 70)
  end
  ns.Widgets.SetButtonText(buttons.close, L.POSTED_LOOT_PASS, 70)
  PostedLootWindow.Refresh()
end)
