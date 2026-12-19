-- Cooldown Time: Vorbereitungs-Zeile (Essen, Elixier, Waffenöl) und Erinnerung beim Betreten eines Dungeons (LT-801).
local prep = cooldownTime.PrepBar
local state = wow.state

-- Elixier der Klasse Verbrauchsgut/Elixier (0/2) in den Taschen, Zauber 17538
local ELIXIR_ITEM, ELIXIR_SPELL = 13452, 17538
state.itemIcons[ELIXIR_ITEM] = 134812
state.itemClasses = { [ELIXIR_ITEM] = { 0, 2 } }
state.itemSpells = { [ELIXIR_ITEM] = { name = "Elixier des Mungos", id = ELIXIR_SPELL } }
state.bags[0][1] = { itemID = ELIXIR_ITEM, stackCount = 2 }

wow.login({ class = "SHAMAN" })
wow.advance(1)
wow.update(1)
expect("Standard: Zeile an", cooldownTime.db.cdPrepShow, true)
expect("Standard: Erinnerung an", cooldownTime.db.cdPrepRemind, true)

local L = cooldownTime.L
local function names() return table.concat(prep.Missing() or { "nil" }, ",") end
local ALL = table.concat({ L.CT_PREP_FOOD, L.CT_PREP_ELIXIR, L.CT_PREP_WEAPON }, ",")

