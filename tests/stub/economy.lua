-- Teil der nachgebauten WoW-API (tests/wow_stub.lua):
-- Geld, Questlog, Hooks, Händler, Gildenbank, Taschen, Quest-Aktionen, Dialoge, Ablehnungen.
-- Gemeinsame Helfer kommen über stub (Spielzustand, Frames).
local stub = ...
local state = stub.state

-- Nur C_CurrencyInfo: das globale GetCoinTextureString ist im Client ein Kompatibilitäts-Alias
C_CurrencyInfo = { GetCoinTextureString = function(copper) return copper .. "c" end }
function GetTitleText() return state.questTitle end
function IsInInstance()
  if state.instance then return true, state.instance.type end
  return false, "none"
end
-- andere Einheiten: units[unit].faction (sonst die des Spielers)
function UnitFactionGroup(unit)
  local other = unit and unit ~= "player" and state.units[unit]
  return other and other.faction or state.faction
end
function GetBattlefieldWinner() return state.battlefieldWinner end
-- Punktestand-Widgets oben mittig: state.uiWidgets = { { id, type (0 Text, 3 Doppelbalken), text, state, left, right } }
C_UIWidgetManager = {
  GetTopCenterWidgetSetID = function() return 1 end,
  GetAllWidgetsBySetID = function()
    local list = {}
    for index, widget in ipairs(state.uiWidgets or {}) do
      list[index] = { widgetID = widget.id, widgetType = widget.type, orderIndex = index }
    end
    return list
  end,
  GetDoubleStatusBarWidgetVisualizationInfo = function(id)
    for _, widget in ipairs(state.uiWidgets or {}) do
      if widget.id == id then return { leftBarValue = widget.left, rightBarValue = widget.right, leftBarMax = widget.max } end
    end
  end,
  GetIconAndTextWidgetVisualizationInfo = function(id)
    for _, widget in ipairs(state.uiWidgets or {}) do
      if widget.id == id then return { text = widget.text, state = widget.state or 1 } end
    end
  end,
}
-- Schlachtfeld-Warteschlangen: state.battlefieldQueues = { { status, mapName, suspend, waited (ms), estimated (ms) } }
function GetMaxBattlefieldID() return #(state.battlefieldQueues or {}) end
function GetBattlefieldStatus(index)
  local queue = (state.battlefieldQueues or {})[index]
  if not queue then return "none" end
  return queue.status, queue.mapName, nil, nil, queue.suspend
end
-- Einlass bereit (status "confirm"): queue.expiration in Sekunden
-- Einladung annehmen/ablehnen: wow.battlefieldPorts = { { index, accept } }
wow.battlefieldPorts = {}
function AcceptBattlefieldPort(index, accept) table.insert(wow.battlefieldPorts, { index = index, accept = accept }) end
function GetBattlefieldPortExpiration(index) return ((state.battlefieldQueues or {})[index] or {}).expiration or 0 end
-- Geistheiler: state.spiritHealerTime (Sekunden bis zur nächsten Welle)
function GetAreaSpiritHealerTime() return state.spiritHealerTime or 0 end
function GetBattlefieldTimeWaited(index) return state.battlefieldQueues[index].waited end
function GetBattlefieldEstimatedWaitTime(index) return state.battlefieldQueues[index].estimated end
-- Spielstand und Ziele gibt es nicht in Classic Era (Szenarien era_*): state.matchState/matchDuration,
-- state.areaPois[mapID] = { { id, name, timed, seconds, textureIndex, atlasName } }
if not (SCENARIO or ""):match("^era_") then
  C_PvP = {
    GetActiveMatchState = function() return state.matchState or 0 end,
    GetActiveMatchDuration = function() return state.matchDuration or 0 end,
    -- Rangliste: state.scores = { { name, faction (0 Horde, 1 Allianz), classToken, damageDone, ... } }; Zahlen dürfen
    -- wow.SECRET sein (im Spiel geheim während des Kampfes)
    GetScoreInfo = function(index) return (state.scores or {})[index] end,
    -- eigene Zeile über die GUID: state.ownScoreInfo (nil = keine Angabe)
    GetScoreInfoByPlayerGuid = function() return state.ownScoreInfo end,
  }
  state.scoreRequests, state.scoreSorts = 0, {}
  function GetNumBattlefieldScores() return #(state.scores or {}) end
  function RequestBattlefieldScoreData() state.scoreRequests = state.scoreRequests + 1 end
  function SortBattlefieldScoreData(sortType) table.insert(state.scoreSorts, sortType) end
  local function poiOf(id)
    for _, list in pairs(state.areaPois or {}) do
      for _, poi in ipairs(list) do
        if poi.id == id then return poi end
      end
    end
  end
  C_AreaPoiInfo = {
    GetAreaPOIForMap = function(mapID)
      local ids = {}
      for _, poi in ipairs((state.areaPois or {})[mapID] or {}) do table.insert(ids, poi.id) end
      return ids
    end,
    IsAreaPOITimed = function(id) return poiOf(id).timed == true end,
    GetAreaPOISecondsLeft = function(id) return poiOf(id).seconds end,
    GetAreaPOIInfo = function(_, id)
      local poi = poiOf(id)
      return { name = poi.name, textureIndex = poi.textureIndex, atlasName = poi.atlasName,
        position = poi.x and { GetXY = function() return poi.x, poi.y end } or nil }
    end,
  }
  -- Symbolkoordinaten in Interface/Minimap/POIIcons: je Index ein Viertel einer Zeile
  C_Minimap = C_Minimap or {}
  function C_Minimap.GetPOITextureCoords(index) return index / 100, index / 100 + 0.01, 0, 1 end
