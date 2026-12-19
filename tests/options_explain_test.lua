-- LT-655 und LT-645: ausgegraute Bausteine zeigen weiter ihren Tooltip und nennen den Grund ("Erst „X“ einschalten",
-- "Du bist in keiner Gilde."); Vorschau-Knöpfe schalten an und aus und enden beim Seitenwechsel und beim Schließen.
local L = addon.L
local options = addon.OptionsWindow
local Frames = addon.Frames

local function checkboxOf(text)
  return wow.findFrame(function(f)
    local label = rawget(f, "label")
    return label and label._text == text and rawget(f, "_checked") ~= nil and f._scripts.OnClick ~= nil
  end)
end

-- Sperre über einem Baustein: Kind mit Maus und Tooltip
local function lockOf(frame)
  return wow.findFrame(function(f)
    return f:GetParent() == frame and rawget(f, "_mouse") == true and f._scripts.OnEnter ~= nil
      and rawget(f, "_normalTexture") == ""
  end)
end

local function hover(frame)
  frame._scripts.OnEnter(frame)
  return GameTooltip:GetText(), (GameTooltip._lines or {})[1] or ""
end

wow.state.inGuild = false
wow.login()
addon.Set("optionsAdvanced", true)
addon.Set("bgDisplay", false)
SlashCmdList.LEVELTIMER("config")
options.ShowPage("OPTIONS_TAB_BATTLETIME")

-- Unteroption: gesperrt, Tooltip mit eigenem Text und Grund
local queue = checkboxOf(L.BG_QUEUE_TOGGLE)
expectTrue("Unteroption gefunden", queue ~= nil)
local lock = lockOf(queue)
expectTrue("Sperre gezeigt", lock ~= nil and lock:IsShown())
local title, body = hover(lock)
expect("Titel = Beschriftung", title, L.BG_QUEUE_TOGGLE)
expectTrue("eigener Tooltip", body:find(L.BG_QUEUE_TOGGLE_TIP, 1, true) ~= nil)
expectTrue("Grund nennt den Schalter", body:find(string.format(L.OPTIONS_REQUIRES, L.BG_DISPLAY_TOGGLE), 1, true) ~= nil)
addon.Set("bgDisplay", true)
expect("Sperre weg", lock:IsShown(), false)

-- Gilden-Teilen ohne Gilde
local guild = checkboxOf(L.BG_SHARE_QUEUE_GUILD_TOGGLE)
local guildLock = lockOf(guild)
expectTrue("Gilde: gesperrt", guildLock ~= nil and guildLock:IsShown())
_, body = hover(guildLock)
expectTrue("Gilde: Grund", body:find(L.BG_SHARE_QUEUE_NO_GUILD, 1, true) ~= nil)
wow.state.inGuild = true
options.Refresh(LevelTimerDB)
expect("in Gilde: frei", guildLock:IsShown(), false)

-- Vorschau als Umschalter
options.ShowPage("OPTIONS_PAGE_WINDOW")
local function previewButton(text)
  return wow.findFrame(function(f)
    local label = rawget(f, "label")
    return label and label._text == text and f:IsVisible() and f._scripts.OnClick ~= nil
  end)
end
-- Level-Up-Fenster: Umschalter statt Blitz-Vorschau
options.ShowPage("OPTIONS_PAGE_LEVEL_UP")
local lu = previewButton(L.LEVEL_UP_PREVIEW)
expectTrue("Level-Up-Vorschau-Knopf", lu ~= nil)
lu._scripts.OnClick(lu, "LeftButton")
wow.advance(Frames.PREVIEW_SECONDS * 4)
expect("Level-Up-Vorschau bleibt", Frames.IsPreviewing("levelUp"), true)
lu._scripts.OnClick(lu, "LeftButton")
expect("Level-Up-Vorschau aus", Frames.IsPreviewing("levelUp"), false)

options.ShowPage("OPTIONS_PAGE_WINDOW")
local button = previewButton(L.MAIN_WINDOW_PREVIEW)
expectTrue("Vorschau-Knopf", button ~= nil)
button._scripts.OnClick(button, "LeftButton")
expect("Vorschau an", Frames.IsPreviewing("main"), true)
wow.advance(Frames.PREVIEW_SECONDS * 4)
expect("Vorschau ohne Zeitablauf", Frames.IsPreviewing("main"), true)
expect("Knopf heißt jetzt beenden", button:GetText(), L.OPTIONS_PREVIEW_STOP)
button._scripts.OnClick(button, "LeftButton")
expect("Vorschau aus", Frames.IsPreviewing("main"), false)
expect("Knopf wieder Vorschau", button:GetText(), L.MAIN_WINDOW_PREVIEW)

button._scripts.OnClick(button, "LeftButton")
options.ShowPage("OPTIONS_PAGE_LAYOUT")
expect("Seitenwechsel beendet", Frames.IsPreviewing("main"), false)
options.ShowPage("OPTIONS_PAGE_WINDOW")
button._scripts.OnClick(button, "LeftButton")
LevelTimerOptions:Hide()
expect("Schließen beendet", Frames.IsPreviewing("main"), false)

-- Battle Time: jeder Klick das nächste Schlachtfeld, Seitenwechsel beendet die Vorschau
SlashCmdList.LEVELTIMER("config")
options.ShowPage("OPTIONS_TAB_BATTLETIME")
local bt = previewButton(L.BT_PREVIEW)
expectTrue("BT-Vorschau-Knopf", bt ~= nil)
bt._scripts.OnClick(bt, "LeftButton")
local first = addon.BattlegroundPreviewKey()
expectTrue("BT-Vorschau an", first ~= nil)
bt._scripts.OnClick(bt, "LeftButton")
expectTrue("nächstes Schlachtfeld", addon.BattlegroundPreviewKey() ~= nil and addon.BattlegroundPreviewKey() ~= first)
expectTrue("Knopf nennt nächsten Schritt", bt:GetText() ~= L.BT_PREVIEW)
for _ = 1, 4 do
  if bt:GetText() == L.OPTIONS_PREVIEW_STOP then break end
  bt._scripts.OnClick(bt, "LeftButton")
end
expect("letzter Schritt: Vorschau beenden", bt:GetText(), L.OPTIONS_PREVIEW_STOP)
bt._scripts.OnClick(bt, "LeftButton")
expect("beendet", addon.BattlegroundPreviewKey(), nil)
expect("Knopf wieder Starttext", bt:GetText(), L.BT_PREVIEW)
bt._scripts.OnClick(bt, "LeftButton")
options.ShowPage("OPTIONS_PAGE_WINDOW")
expect("Seitenwechsel beendet BT-Vorschau", addon.BattlegroundPreviewKey(), nil)
-- Anderswo gestartet (Befehl, Schnellmenü): Seitenwechsel und Schließen lassen sie laufen
addon.CycleBattlegroundPreview()
options.ShowPage("OPTIONS_TAB_BATTLETIME")
LevelTimerOptions:Hide()
expectTrue("fremde Vorschau läuft weiter", addon.BattlegroundPreviewKey() ~= nil)
addon.StopBattlegroundPreview()

expect("keine Fehler", #wow.errors, 0)
