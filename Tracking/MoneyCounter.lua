-- Geld: Einnahmen und Ausgaben nach Art (Roadmap 276 für die Einnahmen).
-- Beide werden über das gerade offene Fenster zugeordnet (WINDOWS: Händler, Flugmeister, Lehrer, Beute, Quest-Abgabe,
-- Post, Auktionshaus, Handel; sind mehrere offen, gilt das zuletzt geöffnete, das noch offen ist); eine Reparatur
-- erkennt der Hook auf RepairAllItems (unser Merchant.lua und Blizzards
-- Button). Kommt binnen REPAIR_GRACE Sekunden keine Abbuchung (z.B. zu wenig Gold), verfällt die Merke, damit spätere
-- Ausgaben nicht als Reparatur zählen. Der Flug wird erst nach dem Schließen der Karte bezahlt, daher gilt die Art
-- noch CLOSE_GRACE Sekunden nach dem Schließen; ebenso kommt Quest-Gold nach QUEST_TURNED_IN.
-- Geteilte Beute in der Gruppe (und jedes gelootete Gold) meldet CHAT_MSG_MONEY, vor oder nach PLAYER_MONEY; eine
-- Einnahme ohne Fenster wird daher erst nach MONEY_MESSAGE_WAIT eingeordnet (Beute, wenn die Meldung in der Nähe lag,
-- sonst Sonstiges). Erlöse aus dem Auktionshaus kommen per Post und zählen als Post.
-- MONEY_EARNED bleibt die Summe aller Einnahmen. Einnahmen werden nicht mit Ausgaben verrechnet.
-- Bank: nur echte Ein- und Auszahlungen (Hooks auf C_Bank.DepositMoney/WithdrawMoney und
-- Deposit/WithdrawGuildBankMoney, Goldänderung binnen TRANSFER_GRACE) sind Umlagerungen, weder Einnahme noch Ausgabe;
-- ein gekauftes Bankfach ist eine Ausgabe (Sonstiges).
-- Außerdem: character.money = aktuelles Gold (Login, jede Änderung), für "Gold aller Charaktere" (History/Money.lua).
local _, ns = ...

ns.RegisterDefaults({
  settings = {
    showMoney = false,
    showSpending = false,
    showIncome = false,
  },
  counters = {
    moneyEarned = 0,
    moneyJunk = 0,
    spentRepair = 0,
    spentMerchant = 0,
    spentTaxi = 0,
    spentTrainer = 0,
    spentOther = 0,
    incomeLoot = 0,
    incomeQuest = 0,
    incomeMerchant = 0,
    incomeMail = 0,
    incomeAuction = 0,
    incomeTrade = 0,
    incomeOther = 0,
  },
})
local Stats = ns.Stats

local CLOSE_GRACE = 2          -- Sekunden, die eine Art nach dem Schließen ihres Fensters noch gilt
local REPAIR_GRACE = 3         -- Sekunden, in denen die Abbuchung einer Reparatur erwartet wird
local TRANSFER_GRACE = 3       -- Sekunden, in denen die Goldänderung einer Ein-/Auszahlung an der Bank erwartet wird
local MONEY_MESSAGE_WAIT = 1   -- Sekunden Abstand zwischen CHAT_MSG_MONEY und der Einnahme, die als Beute gelten

-- Fenster: Ereignisse zum Öffnen/Schließen, Zähler für Ausgaben und Einnahmen darin (nil = Sonstiges)
local WINDOWS = {
  { open = "MERCHANT_SHOW", close = "MERCHANT_CLOSED", spent = Stats.SPENT_MERCHANT, income = Stats.INCOME_MERCHANT },
  { open = "TAXIMAP_OPENED", close = "TAXIMAP_CLOSED", spent = Stats.SPENT_TAXI },
  { open = "TRAINER_SHOW", close = "TRAINER_CLOSED", spent = Stats.SPENT_TRAINER },
  { open = "LOOT_OPENED", close = "LOOT_CLOSED", income = Stats.INCOME_LOOT },
  { open = "QUEST_COMPLETE", close = "QUEST_FINISHED", income = Stats.INCOME_QUEST },
  { open = "MAIL_SHOW", close = "MAIL_CLOSED", income = Stats.INCOME_MAIL },
  { open = "AUCTION_HOUSE_SHOW", close = "AUCTION_HOUSE_CLOSED", income = Stats.INCOME_AUCTION },
  { open = "TRADE_SHOW", close = "TRADE_CLOSED", income = Stats.INCOME_TRADE },
}
local QUEST_WINDOW = WINDOWS[5]

local lastMoney
local openWindows = {}  -- offene Fenster (Einträge aus WINDOWS) in der Reihenfolge des Öffnens, das neueste zuletzt
local closedWindow   -- zuletzt geschlossenes Fenster; gilt noch bis closedUntil (GetTime())
local closedUntil
local repairUntil    -- GetTime(), bis zu der eine Abbuchung als Reparatur gilt; nil = keine erwartet
local transferUntil  -- GetTime(), bis zu der eine Goldänderung als Ein-/Auszahlung an der Bank gilt; nil = keine
local lastMoneyMessageAt  -- GetTime() der letzten CHAT_MSG_MONEY

