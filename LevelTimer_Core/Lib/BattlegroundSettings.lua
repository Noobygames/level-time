-- Einstellungen je Schlachtfeld (LT-632): AV, AB, WSG und DS dürfen einige Anzeige-Einstellungen mit eigenem Wert
-- überschreiben, alles Nicht-Gesetzte erbt den globalen Wert (db.bgPer[Schlachtfeld][Einstellung], nur gesetzte
-- Werte stehen dort). Liegt hier in der Basis, damit der Reiter von Level Time die Liste schon beim Laden kennt, bevor
-- Battle Time geladen ist; welches Schlachtfeld gerade läuft, meldet Battle Time über SetKeyProvider.
-- Neue überschreibbare Einstellung (Prognose, Boss-Leben, Balken ...): eine Zeile in KEYS, Lesen im Modul mit
-- BattlegroundSettings.Get(key) statt ns.db[key]; die Oberfläche (AddOptions) baut sich aus KEYS.
-- Überschreibbar: bgDisplayObjectives (Ziele im Fenster), bgDisplayMarks (Marken im Fenster), bgDisplayScore (Spielstand),
-- bgDisplayForecast (Siegprognose), bgDisplayBosses (Gesundheit der Generäle), bgDisplayCarriers (Flaggenträger, LT-670),
-- bgMapTimers (Kartenzeiten),
-- bgDisplayMap (eigene Karte als Fenster, LT-630).
LevelTimerCore.Define("BattlegroundSettings", function(_, ns)
  local BattlegroundSettings = {}
  ns.BattlegroundSettings = BattlegroundSettings

  -- Schlachtfeld-Schlüssel (wie die Vorschau von Battle Time) und ihre Namen (Locale-Schlüssel)
  local BATTLEGROUNDS = { "av", "ab", "wsg", "ds" }
  BattlegroundSettings.BATTLEGROUNDS = BATTLEGROUNDS
  -- { key = Einstellung, label = Locale-Schlüssel des Schalters, requires = Einstellungen, von denen eine an sein muss
  -- (optional) }
  local WINDOW = { "bgDisplay" }
  local BOSS_DISPLAYS = { "bgDisplay", "bgDisplayMap" }  -- Generäle und Träger zeigt auch das Karten-Fenster
  local KEYS = {
    { key = "bgDisplayObjectives", label = "BG_OBJECTIVES_TOGGLE", requires = WINDOW },
    { key = "bgDisplayMarks", label = "BG_MARKS_TOGGLE", requires = WINDOW },
    { key = "bgDisplayScore", label = "BG_SCORE_TOGGLE", requires = WINDOW },
    { key = "bgDisplayForecast", label = "BG_FORECAST_TOGGLE", requires = WINDOW },
    { key = "bgDisplayBosses", label = "BG_BOSSES_TOGGLE", requires = BOSS_DISPLAYS },
    { key = "bgDisplayCarriers", label = "BG_CARRIERS_TOGGLE", requires = BOSS_DISPLAYS },
    { key = "bgMapTimers", label = "BG_MAP_TIMERS_TOGGLE" },
    { key = "bgDisplayMap", label = "BG_MAP_HUD_TOGGLE" },
  }
  BattlegroundSettings.KEYS = KEYS

  ns.RegisterDefaults({ settings = { bgPer = {}, bgPerSelected = BATTLEGROUNDS[1] } })

  local keyProvider = function() return nil end
  -- fn() -> Schlachtfeld-Schlüssel oder nil (nicht in einem Schlachtfeld)
  function BattlegroundSettings.SetKeyProvider(fn) keyProvider = fn end

  -- Eigener Wert dieses Schlachtfelds, nil = geerbt
  function BattlegroundSettings.Stored(battleground, key)
    local own = ns.db.bgPer and ns.db.bgPer[battleground]
    return own and own[key]
  end

  -- Wirksamer Wert: Schlachtfeld (Vorgabe: das aktuelle) -> eigener Wert -> global
  function BattlegroundSettings.Get(key, battleground)
    local stored = BattlegroundSettings.Stored(battleground or keyProvider(), key)
    if stored ~= nil then return stored end
    return ns.db[key]
  end

  function BattlegroundSettings.Set(battleground, key, value)
    ns.db.bgPer = ns.db.bgPer or {}
    ns.db.bgPer[battleground] = ns.db.bgPer[battleground] or {}
    ns.db.bgPer[battleground][key] = value
    ns.ApplySettings()
  end

  local OVERRIDABLE = {}
  for _, entry in ipairs(KEYS) do OVERRIDABLE[entry.key] = true end
  function BattlegroundSettings.IsOverridable(key) return OVERRIDABLE[key] == true end

  -- Wirksamen Wert im aktuellen Schlachtfeld ändern (Schnellmenü, Ausblenden im Edit-Modus): hat es einen eigenen Wert,
  -- diesen, sonst den globalen
  function BattlegroundSettings.SetEffective(key, value)
    local battleground = keyProvider()
    if battleground and OVERRIDABLE[key] and BattlegroundSettings.Stored(battleground, key) ~= nil then
      BattlegroundSettings.Set(battleground, key, value)
    else
      ns.Set(key, value)
    end
  end

  -- Zurück auf den globalen Wert (Rechtsklick in den Einstellungen); leere Tabelle entfällt
  function BattlegroundSettings.Reset(battleground, key)
    local own = ns.db.bgPer and ns.db.bgPer[battleground]
    if not own then return end
    own[key] = nil
    if next(own) == nil then ns.db.bgPer[battleground] = nil end
    ns.ApplySettings()
  end

  -- Abschnitt "Je Schlachtfeld" in einen Einstellungsbaukasten (OptionsBuilder): Auswahl des Schlachtfelds, darunter
  -- ein Schalter je KEYS-Eintrag mit dem Wert dieses Schlachtfelds; Klick auf die Markierung oder Rechtsklick setzt
  -- ihn wieder auf den globalen Wert
  function BattlegroundSettings.AddOptions(builder)
    local Builder = ns.OptionsBuilder
    local choices = {}
    for index, battleground in ipairs(BATTLEGROUNDS) do
      choices[index] = { value = battleground, name = function() return ns.L["BT_PREVIEW_NAME_" .. battleground:upper()] end }
    end
    local function selected() return ns.db.bgPerSelected end
    local toggles = {}
    for index, entry in ipairs(KEYS) do
      local key = entry.key
      toggles[index] = {
        label = entry.label,
        get = function() return BattlegroundSettings.Get(key, selected()) end,
        set = function(checked) BattlegroundSettings.Set(selected(), key, checked) end,
        reset = {
          get = function() return BattlegroundSettings.Stored(selected(), key) end,
          set = function(value)
            if value == nil then BattlegroundSettings.Reset(selected(), key) else BattlegroundSettings.Set(selected(), key, value) end
          end,
          default = function() return nil end,
        },
      }
      if entry.requires then
        Builder.Requires(toggles[index], "any", entry.requires)
        -- zählt der Wert des gewählten Schlachtfelds: das Karten-Fenster kann nur dort an sein
        toggles[index].enabled = function()
          for _, setting in ipairs(entry.requires) do
            if BattlegroundSettings.Get(setting, selected()) then return true end
          end
          return false
        end
      end
    end
    builder.AddSection("BT_SECTION_PER_BG")
    builder.AddHint("BT_PER_BG_HINT")
    builder.AddChooser({ label = "BT_PER_BG", setting = "bgPerSelected", choices = choices })
    builder.AddToggles(toggles)
  end
end)
