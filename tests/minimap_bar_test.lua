-- Minimap-Button-Sammler (minimapButtonBar): fremde Addon-Minimap-Buttons einsammeln,
-- in einklappbarer Leiste anordnen, beim Ausschalten vollständig und umkehrbar an Originalposition zurücksetzen.
local MinimapBar = addon.MinimapBar

-- Fremde Buttons und Blizzard/eigene Frames erzeugen
local details = CreateFrame("Button", "LibDBIcon10_Details", Minimap)
details:SetSize(31, 31)
details:SetPoint("CENTER", Minimap, "CENTER", 80, 0)

local myAddon = CreateFrame("Button", "MyAddonMinimapButton", Minimap)
myAddon:SetSize(32, 32)
myAddon:SetPoint("TOPLEFT", Minimap, "TOPLEFT", 10, -10)

local questiePin = CreateFrame("Button", "QuestieFrame123", Minimap)
questiePin:SetSize(20, 20)
questiePin:SetPoint("CENTER", Minimap, "CENTER", 50, 50)

GameTimeFrame = CreateFrame("Button", "GameTimeFrame", Minimap)
GameTimeFrame:SetSize(40, 40)

LevelTimerMinimapButton = CreateFrame("Button", "LevelTimerMinimapButton", Minimap)
LevelTimerMinimapButton:SetSize(31, 31)

-- Vom Addon versteckter LibDBIcon-Knopf: wird nicht eingesammelt und nicht gezeigt
local hiddenIcon = CreateFrame("Button", "LibDBIcon10_Hidden", Minimap)
hiddenIcon:SetSize(31, 31)
hiddenIcon:Hide()

-- LibDBIcon-Knopf mit ausgeblendeter Deckkraft (showOnMouseover) und Unterframe auf niedriger Ebene
details:SetAlpha(0)
details:SetFrameLevel(8)
details:SetFixedFrameLevel(true)   -- wie LibDBIcon createButton (Roadmap 481)
-- LibDBIcon updatePosition (Ziehen, Refresh, Show): Zusatzanker an der Minimap, ohne ClearAllPoints
local function libDBIconUpdatePosition(button, x, y)
  button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end
local hitArea = CreateFrame("Frame", nil, details)
hitArea:SetFrameLevel(3)
local stopped = 0
details.fadeOut = { Stop = function() stopped = stopped + 1 end }

wow.login()

