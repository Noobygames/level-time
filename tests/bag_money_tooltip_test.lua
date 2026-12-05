-- Gold-Tooltip in den Taschen: Einnahmen und Ausgaben dieser Session, Gold der Twinks und aller Charaktere.
local Stats = addon.Stats

-- Blizzards Goldanzeigen nachbauen: Rucksack (mit Namen) und kombinierte Taschen (nur parentKey)
ContainerFrame1MoneyFrame = CreateFrame("Frame")
ContainerFrame1MoneyFrame.GoldButton = CreateFrame("Button")
-- Kombinierte Taschen als schlichte Tabelle: ein echter Frame würde die anderen Taschen-Hooks (BagButtons) wecken
ContainerFrameCombinedBags = { IsShown = function() return false end }
ContainerFrameCombinedBags.MoneyFrame = CreateFrame("Frame")
ContainerFrameCombinedBags.MoneyFrame.CopperButton = CreateFrame("Button")
local blizzardCalls = 0
ContainerFrame1MoneyFrame.GoldButton:SetScript("OnEnter", function() blizzardCalls = blizzardCalls + 1 end)

wow.login()
addon.BagMoneyTooltip.Hook()  -- zweiter Aufruf hakt nicht doppelt ein

Stats.Increment(Stats.MONEY_EARNED, 12345)
addon.db.windowScope = Stats.LEVEL  -- Tooltip zeigt trotzdem die Session

local gold = ContainerFrame1MoneyFrame.GoldButton
gold._scripts.OnEnter(gold)
local lines = table.concat(GameTooltip._lines or {}, "\n")
expect("Blizzards eigener Handler läuft weiter", blizzardCalls, 1)
expectTrue("Tooltip gehört dem Münzknopf", GameTooltip:IsOwned(gold))
expectTrue("Tooltip nennt die Einnahmen", lines:find(addon.Format.Money(12345), 1, true) ~= nil)
expectTrue("Tooltip nennt die Ausgaben", lines:find((addon.L.MONEY_TIP_SPENT:gsub("%%s.*", "")), 1, true) ~= nil)

local copper = ContainerFrameCombinedBags.MoneyFrame.CopperButton
copper._scripts.OnEnter(copper)
expectTrue("Kombinierte Taschen: Tooltip am Kupferknopf", GameTooltip:IsOwned(copper))
copper._scripts.OnLeave(copper)
expect("Verlassen blendet aus", GameTooltip:IsOwned(copper) and GameTooltip:IsShown(), false)

-- Twinks: Gold je Charakter (meistes zuerst) und Summe; der eingeloggte Charakter steht nicht in der Twink-Liste
local L, Format = addon.L, addon.Format
local mainKey = addon.characterKey
wow.logout()
wow.state.money = 500000
wow.login({ name = "Twinkine" })
wow.logout()
wow.state.money = 70000
wow.login({ name = "Kleintwink" })
wow.logout()
wow.state.money = 0
wow.login({ name = "Pleitechar" })
wow.logout()
wow.state.money = 1000
wow.login({ name = "Testchar" })
expect("wieder der Hauptcharakter", addon.characterKey, mainKey)
gold._scripts.OnEnter(gold)
lines = table.concat(GameTooltip._lines or {}, "\n")
expectTrue("Überschrift Twinks", lines:find(L.BAG_MONEY_ALTS, 1, true) ~= nil)
local rich = lines:find(addon.History.DisplayName("Twinkine-" .. wow.state.realm), 1, true)
local poor = lines:find(addon.History.DisplayName("Kleintwink-" .. wow.state.realm), 1, true)
expectTrue("Twink mit meistem Gold zuerst", rich ~= nil and poor ~= nil and rich < poor)
expectTrue("Gold des Twinks", lines:find(Format.Money(500000), 1, true) ~= nil)
expectTrue("Summe aller Charaktere", lines:find(string.format(L.BAG_MONEY_ALL, 4) .. " = " .. Format.Money(571000), 1, true) ~= nil)
expect("Twink ohne Gold fehlt", lines:find(addon.History.DisplayName("Pleitechar-" .. wow.state.realm), 1, true), nil)