end
-- Rufstand je Fraktions-ID: state.reputation = { [889] = 1200 } (Retail/Forever C_Reputation, Era GetFactionInfoByID)
if (SCENARIO or ""):match("^era_") then
  function GetFactionInfoByID(factionID)
    local value = (state.reputation or {})[factionID]
    if not value then return nil end
    return "Fraktion " .. factionID, "", 4, 0, 3000, value
  end
else
  C_Reputation = C_Reputation or {}
  function C_Reputation.GetFactionDataByID(factionID)
    local value = (state.reputation or {})[factionID]
    return value and { factionID = factionID, currentStanding = value } or nil
  end
end
if (SCENARIO or ""):match("^era_") then
  -- Era: Rangliste nur über GetBattlefieldScore (state.scores wie oben, honorableKills statt C_PvP)
  function GetNumBattlefieldScores() return #(state.scores or {}) end
  function RequestBattlefieldScoreData() state.scoreRequests = (state.scoreRequests or 0) + 1 end
  function GetBattlefieldScore(index)
    local s = (state.scores or {})[index]
    if not s then return nil end
    return s.name, s.killingBlows, s.honorableKills, s.deaths, s.honorGained, s.faction, 0, "Human", "Warrior",
      s.classToken, s.damageDone, s.healingDone
  end
end
function GetInstanceInfo()
  if not state.instance then return GetZoneText() end
  return state.instance.name, state.instance.type, state.instance.difficulty or 1, state.instance.difficultyName,
    state.instance.maxPlayers or 0, 0, false, state.instance.mapID
end
C_QuestLog = {
  IsQuestTrivial = function(questID) return state.trivialQuests[questID] or false end,
  IsRepeatableQuest = function(questID) return (state.repeatableQuests or {})[questID] == true end,
  -- Ziele je Quest: state.questLog[i] = { questID, title, isHeader, objectives = { { text, finished } } }
  GetQuestObjectives = function(questID)
    for _, quest in ipairs(state.questLog or {}) do
      if quest.questID == questID then return quest.objectives end
    end
  end,
}
-- Questtitel je ID (state.questTitles): Classic Era kennt nur C_QuestLog.GetQuestInfo, die anderen Clients
-- C_QuestLog.GetTitleForQuestID (Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua je Client)
local function questTitle(questID) return state.questTitles[questID] end
if state.interface == 11509 then
  C_QuestLog.GetQuestInfo = questTitle
else
  C_QuestLog.GetTitleForQuestID = questTitle
  -- Angeforderte Quest-IDs (state.questLoadRequests); der Test setzt danach state.questTitles wie der Server
  C_QuestLog.RequestLoadQuestByID = function(questID)
    state.questLoadRequests = state.questLoadRequests or {}
    table.insert(state.questLoadRequests, questID)
  end
