-- Nachrichten an Gruppe oder Gilde senden (Level-Up-Ansage, Mana-Ansage):
--   GroupChat.PartyChannel()  "INSTANCE_CHAT" für Gruppen aus Dungeonsuche/Schlachtfeld, sonst "PARTY", nil allein
--   GroupChat.PremadeChannel()  wie PartyChannel, aber nil in Zufallsgruppen (Dungeonsuche, Schlachtfeld) und in
--                             PvP-Instanzen: persönliche Ansagen (Questfortschritt, Statistik) gehen nicht an Fremde
--   GroupChat.GuildChannel()  "GUILD" oder nil ohne Gilde
--   GroupChat.Locked()        Blizzard sperrt Chat-Nachrichten von Addons (z.B. Bosskämpfe in Retail/WoW Forever,
--                             im Debug-Log in Forever-Dungeons gesehen); dann nichts senden statt "Aktion blockiert"
--   GroupChat.Send(text, chatType)  mit Präfix "Level Time: ", Farbcodes und Links entfernt
--   GroupChat.SendWithLinks(text, chatType)  ebenso, aber Links vom Client (z.B. GetQuestLink) bleiben; der Aufrufer
--                             gibt alle anderen Teile schon als reinen Text (Format.PlainText) hinein
--   GroupChat.Sanitize(text)  Links unverändert und unteilbar, sonst Farbcodes weg, freie | verdoppelt, auf MAX_TEXT an Teilgrenzen gekappt
--   GroupChat.Preview(text)   Vorschau aus den Einstellungen: nur lokal in den eigenen Chat mit Kennzeichnung, nie gesendet
--   GroupChat.MAX_TEXT        so viele Bytes darf text haben (Chat-Grenze 255 Bytes samt Präfix, Links zählen voll)
--   GroupChat.AddonApi()      C_ChatInfo, wenn der Client Addon-Nachrichten senden kann, sonst nil
--   GroupChat.NewAddonQueue(prefix, maxSize, debugArea)  gedrosseltes Senden von Addon-Nachrichten (der Aufrufer ruft
--                             Flush im Takt über ns.Every): Push(message, chatType, target) hängt an (voll: die
--                             älteste fällt weg), Flush(chatType) sendet die älteste (chatType für Einträge ohne
--                             eigenen Kanal; nichts bei Chat-Sperre; bei Drossel bleibt der Eintrag), Last(), Size(), Clear()
--   GroupChat.ShouldRetry(result)  true, wenn SendAddonMessage mit diesem Ergebnis später erneut versucht werden soll
--   GroupChat.IsOwnSender(sender)  true, wenn eine Addon-Nachricht vom eigenen Charakter stammt
-- C_ChatInfo.SendChatMessage ersetzt seit 11.2 die globale Funktion; ältere Clients haben nur diese.
LevelTimerCore.Define("GroupChat", function(_, ns)

  local GroupChat = {}
  ns.GroupChat = GroupChat

  local PREFIX = ns.DISPLAY_NAME .. ": "
  local MAX_MESSAGE_BYTES = 255
  GroupChat.MAX_TEXT = MAX_MESSAGE_BYTES - #PREFIX

  function GroupChat.PartyChannel()
    if not IsInGroup then return nil end
    if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    if IsInGroup() then return "PARTY" end
    return nil
  end

  local PVP_INSTANCE_TYPES = { pvp = true, arena = true }

  function GroupChat.PremadeChannel()
    local chatType = GroupChat.PartyChannel()
    if chatType ~= "PARTY" then return nil end
    local _, instanceType = IsInInstance()
    if PVP_INSTANCE_TYPES[instanceType] then return nil end
    return chatType
  end

  function GroupChat.GuildChannel()
    return IsInGuild and IsInGuild() and "GUILD" or nil
  end

  function GroupChat.Locked()
    return C_ChatInfo ~= nil and C_ChatInfo.InChatMessagingLockdown ~= nil
      and C_ChatInfo.InChatMessagingLockdown() == true
  end

  function GroupChat.AddonApi()
    return C_ChatInfo and C_ChatInfo.SendAddonMessage and C_ChatInfo or nil
  end

  -- Präfix für Addon-Nachrichten erst anmelden, wenn die Funktion an ist (isEnabled()); einmal je Sitzung, denn
  -- abmelden kann der Client ein Präfix nicht
  function GroupChat.RegisterPrefix(prefix, isEnabled)
    local registered = false
    ns.RegisterApply(function()
      if registered or not isEnabled() then return end
      registered = true
      local api = GroupChat.AddonApi()
      if api and api.RegisterAddonMessagePrefix then api.RegisterAddonMessagePrefix(prefix) end
    end)
  end

  -- Enum.SendAddonMessageResult, bei denen dieselbe Nachricht später durchgeht: 3 AddonMessageThrottle,
  -- 8 ChannelThrottle, 9 GeneralError, 11 AddOnMessageLockdown
  local RETRY_RESULTS = { [3] = true, [8] = true, [9] = true, [11] = true }
  local MAX_TRIES = 20

  -- false: ältere Clients
  function GroupChat.ShouldRetry(result)
    return result == false or RETRY_RESULTS[result] == true
  end

  function GroupChat.NewAddonQueue(prefix, maxSize, debugArea)
    local entries = {}
    local queue = {}

    function queue.Push(message, chatType, target)
      if #entries >= maxSize then table.remove(entries, 1) end
      table.insert(entries, { message = message, chatType = chatType, target = target })
    end

    -- Text der zuletzt angehängten Nachricht (zum Überspringen von Wiederholungen)
    function queue.Last()
      local entry = entries[#entries]
      return entry and entry.message
    end

    function queue.Size() return #entries end

    function queue.Clear() entries = {} end

    function queue.Flush(chatType)
      local api = GroupChat.AddonApi()
      if not api or #entries == 0 or GroupChat.Locked() then return end
      local entry = entries[1]
      entry.tries = (entry.tries or 0) + 1
      ns.Debug(debugArea, "send %s to %s %s", entry.message, entry.chatType or chatType, entry.target or "")
      local result = api.SendAddonMessage(prefix, entry.message, entry.chatType or chatType, entry.target)
      if GroupChat.ShouldRetry(result) and entry.tries < MAX_TRIES then return end
      table.remove(entries, 1)
    end

    return queue
  end

  function GroupChat.Send(text, chatType)
    local send = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
    ns.Debug("groupchat", "%s: %s", chatType, text)
    -- freie "|" aus Nutzertext (Titel, Links) würden sonst "invalid escape code" auslösen
    send(PREFIX .. GroupChat.Sanitize(ns.Format.PlainText(text)), chatType)
  end

  -- Text ohne Link: Farbcodes weg, freie "|" verdoppelt
  local function plainToken(text)
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:|]*:", ""):gsub("|r", "")
    return (text:gsub("|", "||"))
  end

  -- Kürzt Text auf höchstens max Bytes, ohne ein "||"-Paar oder ein UTF-8-Zeichen zu zerschneiden
  local function cutPlain(text, max)
    local cut = text:sub(1, max)
    while #cut > 0 and cut:byte(-1) >= 0x80 and cut:byte(-1) < 0xC0 do cut = cut:sub(1, -2) end
    if #cut > 0 and cut:byte(-1) >= 0xC0 then cut = cut:sub(1, -2) end
    if #(cut:match("|*$")) % 2 == 1 then cut = cut:sub(1, -2) end
    return cut
  end

  -- Für den Chat zulässig machen: ein ganzer Link (|c…|H…|h[…]|h|r, auch |cnIQ3:) bleibt unverändert und unteilbar,
  -- sonstige Farbcodes fallen weg, freie "|" werden verdoppelt; über MAX_TEXT hinaus wird an Teilgrenzen gekappt
  function GroupChat.Sanitize(text)
    local tokens, pos = {}, 1
    while pos <= #text do
      local from, to = text:find("|H[^|]*|h[^|]*|h", pos)
      local plain = text:sub(pos, (from or #text + 1) - 1)
      local link
      if from then
        local color = plain:match("|c%x%x%x%x%x%x%x%x$") or plain:match("|cn[^:|]*:$")
        if color then plain = plain:sub(1, -#color - 1) end
        link = (color or "") .. text:sub(from, to)
        if color and text:sub(to + 1, to + 2) == "|r" then link, to = link .. "|r", to + 2 end
      end
      if plain ~= "" then tokens[#tokens + 1] = { text = plainToken(plain), plain = true } end
      if not from then break end
      tokens[#tokens + 1] = { text = link }
      pos = to + 1
    end
    local out, size = {}, 0
    for _, token in ipairs(tokens) do
      local room = GroupChat.MAX_TEXT - size
      if #token.text <= room then
        out[#out + 1] = token.text
        size = size + #token.text
      else
        if token.plain then out[#out + 1] = cutPlain(token.text, room) end
        break
      end
    end
    return table.concat(out)
  end

  function GroupChat.SendWithLinks(text, chatType)
    local send = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
    text = GroupChat.Sanitize(text)
    ns.Debug("groupchat", "%s: %s", chatType, text)
    local message = PREFIX .. text
    local ok, err = pcall(send, message, chatType)
    if not ok then ns.Debug("chat", "send failed: %s | %s", tostring(err), (message:gsub("|", "||"))) end
  end

  -- Vorschau (Testen-Knöpfe in den Einstellungen): dieselbe Zeile, die gesendet würde, aber nur im eigenen Chat
  function GroupChat.Preview(text)
    ns.Print(ns.L.PREVIEW_TAG .. " " .. text)
  end

  -- Eigene Addon-Nachrichten kommen zurück: Absender "Name" oder "Name-Realm" mit normalisiertem Realm
  -- (ohne Leerzeichen und Bindestriche, z.B. "AzjolNerub"). GetNormalizedRealmName fehlt evtl. in manchen Clients
  -- und liefert früh beim Login nil; dann aus Client.RealmName nachbilden (Client oder gespeicherter Realm).
  local function ownRealm()
    local realm = GetNormalizedRealmName and GetNormalizedRealmName()
    if type(realm) == "string" and realm ~= "" then return realm end
    return (ns.Client.RealmName():gsub("[%s%-]", ""))
  end

  function GroupChat.IsOwnSender(sender)
    if type(sender) ~= "string" then return false end
    local name, realm = sender:match("^([^-]+)-?(.*)$")
    -- WoW Forever: Absender mit Nachname ("Vorname Nachname"); ein anderer Spieler kann denselben Vornamen haben
    if name ~= ns.Client.FullName("player") and name ~= UnitName("player") then return false end
    return realm == "" or realm == ownRealm()
  end
end)
