-- Einstellungsfenster von Battle Time allein (ohne Level Time): eine Seite mit Verlauf-Knopf und den Abschnitten Fenster,
-- Karte, Rangliste, Je Schlachtfeld und Allgemein. Mit Level Time stehen dieselben Schalter auf dessen Reiter Battle Time
-- (UI/Options/Battleground.lua dort); Aufbau, Tooltips und Aktualisierung übernimmt LevelTimer_Core/Lib/OptionsBuilder.lua.
local _, ns = ...
if ns.HOSTED then return end
local L = ns.L
local Builder = ns.OptionsBuilder
local Frames = ns.Frames

local SCALE_STEP = 5  -- Prozent je Schritt des Größenreglers

local builder = Builder.New({
  name = ns.GlobalName("Options"),
  alpha = 1,  -- Einstellungsfenster deckend (DESIGN.md)
  title = function() return ns.DISPLAY_NAME .. " - " .. L.SETTINGS end,
  hideSingleTab = true,
})
local toggle = Builder.Toggle

-- Unteroption: ausgegraut, solange der Schalter darüber aus ist; der Tooltip nennt ihn
local function dependent(definition, ...)
  return Builder.Requires(definition, "any", { ... })
end

local function toPercent(fraction)
  return math.floor(fraction * 100 + 0.5)
end

-- Größe der Schlachtfeld-Anzeige (Frames, db.frames[id].scale); der Edit-Modus ändert sie auch per Mausrad
local function addFrameScaleSlider(label, id)
  builder.AddSlider({
    label = label,
    min = toPercent(Frames.MIN_SCALE),
    max = toPercent(Frames.MAX_SCALE),
    step = SCALE_STEP,
    get = function() return toPercent(Frames.GetScale(id)) end,
    set = function(value) Frames.SetScale(id, value / 100) end,
    format = function(value) return value .. "%" end,
    reset = { get = function() return Frames.GetStoredScale(id) end, set = function(scale) Frames.SetStoredScale(id, scale) end,
      default = function() return nil end },
  })
end

builder.AddPage("SECTION_BATTLEGROUND")
-- Verlauf ganz oben: der häufigste Weg von hier
builder.AddButton("BT_OPEN_HISTORY", function() ns.ShowHistory() end)
builder.AddSection("BT_SECTION_WINDOW")
builder.AddToggles({
  toggle("BG_DISPLAY_TOGGLE", "bgDisplay"),
  dependent(toggle("BG_QUEUE_TOGGLE", "bgDisplayQueue"), "bgDisplay"),
  dependent(toggle("BG_READY_SOUND_TOGGLE", "bgReadySound"), "bgDisplay"),
  dependent(toggle("BG_BAR_READY_TOGGLE", "bgBarReady"), "bgDisplay"),
  dependent(toggle("BG_BAR_SPIRIT_TOGGLE", "bgBarSpirit"), "bgDisplay"),
  dependent(toggle("BG_BAR_START_TOGGLE", "bgBarStart"), "bgDisplay"),
  dependent(toggle("BG_HIDE_GAME_START_TOGGLE", "bgHideGameStart"), "bgBarStart"),
  dependent(toggle("BG_BAR_FLAG_RETURN_TOGGLE", "bgBarFlagReturn"), "bgDisplay"),
  toggle("BT_LOCK_FRAME", ns.LOCK_SETTING),
  dependent(toggle("BG_OBJECTIVES_TOGGLE", "bgDisplayObjectives"), "bgDisplay"),
  dependent(toggle("BG_SCORE_TOGGLE", "bgDisplayScore"), "bgDisplay"),
  dependent(toggle("BG_FORECAST_TOGGLE", "bgDisplayForecast"), "bgDisplay"),
  dependent(toggle("BG_BOSSES_TOGGLE", "bgDisplayBosses"), "bgDisplay", "bgDisplayMap"),
  dependent(toggle("BG_CARRIERS_TOGGLE", "bgDisplayCarriers"), "bgDisplay", "bgDisplayMap"),
  dependent(toggle("BG_MARKS_TOGGLE", "bgDisplayMarks"), "bgDisplay"),
})
-- Jeder Klick zeigt das nächste Schlachtfeld; endet beim Schließen
builder.AddPreviewButton("BT_PREVIEW", {
  next = function() ns.BattlegroundStatus.CyclePreview() end,
  stop = function() ns.BattlegroundStatus.StopPreview() end,
  active = function() return ns.BattlegroundStatus.PreviewKey() ~= nil end,
  label = function() return ns.BattlegroundStatus.PreviewButtonText() end,
})
addFrameScaleSlider("BG_SCALE", "battleground")
builder.AddSection("BT_SECTION_MAP")
builder.AddToggles({
  toggle("BG_MAP_TIMERS_TOGGLE", "bgMapTimers"),
  toggle("BG_MAP_HUD_TOGGLE", "bgDisplayMap"),
  toggle("BG_ALARM_TOGGLE", "bgAlarm"),
  dependent(toggle("BG_ALARM_SOUND_TOGGLE", "bgAlarmSound"), "bgAlarm"),
})
-- Rangliste per gehaltener Taste (nicht in Classic Era, dort fehlt die Schnittstelle)
if ns.Client.HasBattlegroundScores() then
  builder.AddSection("BT_SECTION_SCOREBOARD")
  builder.AddToggles({
    toggle("BG_OVERVIEW_TOGGLE", "bgOverview"),
    dependent(toggle("BG_OVERVIEW_TAB_TOGGLE", "bgOverviewTab"), "bgOverview"),
  })
