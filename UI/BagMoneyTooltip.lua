-- Gold-Tooltip in den Taschen: Überfahren des Goldbetrags im Rucksack zeigt Einnahmen und Ausgaben dieser Session
-- (wie der Tooltip der Gold-Zeile, ns.MoneyBalanceTip), darunter das Gold der Twinks mit Gold (character.money, Stand beim
-- letzten Logout; meistes Gold zuerst, höchstens MAX_ALTS; Namen über History.DisplayName, also mit
-- Streamer-Datenschutz) und die Summe aller Charaktere (Money.TotalGold).
-- Blizzards Goldanzeige: ContainerFrame1MoneyFrame (Rucksack, alle Clients) und ContainerFrameCombinedBags.MoneyFrame
-- (kombinierte Taschen, Mainline-Vorlage, auch Forever). Die Münzknöpfe (Gold/Silber/Kupfer) haben eigene
-- OnEnter-Handler, die nur mit showTooltip etwas zeigen (in den Taschen aus); wir hängen uns per HookScript dahinter.
local _, ns = ...

local BagMoneyTooltip = {}
ns.BagMoneyTooltip = BagMoneyTooltip

local COIN_BUTTONS = { "GoldButton", "SilverButton", "CopperButton" }
local MAX_ALTS = 10
local HEADER_R, HEADER_G, HEADER_B = 1, 0.82, 0  -- Gelb wie Blizzards Tooltip-Überschriften

local hooked = {}  -- [Münzknopf] = true

-- Twinks mit bekanntem Gold, meistes zuerst
local function altsByGold()
  local alts = {}
  for _, key in ipairs(ns.History.GetCharacterKeys()) do
    local character = ns.History.GetCharacter(key)
    -- Ohne Gold kein Eintrag: alte Test- oder gelöschte Charaktere (gleicher Vorname, anderer Realm) sähen wie Doppel aus
    if key ~= ns.characterKey and character and type(character.money) == "number" and character.money > 0 then
      alts[#alts + 1] = { key = key, money = character.money }
    end
  end
  table.sort(alts, function(a, b) return a.money > b.money end)
  return alts
end

local function addAlts()
  local alts = altsByGold()
  if #alts == 0 then return end
  GameTooltip:AddLine(" ")
  GameTooltip:AddLine(ns.L.BAG_MONEY_ALTS, HEADER_R, HEADER_G, HEADER_B)
  for index, alt in ipairs(alts) do
    if index > MAX_ALTS then
      GameTooltip:AddLine(string.format(ns.L.BAG_MONEY_MORE_ALTS, #alts - MAX_ALTS), 0.7, 0.7, 0.7)
      break
    end
    GameTooltip:AddDoubleLine(ns.History.DisplayName(alt.key), ns.Format.Money(alt.money), 1, 1, 1, 1, 1, 1)
  end
  local total, count = ns.Money.TotalGold()
  GameTooltip:AddDoubleLine(string.format(ns.L.BAG_MONEY_ALL, count), ns.Format.Money(total),
    HEADER_R, HEADER_G, HEADER_B, 1, 1, 1)
end

local function showTooltip(button)
  if not ns.db then return end
  local session = ns.Stats.SESSION
  GameTooltip:SetOwner(button, "ANCHOR_TOPRIGHT")
  GameTooltip:SetText(ns.DISPLAY_NAME .. ": " .. ns.WindowModel.ScopeText(session), 1, 1, 1)
  GameTooltip:AddLine(ns.MoneyBalanceTip(session), 1, 1, 1, true)
  addAlts()
  GameTooltip:Show()
end

local function hideTooltip(button)
  if GameTooltip:IsOwned(button) then GameTooltip:Hide() end
end

-- Goldanzeigen der Taschen, die es in diesem Client gibt
local function moneyFrames()
  local frames = { _G.ContainerFrame1MoneyFrame }
  local combined = _G.ContainerFrameCombinedBags
  if combined and combined.MoneyFrame then frames[#frames + 1] = combined.MoneyFrame end
  return frames
end

-- Münzknöpfe einhaken; jeder Knopf nur einmal, erneuter Aufruf ändert nichts
function BagMoneyTooltip.Hook()
  for _, frame in ipairs(moneyFrames()) do
    for _, key in ipairs(COIN_BUTTONS) do
      local name = frame:GetName()
      local button = frame[key] or (name and _G[name .. key])
      if type(button) == "table" and button.HookScript and not hooked[button] then
        hooked[button] = true
        button:HookScript("OnEnter", showTooltip)
        button:HookScript("OnLeave", hideTooltip)
      end
    end
  end
end

ns.OnLogin(BagMoneyTooltip.Hook)
