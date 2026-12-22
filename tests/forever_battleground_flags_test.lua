-- Flaggen in der Warsongschlucht (LT-670, LT-671, WoW Forever): Flaggenträger aus arena1/arena2 als Balken im Fenster
-- (geheimer Name und geheimes Leben ungelesen, Gegenteil-Regel für die Seite, Warnfläche nur beim Gegner, Einstellung je
-- Schlachtfeld) und fallen gelassene Flagge aus den Punktestand-Widgets (Symbol blinkt = getragen; Ende ohne Punkt =
-- Rückkehr-Balken, neues Tragen oder Eroberung beendet ihn).
local Display = battleTime.BattlegroundDisplay
local Flags = battleTime.BattlegroundFlags
local Status = battleTime.BattlegroundStatus
local state = wow.state

-- Kurven-API wie in Forever (Stufenkurve: Wert des Punkts darunter)
C_CurveUtil = { CreateCurve = function()
  local curve = { points = {} }
  function curve.SetType() end
  function curve.AddPoint(self, x, y) table.insert(self.points, { x, y }) end
  function curve.Evaluate(self, x)
    local value
    for _, point in ipairs(self.points) do if x >= point[1] then value = point[2] end end
    return value
  end
  return curve
end }
Enum.LuaCurveType = { Linear = 0, Step = 1 }
function UnitHealthPercent(unit, _, curve)
  local other = state.units[unit]
  if other.health == wow.SECRET then return wow.SECRET end
  return curve:Evaluate(other.health / other.healthMax)
end

wow.login({ level = 60 })
state.faction = "Alliance"
addon.Set("bgDisplay", true)
expectTrue("Standard: Träger an", addon.db.bgDisplayCarriers)
expectTrue("Standard: Rückkehr-Balken an", addon.db.bgBarFlagReturn)

-- zweimal aktualisieren: Träger-Abfrage und Fenster laufen in eigenen Takten
local function tick(seconds)
  wow.advance(seconds or 1)
  wow.update(1)
  wow.advance(0)
  wow.update(1)
end