end

-- Warteschlangen von Gilde und Freunden (Assist/BattlegroundGroupQueue.lua)
-- Gilden-Teilen ohne Gilde gesperrt; der Tooltip sagt warum (LT-645)
local function guildOnly(definition)
  definition.enabled = function()
    local inGuild = IsInGuild()
    return not ns.IsSecret(inGuild) and inGuild and true or false
  end
  definition.disabledTip = "BG_SHARE_QUEUE_NO_GUILD"
  return definition
end
builder.AddSection("SECTION_BG_GROUP_QUEUE")
builder.AddToggles({
  dependent(toggle("BG_SHOW_GROUP_QUEUE_TOGGLE", "bgShowGroupQueue"), "bgDisplay"),
  guildOnly(toggle("BG_SHARE_QUEUE_GUILD_TOGGLE", "bgShareQueueGuild")),
  toggle("BG_SHARE_QUEUE_FRIENDS_TOGGLE", "bgShareQueueFriends"),
  dependent(toggle("BG_GROUP_QUEUE_SOUND_TOGGLE", "bgGroupQueueSound"), "bgShowGroupQueue"),
  dependent(toggle("BG_GROUP_QUEUE_ONLY_MINE_TOGGLE", "bgGroupQueueOnlyMine"), "bgShowGroupQueue"),
  dependent(toggle("BG_GROUP_QUEUE_WINDOW_TOGGLE", "bgGroupQueueWindow"), "bgShowGroupQueue"),
})

ns.BattlegroundSettings.AddOptions(builder)  -- eigene Werte je Schlachtfeld (Lib/BattlegroundSettings.lua)

builder.AddSection("SECTION_GENERAL")
local choices = { { value = ns.AUTO_LANGUAGE, name = Builder.Localized("LANGUAGE_AUTO") } }
for _, language in ipairs(ns.languages) do
  choices[#choices + 1] = { value = language.code, name = function() return language.name end }
end
builder.AddChooser({ label = "LANGUAGE", setting = "language", choices = choices })
-- Minimap-Knopf an/aus (Zurücksetzen nur hide, nicht die Position am Rand)
builder.AddToggles({
  { label = "BT_SHOW_MINIMAP", get = function(db) return not db.minimap.hide end,
    set = function(checked) ns.SetMinimapHidden(not checked) end,
    reset = { get = function() return ns.db.minimap.hide end, set = function(hidden) ns.db.minimap.hide = hidden end,
      default = function() return ns.SettingDefault("minimap").hide end } },
})
builder.FinishPage()

-- Fußleiste: Layout bearbeiten (Lib/EditMode.lua)
builder.AddFooterButton("BT_EDIT_MODE", function()
  builder.panel:Hide()  -- Platz für die Anzeigen
  ns.EditMode.Enter(ns.EDIT_OWNER)
end):SetPrimary(true)

builder.Finish()
ns.RegisterApply(builder.RefreshIfShown)
ns.OptionsWindow = builder  -- Seiten, Suche und Hervorhebung (Tests)

-- Öffnet die Einstellungen; die eine Seite hat keine Unterseiten, ein Seiten-Schlüssel (z.B. von einer Anzeige) ändert nichts
function ns.ShowOptionsPage()
  if not ns.db then return end
  builder.Refresh(ns.db)
  builder.panel:Show()
end

function ns.ToggleOptionsPage()
  if builder.panel:IsShown() then builder.panel:Hide() else ns.ShowOptionsPage() end
end

ns.ToggleOptions = ns.ToggleOptionsPage
