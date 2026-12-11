-- Schlachtfeld per Zonenwechsel betreten, ohne danach eine Einstellung zu ändern (LT-626, LT-630): Namensplaketten der
-- Generäle werden verfolgt, Karten-Fenster und Boss-Scan laufen an, beim Verlassen schalten sie wieder ab.
local Bosses = battleTime.BattlegroundBosses
local Hud = battleTime.BattlegroundMapHud
local state = wow.state

local MAP = 1459
C_Map = { GetBestMapForUnit = function() return MAP end }

wow.login({ level = 20 })
-- Reiterwechsel löst sonst ein ApplySettings aus und verdeckt den Fehler
addon.Set("autoBattlegroundTab", false)
addon.Set("bgDisplay", true)
addon.Set("bgDisplayMap", true)

local function tick() wow.advance(1) wow.update(1) end
state.instance = { name = "Alteractal", type = "pvp", mapID = 30 }
state.areaPois = { [MAP] = {} }
wow.fire("PLAYER_ENTERING_WORLD")
tick()

expect("Karten-Fenster nach dem Betreten sichtbar", Hud.State().shown, true)
state.units.nameplate1 = { name = "Vanndar Stormpike", guid = "Creature-0-4170-30-98-11948-00001A2B3C", health = 700,
  healthMax = 1000 }
wow.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
tick()
expect("General über die Namensplakette gesehen", #Bosses.Seen(), 1)
expect("General lebt", Bosses.Seen()[1] and Bosses.Seen()[1].live, true)

-- /reload: bereits sichtbare Plakette wird ohne NAME_PLATE_UNIT_ADDED wieder erkannt
wow.fire("PLAYER_ENTERING_WORLD", false, true)
tick()
expect("General nach /reload über sichtbare Plakette", #Bosses.Seen(), 1)

-- Verlassen: Fenster weg, Plaketten werden nicht mehr verfolgt
state.instance = nil
wow.fire("PLAYER_ENTERING_WORLD")
tick()
expect("verlassen: Karte verborgen", Hud.State().shown, false)
expect("keine Fehler", #wow.errors, 0)