end
-- Questlog wie in Classic Era/TBC (GetQuestLogTitle: 2. Level, 3. suggestedGroup, 8. questID); C_QuestLog.GetInfo
-- fehlt im Stub. Beobachtete Quests (Tracker): state.questWatches = { Log-Index, ... }
function GetNumQuestLogEntries()
  local quests = 0  -- 2. Rückgabe: Quests ohne Überschriften
  for _, quest in ipairs(state.questLog or {}) do
    if not quest.isHeader then quests = quests + 1 end
  end
  return #(state.questLog or {}), quests
end
function GetQuestLogTitle(index)
  local quest = state.questLog[index]
  return quest.title, quest.level or 1, quest.suggestedGroup or 0, quest.isHeader or false, false, quest.isComplete, 0, quest.questID
end
-- Belohnungs-XP je Quest-ID: questLog[i].rewardXp
function GetQuestLogRewardXP(questID)
  for _, quest in ipairs(state.questLog or {}) do
    if quest.questID == questID then return quest.rewardXp or 0, quest.rewardXp or 0 end
  end
  return 0, 0
end
-- Belohnungsgeld (Kupfer) je Quest-ID: questLog[i].rewardMoney
function GetQuestLogRewardMoney(questID)
  for _, quest in ipairs(state.questLog or {}) do
    if quest.questID == questID then return quest.rewardMoney or 0 end
  end
  return 0
end
-- Quest-Item je Logeintrag: questLog[i].specialItem = { link, Symbol }
function GetQuestLogSpecialItemInfo(index)
  local item = ((state.questLog or {})[index] or {}).specialItem
  if item then return item[1], item[2], 0, false end
end
function GetNumQuestWatches() return #(state.questWatches or {}) end
function GetQuestIndexForWatch(index) return (state.questWatches or {})[index] end
function GetNumQuestLeaderBoards(index)
  local quest = (state.questLog or {})[index]
  return quest and #(quest.objectives or {}) or 0
end
function GetQuestID() return state.questID or 0 end
function ItemTextGetItem() return state.itemTextName end
function strtrim(text) return (text:gsub("^%s+", ""):gsub("%s+$", "")) end
-- Wie im Client: Funktion ersetzen, Original zuerst, dann der Hook
function hooksecurefunc(target, nameOrHook, maybeHook)
  local owner, name, hook = _G, target, nameOrHook
  if type(target) == "table" then owner, name, hook = target, nameOrHook, maybeHook end
  local original = owner[name]
  owner[name] = function(...)
    local results = { original(...) }
    hook(...)
    return unpack(results)
  end
end

-- Geldänderung durch den Server: kommt wie im Client erst später, mit PLAYER_MONEY (wow.runTimers)
local function serverMoneyUpdate(delta)
  C_Timer.After(0, function()
    state.money = state.money + delta
    wow.fire("PLAYER_MONEY")
  end)
end

-- Bank: Ein- und Auszahlungen an Kontobank (C_Bank) und Gildenbank bewegen das Gold des Charakters
C_Bank = {
  DepositMoney = function(_, amount) serverMoneyUpdate(-amount) end,
  WithdrawMoney = function(_, amount) serverMoneyUpdate(amount) end,
}
function DepositGuildBankMoney(amount) serverMoneyUpdate(-amount) end
function WithdrawGuildBankMoney(amount) serverMoneyUpdate(amount) end
-- Händler; RepairAllItems bucht die Kosten ab (mit PLAYER_MONEY) und merkt sich die Reparatur in wow.repairs
wow.repairs = {}
-- Waren des Händlers: state.merchant.items = { Item-ID, ... } (Links wie im Client)
function GetMerchantNumItems() return #(state.merchant.items or {}) end
function GetMerchantItemLink(index)
  local itemID = (state.merchant.items or {})[index]
  return itemID and string.format("|cffffffff|Hitem:%d::::|h[Item %d]|h|r", itemID, itemID) or nil
end
function CanMerchantRepair() return state.merchant.canRepair end
function GetRepairAllCost() return state.merchant.repairCost, state.merchant.repairCost > 0 end
-- Gildenreparatur gelingt nur, wenn das, was die Gilde dem Charakter zahlt (merchant.guildFunds:
-- Abhebelimit bzw. Bankstand), die Kosten deckt; sonst bleibt alles kaputt wie im Client
function RepairAllItems(useGuildBank)
  local merchant = state.merchant
  local cost = merchant.repairCost
  if useGuildBank then
    if merchant.guildFunds < cost then return end
    merchant.guildFunds = merchant.guildFunds - cost
  else
    serverMoneyUpdate(-cost)
  end
  table.insert(wow.repairs, { cost = cost, guild = useGuildBank and true or false })
  merchant.repairCost = 0
