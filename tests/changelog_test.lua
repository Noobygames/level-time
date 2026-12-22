-- Changelog (UI/Changelog.lua): merkt sich die zuletzt gestartete Version, zeigt nach einem Update die ungesehenen
-- Tage, "Nicht mehr automatisch anzeigen" schaltet das ab, /lt changelog zeigt immer die letzten 14 Tage.
local Changelog = addon.Changelog
local newest = addon.CHANGELOG[1].date

-- Allererster Start: Willkommenskarte statt Changelog, Version und Stand werden gemerkt
wow.login({ addOnVersion = "v1.0.0" })
expect("erster Start ohne Changelog", Changelog.IsShown(), false)
expect("Version gemerkt", LevelTimerStatsDB.changelog.version, "v1.0.0")
expect("neuester Tag als gesehen", LevelTimerStatsDB.changelog.seen, newest)

-- Gleiche Version, neuer Start: nichts
wow.login()
expect("gleiche Version ohne Changelog", Changelog.IsShown(), false)

-- Update mit ungesehenen Tagen: Fenster mit genau diesen Tagen
LevelTimerStatsDB.changelog.seen = "2000-01-01"
wow.login({ addOnVersion = "v1.1.0" })
expect("nach Update gezeigt", Changelog.IsShown(), true)
expectTrue("Datum im Text", Changelog.Text():find(newest, 1, true) ~= nil)
expectTrue("Zeile mit Art", Changelog.Text():find(addon.L.CHANGELOG_NEW .. ":", 1, true) ~= nil)
expect("neue Version gemerkt", LevelTimerStatsDB.changelog.version, "v1.1.0")

-- Nur der neueste Tag offen, Klick klappt ein; Art-Reihenfolge neu, geändert, behoben; Danksagung
expect("neuester Tag offen", Changelog.IsExpanded(newest), true)
if addon.CHANGELOG[2] then expect("älterer Tag zu", Changelog.IsExpanded(addon.CHANGELOG[2].date), false) end
local header = Changelog.DayHeader(1)
header._scripts.OnMouseUp(header)
expect("eingeklappt", Changelog.IsExpanded(newest), false)
header._scripts.OnMouseUp(header)
local day = Changelog.FormatDay({ entries = {
  { kind = "fix", enUS = "c", deDE = "c" }, { kind = "new", enUS = "a", deDE = "a" }, { kind = "change", enUS = "b", deDE = "b" } } })
expectTrue("Reihenfolge", day:find("|r a", 1, true) < day:find("|r b", 1, true) and day:find("|r b", 1, true) < day:find("|r c", 1, true))

-- "Nicht mehr automatisch anzeigen"
local check = Changelog.HideCheck()
check:SetChecked(true)
check._scripts.OnClick(check)
expect("Einstellung aus", addon.db.changelogAutoShow, false)
Changelog.HideCheck():GetParent():Hide()
LevelTimerStatsDB.changelog.seen = "2000-01-01"
wow.login({ addOnVersion = "v1.2.0" })
expect("abgeschaltet: kein Fenster", Changelog.IsShown(), false)

-- LT-554: Login nach einem Update mitten im Kampf: das Fenster kommt erst nach dem Kampf
addon.Set("changelogAutoShow", true)
LevelTimerStatsDB.changelog.seen = "2000-01-01"
wow.state.combatLockdown = true
wow.login({ addOnVersion = "v1.3.0" })
expect("im Kampf kein Fenster", Changelog.IsShown(), false)
wow.state.combatLockdown = false
wow.fire("PLAYER_REGEN_ENABLED")
expect("nach dem Kampf gezeigt", Changelog.IsShown(), true)
Changelog.HideCheck():GetParent():Hide()

-- LT-820: Ein späteres Release desselben Tages bringt neue Zeilen: der Tag erscheint noch einmal
local function loginUpdate(version)
  Changelog.HideCheck():GetParent():Hide()
  wow.login({ addOnVersion = version })
end
addon.Set("changelogAutoShow", true)
loginUpdate("v1.4.0")
loginUpdate("v1.4.1")
expect("nichts Neues am Tag: kein Fenster", Changelog.IsShown(), false)
local entries = addon.CHANGELOG[1].entries
table.insert(entries, { kind = "fix", enUS = "Later line", deDE = "Spätere Zeile" })
loginUpdate("v1.4.2")
expect("neue Zeile am gesehenen Tag: Fenster", Changelog.IsShown(), true)
expectTrue("neue Zeile im Text", Changelog.Text():find("Sp", 1, true) ~= nil)
-- Alter Stand ohne Zeilenzahl: der gesehene Tag bleibt gesehen
LevelTimerStatsDB.changelog.seenCount = nil
table.insert(entries, { kind = "fix", enUS = "Even later", deDE = "Noch spätere Zeile" })
loginUpdate("v1.4.3")
expect("alter Stand: kein Fenster", Changelog.IsShown(), false)

-- Immer abrufbar: letzte 14 Tage, ohne Update in der Zeit wenigstens der neueste Tag
SlashCmdList.LEVELTIMER("changelog")
expect("per Befehl gezeigt", Changelog.IsShown(), true)
expect("14 Tage nach dem neuesten Tag", #Changelog.Recent(time({ year = 2099, month = 1, day = 1 })), 1)

-- Zeilen anderer Addons (addon-Feld) nur, wenn das Addon installiert ist
local ctDay = { date = "2099-01-01", entries = { { kind = "new", addon = "CooldownTime", deDE = "CT-Zeile", enUS = "CT line" } } }
table.insert(addon.CHANGELOG, 1, ctDay)
expectTrue("installiert: Zeile sichtbar", Changelog.FormatDay(ctDay):find("CT", 1, true) ~= nil)
wow.state.addOnsUnavailable = { CooldownTime = true }
expect("fehlt: Zeile ausgeblendet", Changelog.FormatDay(ctDay), "")
expectTrue("fehlt: Tag ohne sichtbare Zeile übersprungen", Changelog.DaysAfter("2098-12-31")[1] == nil)
table.remove(addon.CHANGELOG, 1)
wow.state.addOnsUnavailable = nil
expect("keine Lua-Fehler", #wow.errors, 0)