-- true, wenn das Fenster als offen gemerkt war
local function forgetOpen(window)
  for index, open in ipairs(openWindows) do
    if open == window then
      table.remove(openWindows, index)
      return true
    end
  end
  return false
end

-- Ein neu geöffnetes Fenster gilt sofort, auch vor dem gerade geschlossenen
local function openContext(window)
  forgetOpen(window)
  table.insert(openWindows, window)
  closedWindow, closedUntil = nil, nil
end

local function closeContext(window)
  if forgetOpen(window) then closedWindow, closedUntil = window, GetTime() + CLOSE_GRACE end
end

-- Das gerade geschlossene Fenster (Flug und Quest-Gold kommen danach), sonst das neueste noch offene
local function currentContext()
  if closedWindow and GetTime() <= closedUntil then return closedWindow end
  return openWindows[#openWindows]
end

local function spendingKind()
  if InRepairMode and InRepairMode() then  -- Einzelreparatur per Hammer-Cursor beim Händler
    repairUntil = nil
    return Stats.SPENT_REPAIR
  end
  if repairUntil and GetTime() <= repairUntil then
    repairUntil = nil
    return Stats.SPENT_REPAIR
  end
  repairUntil = nil
  local window = currentContext()
  return window and window.spent or Stats.SPENT_OTHER
end

local function nearMoneyMessage(at)
  return lastMoneyMessageAt ~= nil and math.abs(lastMoneyMessageAt - at) <= MONEY_MESSAGE_WAIT
end

-- Summe und Art immer gemeinsam, damit ein Level-Up dazwischen sie nicht auf zwei Level verteilt
local function addIncome(kind, amount)
  Stats.Increment(Stats.MONEY_EARNED, amount)
  Stats.Increment(kind, amount)
end

-- Einnahmen, die noch auf ihre Zuordnung warten; ein Logout davor bucht sie als "sonstige", statt sie zu verlieren
local pendingIncome = {}

local function bookIncome(amount)
  local window = currentContext()
  if window and window.income then
    ns.Debug("money", "income %s from window %s", amount, window.open)
    addIncome(window.income, amount)
    return
  end
  local at = GetTime()
  if nearMoneyMessage(at) then
    ns.Debug("money", "income %s as loot (money message before)", amount)
    addIncome(Stats.INCOME_LOOT, amount)
    return
  end
  local entry = { amount = amount }
  pendingIncome[entry] = true
  C_Timer.After(MONEY_MESSAGE_WAIT, function()
    if not pendingIncome[entry] then return end
    pendingIncome[entry] = nil
    local loot = nearMoneyMessage(at)
    ns.Debug("money", "income %s as %s (waited for a money message)", amount, loot and "loot" or "other")
    addIncome(loot and Stats.INCOME_LOOT or Stats.INCOME_OTHER, amount)
  end)
end

ns.OnLogout(function()
  for entry in pairs(pendingIncome) do
    pendingIncome[entry] = nil
    addIncome(Stats.INCOME_OTHER, entry.amount)
  end
end)

ns.OnLogin(function()
  lastMoney = GetMoney()
  ns.character.money = lastMoney
  openWindows, closedWindow, closedUntil = {}, nil, nil
  repairUntil, transferUntil, lastMoneyMessageAt = nil, nil, nil
end)

ns.RegisterEvent("PLAYER_MONEY", function()
  local current = GetMoney()
  local transfer = transferUntil ~= nil and GetTime() <= transferUntil
  transferUntil = nil
  if lastMoney and transfer then
    ns.Debug("money", "bank transfer %s ignored", current - lastMoney)
  elseif lastMoney and current > lastMoney then
    bookIncome(current - lastMoney)
  elseif lastMoney and current < lastMoney then
    local kind = spendingKind()
    ns.Debug("money", "spent %s as %s", lastMoney - current, kind)
    Stats.Increment(kind, lastMoney - current)
  end
  lastMoney = current
  ns.character.money = current
end)

-- Gildenbank-Reparaturen kosten den Charakter nichts
hooksecurefunc("RepairAllItems", function(useGuildBank)
  if not useGuildBank then repairUntil = GetTime() + REPAIR_GRACE end
end)

-- Ein- und Auszahlungen an Konto-/Kriegsmeutebank (C_Bank, nicht in Classic Era) und Gildenbank
local function expectTransfer()
  transferUntil = GetTime() + TRANSFER_GRACE
end
for _, name in ipairs({ "DepositGuildBankMoney", "WithdrawGuildBankMoney" }) do
  if type(_G[name]) == "function" then hooksecurefunc(name, expectTransfer) end
end
for _, name in ipairs({ "DepositMoney", "WithdrawMoney" }) do
  if C_Bank and C_Bank[name] then hooksecurefunc(C_Bank, name, expectTransfer) end
end

for _, window in ipairs(WINDOWS) do
  ns.RegisterEvent(window.open, function() openContext(window) end)
  ns.RegisterEvent(window.close, function() closeContext(window) end)
end

-- Quest-Gold kommt mit der Abgabe, auch ohne offenes Belohnungsfenster (automatische Abgaben)
ns.RegisterEvent("QUEST_TURNED_IN", function()
  closedWindow, closedUntil = QUEST_WINDOW, GetTime() + CLOSE_GRACE
end)

ns.RegisterEvent("CHAT_MSG_MONEY", function()
  lastMoneyMessageAt = GetTime()
end)