end
function CanGuildBankRepair() return state.merchant.guildRepair end
-- Nur bekannt, wenn die Gildenbank in dieser Sitzung offen war; das Addon verlässt sich nicht darauf
function GetGuildBankMoney() return 0 end

-- Taschen; UseContainerItem verkauft (Händler offen angenommen): Gegenstand weg, Geld dazu (PLAYER_MONEY)
C_Container = {
  -- Gegenstands-Cooldown: state.itemCooldowns[itemID] = { start, duration } (fehlt = frei)
  GetItemCooldown = function(itemID)
    local cd = (state.itemCooldowns or {})[itemID] or { 0, 0 }
    return cd[1], cd[2], 1
  end,
  GetContainerNumSlots = function(bag) return state.bags[bag] and state.bagSlots or 0 end,
  GetContainerItemID = function(bag, slot)
    local item = state.bags[bag] and state.bags[bag][slot]
    return item and item.itemID
  end,
  GetContainerItemInfo = function(bag, slot)
    -- wie im Client: ohne Zahlen wirft die API einen Fehler
    assert(type(bag) == "number" and type(slot) == "number", "Usage: C_Container.GetContainerItemInfo(containerIndex, slotIndex)")
    return state.bags[bag] and state.bags[bag][slot]
  end,
  -- Questinfo je Platz: bags[bag][slot].questInfo = { isQuestItem, questID, isActive } (fehlt = kein Quest-Gegenstand)
  -- Ausrüstungssets je Platz: bags[bag][slot].sets = "Tank, PvP" (fehlt = in keinem Set)
  GetContainerItemEquipmentSetInfo = function(bag, slot)
    local info = state.bags[bag] and state.bags[bag][slot]
    local sets = info and info.sets
    return sets ~= nil, sets or ""
  end,
  GetContainerItemQuestInfo = function(bag, slot)
    local info = state.bags[bag] and state.bags[bag][slot]
    return info and info.questInfo or { isQuestItem = false, isActive = false }
  end,
  GetContainerNumFreeSlots = function(bag)
    local entry = state.freeSlots[bag]
    if not entry then return 0, 0 end
    return entry[1], entry[2]
  end,
  UseContainerItem = function(bag, slot)
    local info = state.bags[bag][slot]
    state.bags[bag][slot] = nil
    state.buyback = state.buyback or {}
    table.insert(state.buyback, info.itemID)
    serverMoneyUpdate((state.sellPrices[info.itemID] or 0) * info.stackCount)
  end,
  PickupContainerItem = function(bag, slot)
    state.cursorItem = { bag = bag, slot = slot }
  end,
}

-- Ausrüstungssets: state.equipmentSets = { { name, icon } } (ID = Index); EQUIPMENT_SETS_CHANGED feuert der Test
C_EquipmentSet = {
  GetEquipmentSetIDs = function()
    local ids = {}
    for index in ipairs(state.equipmentSets or {}) do ids[index] = index end
    return ids
  end,
  GetEquipmentSetInfo = function(setID)
    local set = (state.equipmentSets or {})[setID]
    if set then return set.name, set.icon end
  end,
}
-- Rückkauf-Fenster: state.buyback = { itemID, ... } (verkaufte Items, ältestes zuerst); BuybackItem nimmt eins heraus
function GetNumBuybackItems() return #(state.buyback or {}) end
function GetBuybackItemLink(index)
  local itemID = (state.buyback or {})[index]
  return itemID and ("|cffffffff|Hitem:" .. itemID .. "::::::::|h[Item " .. itemID .. "]|h|r") or nil
end
C_MerchantFrame = { GetBuybackItemID = function(index) return (state.buyback or {})[index] end }
-- Gegenstand am Mauszeiger (PickupContainerItem) wird gelöscht
function DeleteCursorItem()
  local cursor = state.cursorItem
  if cursor then state.bags[cursor.bag][cursor.slot] = nil end
  state.cursorItem = nil