-- Vorschau WSG: zwei Beispielträger
Status.SetPreview("wsg")
tick()
expect("Vorschau: zwei Träger", #Display.BossBars(), 2)
Status.SetPreview(nil)

state.instance = { name = "Warsongschlucht", type = "pvp" }
state.matchState = 3
wow.fire("PLAYER_ENTERING_WORLD")
tick()
expect("ohne Träger keine Balken", #Display.BossBars(), 0)

---------------------------------------------------------------------------
-- Flaggenträger
---------------------------------------------------------------------------
state.units.arena1 = { name = "Grunzer", class = "WARRIOR", faction = "Horde", health = 40, healthMax = 100 }
state.units.arena2 = { name = wow.SECRET, class = "MAGE", faction = wow.SECRET, health = wow.SECRET, healthMax = wow.SECRET }
tick()
local carriers = Flags.Carriers()
expect("zwei Träger", #carriers, 2)
expect("Träger 1: Name", carriers[1].boss.name, "Grunzer")
expect("Träger 1: Seite", carriers[1].boss.faction, "Horde")
expect("Träger 2: Seite per Gegenteil-Regel", carriers[2].boss.faction, "Alliance")
-- Söldner (LT-812): UnitFactionGroup nennt die Heimatfraktion, gezeigt wird die Seite der Partie
UnitIsMercenary = function(unit) return unit == "arena1" end
tick()
expect("Söldner als Träger: Seite der Partie", Flags.Carriers()[1].boss.faction, "Alliance")
UnitIsMercenary = nil
tick()
carriers = Flags.Carriers()
expect("geheimer Name: Ersatz für die Textzeilen", carriers[2].boss.name, battleTime.L.BG_FLAG_CARRIER)
expectTrue("geheimer Name ungelesen gemerkt", addon.IsSecret(carriers[2].label))
expectTrue("geheimes Leben ungelesen gemerkt", addon.IsSecret(carriers[2].hp))
expect("Gegner unter 50 %: Warnfläche voll", carriers[1].low, 1)
expect("eigener Träger: keine Warnfläche", carriers[2].haveLow, nil)
local bars = Display.BossBars()
expect("zwei Balken im Fenster", #bars, 2)
expect("geheimer Name im Balken", bars[2].label._text, wow.SECRET)
expectTrue("Warnfläche am gegnerischen Balken", bars[1].lowOverlay and bars[1].lowOverlay:IsShown())
state.units.arena1.health = 80
tick()
expect("Gegner über 50 %: Warnfläche leer", Flags.Carriers()[1].low, 0)
-- gegnerischer Träger ganz geheim: Warnfläche bekommt den geheimen Wert ungelesen
state.units.arena1 = { name = wow.SECRET, class = wow.SECRET, faction = "Horde", health = wow.SECRET, healthMax = wow.SECRET }
tick()
expectTrue("geheimes Leben des Gegners: Warnfläche gesetzt", Flags.Carriers()[1].haveLow)
expectTrue("geheimer Wert ungelesen", addon.IsSecret(Flags.Carriers()[1].low))
expectTrue("Warnfläche sichtbar", Display.BossBars()[1].lowOverlay:IsShown())
state.units.arena1 = { name = "Grunzer", class = "WARRIOR", faction = "Horde", health = 80, healthMax = 100 }
tick()
-- Einstellung je Schlachtfeld
addon.BattlegroundSettings.Set("wsg", "bgDisplayCarriers", false)
tick()
expect("Träger je Schlachtfeld aus", #Display.BossBars(), 0)
addon.BattlegroundSettings.Reset("wsg", "bgDisplayCarriers")
tick()
expect("Träger wieder da", #Display.BossBars(), 2)
-- Träger weg = Balken weg (kein gedimmter Rest)
state.units.arena1, state.units.arena2 = nil, nil
tick()
expect("ohne Träger keine Balken", #Display.BossBars(), 0)

---------------------------------------------------------------------------
-- fallen gelassene Flagge
---------------------------------------------------------------------------
local CARRIED, SHOWN = 2, 1
local function widgets(alliance, horde, allianceState, hordeState)
  state.uiWidgets = { { id = 1, type = 0, text = alliance .. "/3", state = allianceState },
    { id = 2, type = 0, text = horde .. "/3", state = hordeState } }
  wow.fire("UPDATE_UI_WIDGET", { widgetID = 1 })
end
local function returnBars()
  local count = 0
  for _, row in ipairs(Display.QueueRows()) do
    if row.name == battleTime.L.BG_FLAG_RETURN then count = count + 1 end
  end
  return count
end

widgets(0, 0, CARRIED, SHOWN)  -- erster Stand nach dem Betreten zählt nicht
expectTrue("Widget meldet Tragen", Status.TeamScores().carrying.Alliance)
widgets(0, 0, SHOWN, SHOWN)
expect("Drop: ein Rückkehr-Balken", #Flags.Returns(), 1)
expect("Drop: volle Zeit", Flags.Returns()[1].seconds, Flags.RETURN_SECONDS)
tick(0)
expect("Drop: Balken im Fenster", returnBars(), 1)
tick(4)
expect("Restzeit läuft", Flags.Returns()[1].seconds, Flags.RETURN_SECONDS - 4)
widgets(0, 0, CARRIED, SHOWN)
expect("wieder aufgenommen: Balken weg", #Flags.Returns(), 0)
widgets(1, 0, SHOWN, SHOWN)
expect("Eroberung: kein Rückkehr-Balken", #Flags.Returns(), 0)
widgets(1, 0, SHOWN, CARRIED)
widgets(1, 0, SHOWN, SHOWN)
expect("zweiter Drop", #Flags.Returns(), 1)
tick(Flags.RETURN_SECONDS)
expect("nach der Rückkehrzeit weg", #Flags.Returns(), 0)
widgets(1, 0, SHOWN, CARRIED)
widgets(1, 0, SHOWN, SHOWN)
addon.Set("bgBarFlagReturn", false)
tick(0)
expect("Rückkehr-Balken abgeschaltet", returnBars(), 0)
addon.Set("bgBarFlagReturn", true)
wow.fire("PLAYER_ENTERING_WORLD")
expect("neue Zone: nichts mehr", #Flags.Returns(), 0)
expect("Prüfdaten ohne Fehler", type(Flags.Dump().log), "table")
expectTrue("keine abgefangenen Fehler", #wow.errors == 0)
