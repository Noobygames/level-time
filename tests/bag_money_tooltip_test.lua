-- Gold-Tooltip in den Taschen: Überfahren der Münzknöpfe zeigt Einnahmen und Ausgaben des Bereichs im Hauptfenster.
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
addon.db.windowScope = Stats.SESSION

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
