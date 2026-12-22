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
local ChatPatterns = ns.ChatPatterns

local CLOSE_GRACE = 2          -- Sekunden, die eine Art nach dem Schließen ihres Fensters noch gilt
local REPAIR_GRACE = 3         -- Sekunden, in denen die Abbuchung einer Reparatur erwartet wird
local TRANSFER_GRACE = 3       -- Sekunden, in denen die Goldänderung einer Ein-/Auszahlung an der Bank erwartet wird
local MONEY_MESSAGE_WAIT = 1   -- Sekunden Abstand zwischen CHAT_MSG_MONEY und der Einnahme, die als Beute gelten
local MAIL_GRACE = 3           -- Sekunden, in denen die Goldänderung einer Post-Entnahme/-Sendung erwartet wird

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
local ignoredMail = {}    -- { amount, income, until }: Post-Gold, das kein Verdienst/keine Ausgabe ist (LT-499)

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

-- Betreff-Muster der Gebots-Rückerstattungen (überboten, Auktion abgebrochen); fehlt der String, entfällt das Muster
local refundSubjects = ChatPatterns.CompileGlobals({ "AUCTION_OUTBID_MAIL_SUBJECT", "AUCTION_REMOVED_MAIL_SUBJECT" })

-- Ohne Groß-/Kleinschreibung; strcmputf8i vergleicht auch Umlaute (alle Zweige, Blizzard_AddOnList/AddonList.lua)
local function equalsIgnoreCase(first, second)
  if strcmputf8i then return strcmputf8i(first, second) == 0 end
  return first:lower() == second:lower()
end

-- Realm ohne Leerzeichen und Bindestriche (so hängt der Client ihn an Namen an); "" = unbekannt, passt zu allem
local function sameRealm(first, second)
  first, second = first:gsub("[%s%-]", ""), second:gsub("[%s%-]", "")
  return first == "" or second == "" or equalsIgnoreCase(first, second)
end

-- name = "Name" oder "Name-Realm", auf WoW Forever "Vorname Nachname": ein Charakter mit gespeichertem Nachnamen
-- passt nur mit beiden Namen, sonst zählte ein Fremder mit gleichem Vornamen als eigener
local function isOwnCharacter(name)
  if type(name) ~= "string" or name == "" then return false end
  local person, realm = name:match("^([^-]+)%-?(.*)$")
  if not person then return false end
  if realm == "" then realm = ns.Database.RealmName() end
  for key, data in pairs(ns.Database.GetCharacters()) do
    local keyName, keyRealm = key:match("^([^-]+)%-(.*)$")
    local full = data.name or keyName
    if full and data.surname then full = full .. ns.Client.SURNAME_SEPARATOR .. data.surname end
    if full and equalsIgnoreCase(full, person) and sameRealm(data.realm or keyRealm or "", realm) then return true end
  end
  return false
end

local function ignoreMail(amount, income)
  table.insert(ignoredMail, { amount = amount, income = income, ["until"] = GetTime() + MAIL_GRACE })
end

-- Gold, das der nächste PLAYER_MONEY als Verdienst (income) bzw. Ausgabe meldet, aber keins ist; Rückgabe: Rest
local function takeIgnoredMail(amount, income)
  local now = GetTime()
  for index = #ignoredMail, 1, -1 do
    local entry = ignoredMail[index]
    if now > entry["until"] then
      table.remove(ignoredMail, index)
    elseif entry.income == income then
      local part = math.min(amount, entry.amount)
      entry.amount = entry.amount - part
      amount = amount - part
      if entry.amount <= 0 then table.remove(ignoredMail, index) end
    end
  end
  return amount
end

-- Post-Gold vom eigenen Charakter und zurückerstattete Gebote sind kein Verdienst (echte Verkäufe kommen als
-- Rechnungspost "Auktion erfolgreich" und bleiben Einnahme)
local function noteMailMoney(index)
  local _, _, sender, subject, money = GetInboxHeaderInfo(index)
  if ns.IsSecret(sender) or ns.IsSecret(subject) or ns.IsSecret(money) then return end
  if type(money) ~= "number" or money <= 0 then return end
  if isOwnCharacter(sender) or (type(subject) == "string" and ChatPatterns.MatchAny(subject, refundSubjects)) then
    ns.Debug("money", "mail money %s from %s (%s) is no income", money, tostring(sender), tostring(subject))
    ignoreMail(money, true)
  end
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
  ignoredMail = {}
end)

ns.RegisterEvent("PLAYER_MONEY", function()
  local current = GetMoney()
  local transfer = transferUntil ~= nil and GetTime() <= transferUntil
  transferUntil = nil
  if lastMoney and transfer then
    ns.Debug("money", "bank transfer %s ignored", current - lastMoney)
  elseif lastMoney and current > lastMoney then
    local amount = takeIgnoredMail(current - lastMoney, true)
    if amount > 0 then bookIncome(amount) end
  elseif lastMoney and current < lastMoney then
    local amount = takeIgnoredMail(lastMoney - current, false)
    if amount > 0 then
      local kind = spendingKind()
      ns.Debug("money", "spent %s as %s", amount, kind)
      Stats.Increment(kind, amount)
    end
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

-- Post: Entnahme des Golds (Einzeln oder "Alles öffnen") und Senden an eigene Charaktere
for _, name in ipairs({ "TakeInboxMoney", "AutoLootMailItem" }) do
  if type(_G[name]) == "function" then hooksecurefunc(name, noteMailMoney) end
end
if type(SendMail) == "function" and GetSendMailMoney then
  hooksecurefunc("SendMail", function(recipient)
    local money = GetSendMailMoney()
    if ns.IsSecret(recipient) or ns.IsSecret(money) or type(money) ~= "number" or money <= 0 then return end
    if isOwnCharacter(recipient) then ignoreMail(money, false) end
  end)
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
