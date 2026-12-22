-- LT-814: Zurücksetzen und Suche in Einstellungen und Edit-Modus: Besitzer der Rückfrage, Rückgängig nach
-- Profilwechsel, Textfeld mit Fokus, geschützte Anzeige im Kampf, Regler im Seiten-Reset, Enter in der Suche,
-- Auswahlliste mit eigenem host, Ziehen beim Kampfbeginn.
local L = addon.L
local O = addon.OptionsWindow
local Frames, EditMode, Profiles = addon.Frames, addon.EditMode, addon.Profiles
local db = function() return LevelTimerDB end
wow.login({ level = 20 })
SlashCmdList.LEVELTIMER("config")
local function accept() StaticPopupDialogs[wow.popup.name].OnAccept(nil, wow.popup.data) end

-- "Alle zurücksetzen": der Besitzer steht beim Öffnen fest, auch wenn der Modus danach endet
Frames.SetScale("main", 1.5)
local other = { id = "other", name = "Other", lockKey = "locked" }
EditMode.Enter(other)
EditMode.ConfirmResetAll()
EditMode.Leave()
accept()
expectNear("fremder Reset lässt Level Time stehen", Frames.GetScale("main"), 1.5)

-- Rückgängig nach Profilwechsel schreibt nichts ins neue Profil
Profiles.SaveAs("B")
addon.Set("alertDuration", 5)
Profiles.Switch("Default")
addon.Set("alertDuration", 7)
O.ResetPage("OPTIONS_PAGE_ALERT_KINDS")
Profiles.Switch("B")
expect("Rückgängig im anderen Profil", O.UndoReset("OPTIONS_PAGE_ALERT_KINDS"), false)
expect("B behält seinen Wert", db().alertDuration, 5)

-- Textfeld mit Fokus: Zurücksetzen bleibt beim Verlassen
local function inputWith(text)
  return wow.findFrame(function(f) return f.GetText and f:GetText() == text and f._scripts.OnEditFocusLost ~= nil end)
end
addon.Set("streamLink", "https://twitch.tv/alt")
O.Refresh(db())
local box = inputWith("https://twitch.tv/alt")
box:SetFocus()
addon.Set("streamLink", "")
O.Refresh(db())
box:ClearFocus()
box._scripts.OnEditFocusLost(box)
expect("alter Link nicht erneut gespeichert", db().streamLink, "")

-- Regler und Flüstertext gehören zum Seiten-Reset
local pages = {
  COMFORT_PAGE_CHAT = { chatFontSize = 18 }, COMFORT_PAGE_QUEST_DISPLAY = { questTextSize = 18 },
  COMFORT_PAGE_INTERFACE = { screenBorderTop = 40, screenBorderBottom = 40, screenBorderSides = 40 },
  COMFORT_PAGE_MAPS = { tooltipScale = 1.2 }, OPTIONS_TAB_LFG = { lfgWhisperTemplate = "hallo" },
}
for page, values in pairs(pages) do
  for key, value in pairs(values) do addon.Set(key, value) end
  O.ResetPage(page)
  for key in pairs(values) do expect("Reset " .. key, db()[key], addon.Database.SettingDefault(key)) end
end

-- "Alle zurücksetzen" im Kampf gilt auch für geschützte Anzeigen, gesetzt wird nach dem Kampf
local quest = Frames.Get("questItem").frame
Frames.SetScale("questItem", 1.5)
wow.state.combatLockdown = true
EditMode.ConfirmResetAll()
accept()
expect("Eintrag im Kampf weg", db().frames.questItem, nil)
wow.state.combatLockdown = false
wow.fire("PLAYER_REGEN_ENABLED")
expectNear("Größe nach dem Kampf", quest:GetScale(), 1)
Frames.SetScale("questItem", 1.5)
wow.state.combatLockdown = true
Frames.SetStoredScale("questItem", nil)
wow.state.combatLockdown = false
wow.fire("PLAYER_REGEN_ENABLED")
expectNear("Seiten-Reset im Kampf nachgeholt", quest:GetScale(), 1)

-- Enter nach gelöschter Suche springt nirgends hin
O.ShowPage("OPTIONS_TAB_GENERAL")
local search = wow.findFrame(function(f) return f._scripts.OnEnterPressed ~= nil and f._scripts.OnArrowPressed ~= nil end)
O.SetSearchText("Rekord")
O.SetSearchText("R")
local page = O.CurrentPage()
search._scripts.OnEnterPressed(search)
expect("keine alte Fundstelle", O.CurrentPage(), page)

-- Auswahlliste (mehr als vier) mit eigenem host: Grund der Sperre und Standardwert
local own = { colorChoice = "b" }
local host = {
  db = function() return own end, default = function() return "a" end, copy = function(value) return value end,
  set = function(key, value) own[key] = value end, apply = function() end,
}
local builder = addon.OptionsBuilder.New({ name = "LevelTimerTestChooser", alpha = 1, title = function() return "Test" end })
builder.AddPage("OPTIONS_TAB_GENERAL")
local choices = {}
for i, value in ipairs({ "a", "b", "c", "d", "e" }) do
  choices[i] = { value = value, name = function() return "Wahl " .. value end }
end
builder.AddChooser({ label = "THEME", setting = "colorChoice", choices = choices, host = host,
  disabledTip = "OPTIONS_REQUIRES_OTHER", enabled = function() return false end })
builder.FinishPage()
builder.Finish()
builder.panel:Show()
builder.Refresh(addon.db)
local mark = builder.ChangedMarks()[1]
mark._scripts.OnEnter(mark)
expectTrue("Standard statt aktuellem Wert", (GameTooltip._lines[1] or ""):find("Wahl a", 1, true) ~= nil)
local reason = wow.findFrame(function(f)
  if rawget(f, "_mouse") ~= true or not f._scripts.OnEnter or not f:IsShown() then return false end
  GameTooltip._lines = {}
  f._scripts.OnEnter(f)
  return tostring(GameTooltip._lines[1]):find(L.OPTIONS_REQUIRES_OTHER, 1, true) ~= nil
end)
expectTrue("eigener Sperrgrund", reason ~= nil)

-- Ziehen beim Kampfbeginn: der Rahmen wird losgelassen
addon.Set("showTimer", true)
EditMode.Enter()
local overlay = EditMode.Overlay("main")
local stopped = 0
LevelTimerFrame.StopMovingOrSizing = function() stopped = stopped + 1 end
overlay._scripts.OnDragStart(overlay)
wow.fire("PLAYER_REGEN_DISABLED")
expect("losgelassen", stopped, 1)
overlay._scripts.OnDragStop(overlay)
expect("nicht doppelt", stopped, 1)
expect("keine Fehler", #wow.errors, 0)
