-- Chat-Befehl /bt (auch /battletime), mit und ohne Level Time: ohne Angabe (und mit "settings") die Einstellungen, mit
-- Level Time dessen Reiter Battle Time; "history" den Verlauf (mit Level Time die Schlachtfeld-Tabellen in dessen Fenster).
-- "edit" schaltet den Layout-Modus um (Lib/EditMode.lua), "help" listet alles.
local _, ns = ...
local L = ns.L

local HISTORY_TAB = "HISTORY_TAB_BATTLEGROUNDS"
local SETTINGS_PAGE = "OPTIONS_TAB_BATTLETIME"  -- mit Level Time dessen Reiter Battle Time

local function showHistory()
  if ns.HOSTED then
    ns.HistoryWindow.ShowView(HISTORY_TAB)
  else
    ns.ShowHistory()
  end
end

local function showSettings()
  ns.ShowOptionsPage(SETTINGS_PAGE)
end

-- /bt preview av|ab|wsg|ds|off: Schlachtfeld-Fenster mit Beispieldaten; ohne Angabe oder mit Unbekanntem geht es zum
-- nächsten Schlachtfeld der Reihe (nach dem letzten aus)
local function preview(rest)
  local Status = ns.BattlegroundStatus
  local key = (rest or ""):lower():match("%S+")
  if key == "off" then
    Status.AnnouncePreview(Status.SetPreview(nil))
  elseif Status.IsPreviewKey(key) then
    Status.AnnouncePreview(Status.SetPreview(key))
  else
    Status.CyclePreview()  -- meldet selbst
  end
end

local function showHelp()
  for line in (ns.HOSTED and L.BT_HELP_HOSTED or L.BT_HELP):gmatch("[^\n]+") do ns.Print(line) end
end

ns.SlashCommands.Register({
  id = "BATTLETIME",
  names = { "/battletime", "/bt" },
  commands = {
    [""] = showSettings,
    settings = showSettings,
    history = showHistory,
    edit = function() ns.EditMode.Toggle(ns.EDIT_OWNER) end,
    preview = preview,
    help = showHelp,
  },
  onUnknown = showHelp,
})
