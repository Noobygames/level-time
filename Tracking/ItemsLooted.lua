-- Zählt eigene Beute aller Qualitäten nach Anzahl (ein Stapel aus 5 zählt 5) als Zähler itemsLooted für Level,
-- Session und Instanz-Lauf (Gegenstände/h, Roadmap 382). Quelle sind die eigenen Beute-Zeilen aus Loot.lua (geheime
-- Zeilen fallen dort schon weg, fremde Beute passt auf keins der Formate). "Ihr erhaltet einen Gegenstand" (pushed:
-- Post, Handel, Kauf, Questbelohnung) ist keine Beute und zählt nicht.
-- Beutewert (Farm-Tracker, Roadmap 324): Zähler lootValue in Kupfer, Marktwert je Stück aus Items.GetMarketValue
-- (Auctionator, sonst Händlerpreis); noch nicht geladene Items zählen ohne Wert.
local _, ns = ...

ns.RegisterDefaults({
  settings = {
    showItemsLooted = false,
    showLootValue = false,
  },
  counters = {
    itemsLooted = 0,
    lootValue = 0,
  },
})
local Stats = ns.Stats

ns.Loot.OnSelfLoot(function(link, quantity, pushed)
  if pushed then  -- Post, Handel, Kauf, Quest: keine Beute (LT-499)
    ns.Debug("loot", "received item (not looted), not counted")
    return
  end
  Stats.Increment(Stats.ITEMS_LOOTED, quantity)
  local value = ns.Items.GetMarketValue(link)
  if value and value > 0 then Stats.Increment(Stats.LOOT_VALUE, value * quantity) end
end)