expect("minimapButtonBar standardmäßig aus", addon.db.minimapButtonBar, false)
expect("noch keine Buttons gesammelt", #MinimapBar.Collected(), 0)
expect("BarFrame ausgeblendet", MinimapBar.BarFrame():IsShown(), false)
expect("ToggleButton ausgeblendet", MinimapBar.ToggleButton():IsShown(), false)

-- Frame-Erkennung prüfen
expectTrue("LibDBIcon erkannt", MinimapBar.IsMinimapButton(details))
expectTrue("MyAddonMinimapButton erkannt", MinimapBar.IsMinimapButton(myAddon))
expect("QuestieFrame ignoriert", MinimapBar.IsMinimapButton(questiePin), false)
expect("GameTimeFrame ignoriert", MinimapBar.IsMinimapButton(GameTimeFrame), false)
expect("LevelTimerMinimapButton ignoriert", MinimapBar.IsMinimapButton(LevelTimerMinimapButton), false)

-- Einschalten
addon.Set("minimapButtonBar", true)
expect("2 Buttons gesammelt", #MinimapBar.Collected(), 2)
expect("Versteckter Knopf bleibt an der Minimap", hiddenIcon:GetParent(), Minimap)
expect("Versteckter Knopf bleibt versteckt", hiddenIcon:IsShown(), false)

local bar = MinimapBar.BarFrame()
expect("Details in Bar", details:GetParent(), bar)
expect("MyAddon in Bar", myAddon:GetParent(), bar)

-- Knopf voll sichtbar, Unterframe über der Leiste
expect("Details Deckkraft 1", details:GetAlpha(), 1)
expectTrue("Fade-Animation gestoppt", stopped > 0)
expectTrue("Unterframe über der Leiste", hitArea:GetFrameLevel() > bar:GetFrameLevel())
expectTrue("Knopf über der Leiste", details:GetFrameLevel() > bar:GetFrameLevel())
details:SetAlpha(0.2)
expect("späteres SetAlpha(0.2) wird auf 1 gehalten", details:GetAlpha(), 1)
expect("feste Ebene bleibt fest", details:HasFixedFrameLevel(), true)

-- Ziehen/Refresh hängt den Knopf an die Minimap: sofort zurück in die Leiste, nur ein Anker
libDBIconUpdatePosition(details, 30, 40)
expect("nach updatePosition ein Anker", details:GetNumPoints(), 1)
local _, anchor = details:GetPoint(1)
expect("nach updatePosition an der Leiste", anchor, bar)
expect("nach updatePosition Eltern Leiste", details:GetParent(), bar)

-- Auf- und Zuklappen
expect("initial eingeklappt", MinimapBar.IsExpanded(), false)
expect("BarFrame versteckt", bar:IsShown(), false)
expect("ToggleButton sichtbar", MinimapBar.ToggleButton():IsShown(), true)

MinimapBar.Toggle()
expect("aufgeklappt", MinimapBar.IsExpanded(), true)
expect("BarFrame gezeigt", bar:IsShown(), true)

MinimapBar.Toggle()
expect("zugeklappt", MinimapBar.IsExpanded(), false)
expect("BarFrame wieder versteckt", bar:IsShown(), false)

-- Im Kampf kein Neuanordnen beim Aufklappen; danach nur sichtbare Knöpfe anordnen
local twoWide = bar:GetWidth()
myAddon:Hide()
wow.state.combatLockdown = true
MinimapBar.Toggle()
expect("Im Kampf Leiste unverändert", bar:GetWidth(), twoWide)
MinimapBar.Toggle()
wow.state.combatLockdown = false
MinimapBar.Toggle()
expectTrue("Versteckter Knopf belegt keinen Platz", bar:GetWidth() < twoWide)
MinimapBar.Toggle()
myAddon:Show()

-- Ausschalten: alles zurücksetzen
addon.Set("minimapButtonBar", false)
expect("keine Buttons mehr in der Bar", #MinimapBar.Collected(), 0)
expect("Details wieder an Minimap", details:GetParent(), Minimap)
expect("MyAddon wieder an Minimap", myAddon:GetParent(), Minimap)

expect("Unterframe Ebene wiederhergestellt", hitArea:GetFrameLevel(), 3)
expect("LibDBIcon-Ebene wiederhergestellt", details:GetFrameLevel(), 8)
expect("LibDBIcon-Ebene wieder fest", details:HasFixedFrameLevel(), true)
expect("nach Restore ein Anker", details:GetNumPoints(), 1)
libDBIconUpdatePosition(details, 30, 40)
expect("nach Restore bleibt updatePosition unberührt", details:GetNumPoints(), 2)
details:SetAlpha(0.2)
expect("nach Restore wird Alpha nicht mehr erzwungen", details:GetAlpha(), 0.2)

local p, _, _, x, y = details:GetPoint(1)
expect("Details Anker wieder CENTER", p, "CENTER")
expect("Details X wieder 80", x, 80)
expect("Details Y wieder 0", y, 0)

local mp, _, _, mx, my = myAddon:GetPoint(1)
expect("MyAddon Anker wieder TOPLEFT", mp, "TOPLEFT")
expect("MyAddon X wieder 10", mx, 10)
expect("MyAddon Y wieder -10", my, -10)

expect("BarFrame ausgeblendet", bar:IsShown(), false)
expect("ToggleButton ausgeblendet", MinimapBar.ToggleButton():IsShown(), false)

-- Umschalten im Kampf: danach gilt die Einstellung
addon.Set("minimapButtonBar", true)
wow.state.combatLockdown = true
addon.Set("minimapButtonBar", false)
addon.Set("minimapButtonBar", true)
wow.state.combatLockdown = false
wow.fire("PLAYER_REGEN_ENABLED")
expect("im Kampf aus und an: weiter gesammelt", #MinimapBar.Collected(), 2)
expect("Umschalter sichtbar", MinimapBar.ToggleButton():IsShown(), true)
addon.Set("minimapButtonBar", false)
wow.state.combatLockdown = true
addon.Set("minimapButtonBar", true)
addon.Set("minimapButtonBar", false)
wow.state.combatLockdown = false
wow.fire("PLAYER_REGEN_ENABLED")
expect("im Kampf an und aus: nichts gesammelt", #MinimapBar.Collected(), 0)
expect("Knopf bleibt an der Minimap", details:GetParent(), Minimap)

-- Vom Addon ausgeblendeter gesammelter Knopf bleibt nach dem Ausschalten ausgeblendet
addon.Set("minimapButtonBar", true)
myAddon:Hide()
addon.Set("minimapButtonBar", false)
expect("zurück an der Minimap", myAddon:GetParent(), Minimap)
expect("bleibt ausgeblendet", myAddon:IsShown(), false)