-- nichts aktiv: alles rot (Waffe der Haupthand ohne Öl)
local snapshot = prep.State()
expect("Zeile gezeigt", snapshot.shown, true)
expect("drei Plätze", #snapshot.buttons, 3)
expectTrue("Essen fehlt: roter Rand", snapshot.buttons[1].ring:IsShown())
expectTrue("Essen fehlt: entsättigt", snapshot.buttons[1].icon._desaturated)
expect("fehlt: Essen, Elixier, Waffenöl", names(), ALL)
expect("fehlendes Elixier: Symbol des getragenen Elixiers", snapshot.buttons[2].icon._texture, 134812)

-- Essen (Name des Zaubers 19705) mit 12 Minuten: da, keine Zahl; Elixier mit 3 Minuten: da, Zahl
state.buffs = {
  { name = "Satt", icon = 1, expirationTime = GetTime() + 720, duration = 900 },
  { name = "Elixir of the Mongoose", icon = 2, expirationTime = GetTime() + 180, duration = 3600 },
}
state.mainHandEnchant, state.mainHandMs = true, 1325000
wow.fire("UNIT_AURA", "player")
expect("alles da", names(), "")
expect("Essen über 5 Min.: keine Zahl", snapshot.buttons[1].time._text, "")
expect("Elixier unter 5 Min.: 3:00", snapshot.buttons[2].time._text, "3:00")
expect("Waffenöl über 5 Min.: keine Zahl", snapshot.buttons[3].time._text, "")
expect("Elixier da: kein Rand", snapshot.buttons[2].ring:IsShown(), false)
state.mainHandMs = 240000
wow.update(1)
expect("Waffenöl unter 5 Min.: 4:00", snapshot.buttons[3].time._text, "4:00")

-- Buff ohne "Elixier" im Namen: über den Zauber des Elixiers aus den Taschen erkannt
state.buffs[2] = { name = "Größere Beweglichkeit", spellId = ELIXIR_SPELL, icon = 2, expirationTime = 0, duration = 0 }
wow.fire("UNIT_AURA", "player")
expect("Elixier über Zauber-ID erkannt", names(), "")

-- ohne Elixier in den Taschen und ohne Elixier-Buff: Platz entfällt (kein Hinweis)
state.bags[0][1] = nil
wow.fire("BAG_UPDATE_DELAYED")
state.buffs[2] = nil
wow.fire("UNIT_AURA", "player")
expect("ohne Elixier: zwei Plätze", #prep.State().buttons > 0 and prep.State().buttons[3]:IsShown(), false)
expect("ohne Elixier: nichts fehlt", names(), "")
state.bags[0][1] = { itemID = ELIXIR_ITEM, stackCount = 2 }
wow.fire("BAG_UPDATE_DELAYED")

-- deutsches Fläschchen zählt als Elixier
state.buffs[2] = { name = "Fläschchen der Titanen", icon = 3, expirationTime = 0, duration = 0 }
wow.fire("UNIT_AURA", "player")
expect("Fläschchen erkannt", names(), "")

-- keine Waffe: Waffenplatz fehlt ganz
state.equippedIds = {}
wow.fire("PLAYER_EQUIPMENT_CHANGED")
expect("ohne Waffe zwei Plätze", names(), "")
expect("ohne Waffe: dritter Knopf aus", snapshot.buttons[3]:IsShown(), false)
state.equippedIds = nil

-- Kampf: Zeile weg; gesperrte Auren: nichts lesbar
state.inCombat = true
wow.fire("PLAYER_REGEN_DISABLED")
expect("Kampf: Zeile weg", prep.State().shown, false)
state.inCombat = false
wow.fire("PLAYER_REGEN_ENABLED")
expect("nach dem Kampf wieder da", prep.State().shown, true)
state.aurasSecret = true
expect("gesperrte Auren: nil statt fehlt", prep.Missing(), nil)
wow.fire("UNIT_AURA", "player")
expect("gesperrte Auren: Zeile weg", prep.State().shown, false)
state.aurasSecret = false

-- Schalter aus
cooldownTime.Set("cdPrepShow", false)
expect("Schalter aus: Zeile weg", prep.State().shown, false)
cooldownTime.Set("cdPrepShow", true)

-- Erinnerung: beim Betreten eines Dungeons einmal, was fehlt
state.buffs, state.mainHandEnchant = {}, false
state.instance = { name = "Scharlachrotes Kloster", type = "party" }
wow.fire("PLAYER_ENTERING_WORLD")
wow.runTimers()
local toast = prep.State().toast
expectTrue("Erinnerung gezeigt", toast and toast:IsShown())
expect("Erinnerung nennt das Fehlende", table.concat(toast.names, ","), ALL)
toast:Hide()
wow.fire("PLAYER_ENTERING_WORLD")
wow.runTimers()
expect("je Betreten nur einmal", toast:IsShown(), false)

-- raus und wieder rein: erneut; im Kampf wartet sie bis nach dem Kampf; Schalter aus: nichts
state.instance = nil
wow.fire("PLAYER_ENTERING_WORLD")
state.instance = { name = "Scharlachrotes Kloster", type = "party" }
state.inCombat = true
wow.fire("PLAYER_REGEN_DISABLED")
wow.fire("PLAYER_ENTERING_WORLD")
wow.runTimers()
expect("im Kampf keine Erinnerung", toast:IsShown(), false)
state.inCombat = false
wow.fire("PLAYER_REGEN_ENABLED")
wow.runTimers()
expect("nach dem Kampf Erinnerung", toast:IsShown(), true)

toast:Hide()
state.instance = nil
wow.fire("PLAYER_ENTERING_WORLD")
cooldownTime.Set("cdPrepRemind", false)
state.instance = { name = "Scharlachrotes Kloster", type = "party" }
wow.fire("PLAYER_ENTERING_WORLD")
wow.runTimers()
expect("Erinnerung aus: nichts", toast:IsShown(), false)

-- Vorschau der Einstellungen zeigt die Zeile
local preview = cooldownTime.BarPreview.Instance(cooldownTime.BarPreview.COOLDOWNS)
if preview then
  preview.Refresh()
  local missing = 0
  for _, button in ipairs(cooldownTime.BarPreview.State(preview).buttons) do
    if button.missing then missing = missing + 1 end
  end
  expect("Vorschau: ein fehlendes Symbol (Elixier)", missing, 1)
end
expect("keine Fehler", #wow.errors, 0)
