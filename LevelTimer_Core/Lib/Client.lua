-- Welcher Client läuft. Für Funktionen, die es nur in einem Client gibt (z.B. Camp-Buffs in
-- WoW Forever); deren Einstellungen erscheinen in anderen Clients gar nicht.
-- Grundlage ist die Interface-Version (4. Wert von GetBuildInfo), z.B. 16001 = WoW Forever 1.60.1.
-- Gleiche Zuordnung wie beim BigWigs-Packager (16xxx = forever).
LevelTimerCore.Define("Client", function(_, ns)

  local Client = {}
  ns.Client = Client

  local FOREVER_FIRST, FOREVER_LAST = 16000, 16999

  function Client.GetInterfaceVersion()
    return select(4, GetBuildInfo())
  end

  function Client.IsForever()
    local version = Client.GetInterfaceVersion()
    return version >= FOREVER_FIRST and version <= FOREVER_LAST
  end

  -- Retail (Mainline, 10.x und neuer): z.B. 120105
  local RETAIL_FIRST = 100000

  function Client.IsRetail()
    return Client.GetInterfaceVersion() >= RETAIL_FIRST
  end

  -- Classic Era (1.x ohne WoW Forever): z.B. 11509
  local CLASSIC_ERA_LAST = 19999

  function Client.IsClassicEra()
    return Client.GetInterfaceVersion() <= CLASSIC_ERA_LAST and not Client.IsForever()
  end

  -- Burning Crusade (Classic, Anniversary): z.B. 20506
  local BURNING_CRUSADE_FIRST, BURNING_CRUSADE_LAST = 20000, 29999

  function Client.IsBurningCrusade()
    local version = Client.GetInterfaceVersion()
    return version >= BURNING_CRUSADE_FIRST and version <= BURNING_CRUSADE_LAST
  end

  -- Gildenbank (Reparatur aus der Gildenkasse); Classic Era hat keine
  function Client.HasGuildBank()
    return CanGuildBankRepair ~= nil and not Client.IsClassicEra()
  end

  -- Flavor wie der Ordner der Installation (_forever_, _classic_era_, _anniversary_, _retail_): Schlüssel der
  -- mitgelieferten Flugzeiten (Assist/FlightTimesData.lua, tools/flights), weil Strecken je Client abweichen können
  function Client.Flavor()
    if Client.IsForever() then return "forever" end
    if Client.IsRetail() then return "retail" end
    if Client.IsBurningCrusade() then return "anniversary" end
    if Client.IsClassicEra() then return "classic_era" end
    return "other"
  end

  -- Ob der Spieler in einem Schlachtfeld (Instanztyp "pvp") ist; geheime Werte zählen als nein
  function Client.IsInBattleground()
    if not IsInInstance then return false end
    local _, instanceType = IsInInstance()
    return not ns.IsSecret(instanceType) and instanceType == "pvp"
  end

  -- Abruf der Kampflog-Felder (COMBAT_LOG_EVENT_UNFILTERED) oder nil. WoW Forever 1.60.1 hat in C_CombatLog kein
  -- GetCurrentEventInfo (forever CombatLogDocumentation.lua; nur C_CombatLogSecure, SecureOnly), der globale Alias
  -- CombatLogGetCurrentEventInfo zeigt dort auf die fehlende Funktion. Classic Era hat beides. Ohne Abruf nutzen
  -- Todesursache (Death Recap), Boss-Kills (UNIT_DIED) und Schwungbalken (PLAYER_SWING) Ersatzquellen (LT-267).
  Client.CombatLogEventInfo = (C_CombatLog and C_CombatLog.GetCurrentEventInfo) or CombatLogGetCurrentEventInfo

  -- Name und Realm einer Einheit. In WoW Forever liefert UnitName als zweiten Wert den Nachnamen statt des Realms
  -- (Blizzard Camelot/NameUtil.lua), dort gibt es daher keinen Realm.
  function Client.UnitNameAndRealm(unit)
    local name, second = UnitName(unit)
    if Client.IsForever() then return name, nil end
    return name, second
  end

  -- Trennzeichen zwischen Vor- und Nachname (Blizzard Camelot/NameUtil.lua)
  local separators = Constants and Constants.CharacterNameSeparatorConsts
  Client.SURNAME_SEPARATOR = separators and separators.CHARACTERNAME_SURNAME_SEPARATOR or " "

  -- Ganzer Name einer Einheit ohne Realm, wie ihn Chat, Beute-Historie und Gruppensuche schreiben: in WoW Forever
  -- "Vorname Nachname", sonst der Name. nil ohne Einheit; ein geheimer Name kommt unverändert zurück.
  function Client.FullName(unit)
    local name, surname = UnitName(unit)
    if ns.IsSecret(name) or ns.IsSecret(surname) or not name then return name end
    if not Client.IsForever() or not surname or surname == "" then return name end
    return name .. Client.SURNAME_SEPARATOR .. surname
  end

  -- Kennt der Spieler den Zauber? Nie nur IsPlayerSpell fragen: WoW Forever definiert es nur mit dem CVar
  -- loadDeprecationFallbacks (Blizzard_DeprecatedSpellBook)
  function Client.KnowsSpell(spellId)
    if C_SpellBook and C_SpellBook.IsSpellKnown then return C_SpellBook.IsSpellKnown(spellId) == true end
    if IsPlayerSpell then return IsPlayerSpell(spellId) == true end
    return IsSpellKnown ~= nil and IsSpellKnown(spellId) == true
  end

  -- Rangliste aller Spieler im Schlachtfeld abrufbar (fehlt in Classic Era)
  function Client.HasBattlegroundScores()
    return C_PvP ~= nil and C_PvP.GetScoreInfo ~= nil and GetNumBattlefieldScores ~= nil
  end

  -- Realm des eingeloggten Charakters: Client, sonst der gespeicherte des Charakters (ns.character.realm; WoW Forever
  -- liefert GetRealmName früh beim Login evtl. leer). Alle Addons bilden damit dieselben Schlüssel.
  function Client.RealmName()
    local realm = GetRealmName and GetRealmName()
    if type(realm) == "string" and realm ~= "" then return realm end
    return ns.character and ns.character.realm or ""
  end

  -- Schlüssel der Charakter-Daten ("Name-Realm"), gleich in allen Addons
  function Client.CharacterKey(name, realm)
    return name .. "-" .. realm
  end
end)
