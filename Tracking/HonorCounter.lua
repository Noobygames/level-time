-- Zählt erhaltene Ehre. Retail/Forever: Ehre ist eine Währung, CURRENCY_DISPLAY_UPDATE liefert die Änderung.
-- Classic Era: Ehre ist keine Währung; dort zählt die letzte Zahl der Ehre-Meldungen (geschätzte Ehre bei Siegen,
-- Bonusehre bei Zielen), wie bei den Zielen in StreamGoal/Kinds/Honor.lua.
local _, ns = ...

ns.RegisterDefaults({
  settings = { showHonor = false },
  counters = { honorGained = 0 },
})
local Stats = ns.Stats
local ChatPatterns = ns.ChatPatterns

local HonorCounter = {}
ns.HonorCounter = HonorCounter

local SOURCE_CURRENCY, SOURCE_CHAT = "currency", "chat"

-- Ehre-Währungs-IDs aus den Blizzard-Konstanten (je nach Client nur eine vorhanden)
local currencyIds = {}
local consts = Constants and Constants.CurrencyConsts
if consts then
  for _, id in ipairs({ consts.HONOR_CURRENCY_ID, consts.CLASSIC_HONOR_CURRENCY_ID }) do
    currencyIds[id] = true
  end
end

-- Die Konstanten stehen laut API-Doku auch in Classic Era, dort gibt es die Währung aber nicht: Chat-Pfad
local source = (not ns.Client.IsClassicEra() and next(currencyIds)) and SOURCE_CURRENCY or SOURCE_CHAT

function HonorCounter.Source() return source end

function HonorCounter.CurrencyIds()
  local ids = {}
  for id in pairs(currencyIds) do ids[#ids + 1] = id end
  table.sort(ids)
  return ids
end

if source == SOURCE_CURRENCY then
  ns.RegisterEvent("CURRENCY_DISPLAY_UPDATE", function(currencyType, _, quantityChange)
    if ns.IsSecret(currencyType) or ns.IsSecret(quantityChange) then return end
    if currencyIds[currencyType] and type(quantityChange) == "number" and quantityChange > 0 then
      Stats.Increment(Stats.HONOR_GAINED, quantityChange)
      ns.Debug("tracking", "honor +%s (currency)", quantityChange)
    end
  end)
else
  local formats = ChatPatterns.CompileGlobals({ "COMBATLOG_HONORGAIN", "COMBATLOG_HONORGAIN_NO_RANK",
    "COMBATLOG_HONORAWARD" })
  if #formats > 0 then
    ns.RegisterEvent("CHAT_MSG_COMBAT_HONOR_GAIN", function(message)
      if ns.IsSecret(message) then return end
      local args = ChatPatterns.MatchAny(message, formats)
      if not args then return end
      local amount
      for _, value in ipairs(args) do amount = tonumber(value) or amount end  -- letzte Zahl
      if amount and amount > 0 then
        Stats.Increment(Stats.HONOR_GAINED, math.floor(amount))
        ns.Debug("tracking", "honor +%s (chat)", amount)
      end
    end)
  end
end
