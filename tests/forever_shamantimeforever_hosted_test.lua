-- Shaman Time Forever mit Level Time (und Cooldown Time): zwei Reiter in dessen Einstellungen, /stf öffnet seinen Reiter,
-- Einstellungen bleiben in ShamanTimeForeverDB; keine fehlenden Texte.
local LT = addon.L
local missing = {}
local index = getmetatable(LT).__index
getmetatable(LT).__index = function(t, key)
  local text = index(t, key)
  if text == key then missing[key] = true end
  return text
end

wow.login({ class = "SHAMAN" })
wow.advance(1)
wow.update(1)

expectTrue("STF kennt den Gastgeber", shamanTime.hostApi == addon)
expectTrue("CT kennt den Gastgeber", cooldownTime.hostApi == addon)
local tabs = {}
for _, entry in ipairs(addon.OptionsWindow.PageKeys()) do
  if tabs[#tabs] ~= entry.tab then tabs[#tabs + 1] = entry.tab end
end
local function position(tab) for i, t in ipairs(tabs) do if t == tab then return i end end end
expectTrue("Reiter Cooldown Time", position("OPTIONS_TAB_COOLDOWNTIME") ~= nil)
expectTrue("Reiter Shaman Time Forever", position("OPTIONS_TAB_SHAMANTIMEFOREVER") ~= nil)
expect("Name des Reiters", LT.OPTIONS_TAB_SHAMANTIMEFOREVER, "Shaman Time Forever")

SlashCmdList.SHAMANTIMEFOREVER("")
expectTrue("/stf öffnet Level Time", addon.OptionsWindow.panel:IsShown())
expect("... auf dem Reiter", (addon.OptionsWindow.CurrentPage()), "OPTIONS_TAB_SHAMANTIMEFOREVER")
-- Fußknopf "Layout bearbeiten" auf dem Reiter: nur der Edit-Modus von Shaman Time Forever, unabhängig von Cooldown Time
local footerEdit = addon.OptionsCore.editModeButton
footerEdit._scripts.OnClick(footerEdit, "LeftButton")
expectTrue("Fußknopf: Edit-Modus von STF", shamanTime.EditMode.IsActive())
expectTrue("... nicht der von Level Time oder Cooldown Time",
  not addon.EditMode.IsActive() and not cooldownTime.EditMode.IsActive())
SlashCmdList.COOLDOWNTIME("edit")
expectTrue("/ct edit lässt STF in Ruhe", cooldownTime.EditMode.IsActive() and shamanTime.EditMode.IsActive())
SlashCmdList.SHAMANTIMEFOREVER("edit")
expectTrue("/stf edit beendet nur STF", not shamanTime.EditMode.IsActive() and cooldownTime.EditMode.IsActive())
cooldownTime.EditMode.Leave()
expectTrue("Level Time blieb aus", not addon.EditMode.IsActive())
addon.OptionsWindow.panel:Hide()
shamanTime.Set("cdSpacing", 7)
expect("in ShamanTimeForeverDB", ShamanTimeForeverDB.settings.cdSpacing, 7)
expect("nicht in CooldownTimeDB", CooldownTimeDB.settings.cdSpacing ~= 7, true)

-- Test-Knopf je Addon: geteilte Texttabelle von Level Time nennt im Tooltip den eigenen Befehl
expectTrue("Vorschau-Tipp nennt /stf", LT.CT_PREVIEW_SHAMANTIMEFOREVER_TIP:find("/stf", 1, true) ~= nil)
local tabIcons = addon.OptionsIcons
expect("Reiter-Symbol Shaman Time Forever: Sturmschlag", tabIcons.OPTIONS_TAB_SHAMANTIMEFOREVER,
  "Interface\\Icons\\Ability_Shaman_Stormstrike")
expect("Reiter-Symbol Cooldown Time: eigenes Icon", tabIcons.OPTIONS_TAB_COOLDOWNTIME,
  "Interface\\AddOns\\CooldownTime\\Media\\Icon")
expectTrue("Vorschau-Tipp nennt /ct", LT.CT_PREVIEW_COOLDOWNTIME_TIP:find("/ct", 1, true) ~= nil)

local names = {}
for key in pairs(missing) do names[#names + 1] = key end
table.sort(names)
expect("keine fehlenden Texte", table.concat(names, ","), "")
expect("keine Fehler", #wow.errors, 0)
