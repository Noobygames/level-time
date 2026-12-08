-- Chat-Befehl /bt (auch /battletime), mit und ohne Level Time. Allein: ohne Angabe die Einstellungen, "history" den
-- Verlauf. Mit Level Time gehört der Verlauf zu dessen Fenster: ohne Angabe und mit "history" die Schlachtfeld-Tabellen
-- dort, "settings" die Seite Zeit-Anzeigen. "edit" schaltet den Edit-Modus um (Lib/EditMode.lua), "help" listet alles.
local _, ns = ...
local L = ns.L

local HISTORY_TAB = "HISTORY_TAB_BATTLEGROUNDS"
local SETTINGS_PAGE = "OPTIONS_TAB_TIME_DISPLAYS"  -- mit Level Time die Seite mit dem Abschnitt Schlachtfeld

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

local function showHelp()
  for line in (ns.HOSTED and L.BT_HELP_HOSTED or L.BT_HELP):gmatch("[^\n]+") do ns.Print(line) end
end

ns.SlashCommands.Register({
  id = "BATTLETIME",
  names = { "/battletime", "/bt" },
  commands = {
    [""] = ns.HOSTED and showHistory or showSettings,
    settings = showSettings,
    history = showHistory,
    edit = function() ns.EditMode.Toggle() end,
    help = showHelp,
  },
  onUnknown = showHelp,
})