end
-- Modifizierter Klick auf einen Taschenplatz (Classic-ContainerFrame); Tests rufen ihn mit einem Knopf-Frame auf
function ContainerFrameItemButton_OnModifiedClick() end
function BuybackItem(index) table.remove(state.buyback or {}, index) end
-- Quest-Aktionen landen in wow.questActions, z.B. { "accept" } oder { "selectAvailable", 123 }
wow.questActions = {}
local function questAction(...) table.insert(wow.questActions, { ... }) end
stub.questAction = questAction  -- auch für Gespräche mit NPCs (social.lua)
function QuestFlagsPVP() return state.questPvp end
function QuestGetAutoAccept() return state.questAutoAccept end
function AcceptQuest() questAction("accept") end
function AcknowledgeAutoAcceptQuest() questAction("acknowledge") end
function ConfirmAcceptQuest() questAction("confirm") end
function StaticPopup_Hide(name) questAction("hidePopup", name) end
function DeclineQuest() questAction("decline") end
-- Sichtbarer Dialog (StaticPopup_FindVisible): wow.visiblePopups[name] = Dialog-Frame
wow.visiblePopups = {}
function StaticPopup_FindVisible(name) return wow.visiblePopups[name] end
-- Abgelehnte Anfragen landen in wow.declined (Name der Funktion)
wow.declined = {}
for _, name in ipairs({ "CancelTrade", "DeclineGroup", "DeclineGuild", "CancelDuel" }) do
  _G[name] = function() table.insert(wow.declined, name) end
end

-- Post (Mail): state.inbox = { { sender = "...", subject = "...", money = 100, CODAmount = 0, hasItem = 1, ... } }
wow.mailLooted = {}
wow.mailAttached = {}
function GetInboxNumItems() return #(state.inbox or {}) end
function GetInboxHeaderInfo(index)
  local item = (state.inbox or {})[index]
  if not item then return end
  return nil, nil, item.sender, item.subject, item.money or 0, item.CODAmount or 0, item.daysLeft, item.hasItem or 0, item.wasRead,
    item.wasReturned, item.textCreated, item.canReply, item.isGM
end
-- Wie im Client ändert sich die Post erst nach dem Server-Update (hooksecurefunc-Zuhörer sehen noch das Gold)
local function clearMailMoney(item)
  C_Timer.After(0, function() item.money = 0 end)
end
function AutoLootMailItem(index)
  local item = (state.inbox or {})[index]
  if not item then return end
  table.insert(wow.mailLooted, { index = index, money = item.money or 0, hasItem = item.hasItem or 0 })
  if item.money and item.money > 0 then
    state.money = (state.money or 0) + item.money
    clearMailMoney(item)
  end
  item.hasItem = 0
end
function TakeInboxMoney(index)
  local item = (state.inbox or {})[index]
  if not item or not item.money then return end
  table.insert(wow.mailLooted, { index = index, money = item.money })
  state.money = (state.money or 0) + item.money
  clearMailMoney(item)
end
function TakeInboxItem(index)
  local item = (state.inbox or {})[index]
  if not item then return end
  table.insert(wow.mailLooted, { index = index, hasItem = item.hasItem })
  item.hasItem = 0
end
-- Senden: state.sendMailMoney = angehängtes Gold; SendMail bucht es samt Porto ab (wow.state.postage)
AUCTION_OUTBID_MAIL_SUBJECT = "Überboten: %s"
AUCTION_REMOVED_MAIL_SUBJECT = "Auktion abgebrochen: %s"
function GetSendMailMoney() return state.sendMailMoney or 0 end
function SendMail(recipient)
  wow.mailSent = { recipient = recipient, money = state.sendMailMoney or 0 }
  state.money = (state.money or 0) - (state.sendMailMoney or 0) - (state.postage or 0)
end
function ClickSendMailItemButton()
  if state.cursorItem then
    table.insert(wow.mailAttached, state.cursorItem)
    state.cursorItem = nil
  end
end
function CursorHasItem() return state.cursorItem ~= nil end
function ClearCursor() state.cursorItem, state.cursorSpell = nil, nil end
-- Vergleich ohne Groß-/Kleinschreibung (0 = gleich); im Client auch für Umlaute
function strcmputf8i(first, second)
  first, second = first:lower(), second:lower()
  if first == second then return 0 end
  return first < second and -1 or 1
end
