-- Gespeicherte Daten: CooldownTimeDB = { settings = { language, disabled = { [Regel-Id] = true }, learned = { [Regel-Id] =
-- { [Spell-ID] = true } }, noSound/noGlow = { [Regel-Id] = true }, ruleCfg, seeded, iconSize, soundFile, minimap = { hide, angle },
-- cdBarShow/cdIconSize/cdSpacing/cdGrow/cdOnlyActive/cdTrinkets/cdPrepShow/cdPrepRemind/
-- cdSpells/cdItems/cdHidden/cdPicked/cdGroups (Leiste), frames = { ... } } }.
-- Gelernte Aura-IDs gelten für alle Charaktere (Ränge sind dieselben).
CooldownTimeCore.Define("Core/Database", function(_, ns)

ns.RegisterDefaults({
  settings = {
    language = ns.AUTO_LANGUAGE,  -- folgt dem Client, bis bewusst gewählt
    disabled = {},
    learned = {},
    noSound = {},  -- Regeln ohne Ton (Voreinstellung der Regel gilt, solange nichts gespeichert ist)
    noGlow = {},  -- alt (Schalter "Leuchten" entfernt): beim Login in ruleCfg.glow übernommen (Assist/RuleConfig.lua)
    showWhen = {},  -- Anzeigebedingungen (Core/Conditions.lua): [Schlüssel] = { combat, group, raid, dungeon, battleground, arena }
    ruleCfg = {},  -- Editor (Assist/RuleConfig.lua): [Regel-Id] = { stacks, remaining, cond, glow, color, sound, text }, nur Abweichungen
    seeded = {},  -- Regeln, deren Voreinstellung (z.B. Ton aus) schon einmal gesetzt wurde
    iconSize = 56,
    actionGlow = true,  -- Hauptschalter: gewählte Zauber auf der Aktionsleiste leuchten (Assist/ActionGlow.lua)
    soundFile = 567397,  -- Datei-ID Schlachtzugswarnung (UI/SoundList.lua)
    cdBarShow = true,  -- Abklingzeit-Leiste (Assist/CooldownBar.lua)
    cdIconSize = 40,  -- Kern-Zeile; die Nebenzeile ist 8 kleiner
    cdSpacing = 4,
    cdGrow = "right",  -- right, left, up, down
    cdOnlyActive = false,  -- true: nur Zauber mit laufender Abklingzeit zeigen (Lücken schließen sich); sonst feste Plätze;
    cdReadyGlow = true,  -- kurzes Leuchten, wenn ein Zauber bereit wird (nur lesbare Werte)
    cdSortByRemaining = false,  -- kürzeste Restzeit zuerst (nur lesbare Werte)
    cdTrinkets = true,  -- Schmuck mit Benutzen-Effekt (Plätze 13/14) auf der Leiste
    cdPrepShow = true,  -- Vorbereitungs-Zeile: Essen, Elixier, Waffenöl, nur außerhalb des Kampfs (Assist/PrepBar.lua)
    cdPrepRemind = true,  -- beim Betreten eines Dungeons einmal melden, was fehlt
    cdSpells = {},  -- eigene Zauber der Leiste (Spell-IDs)
    cdItems = {},  -- eigene Gegenstände der Leiste (Item-IDs, nur im Besitz gezeigt)
    cdHidden = {},  -- ausgeblendete Voreinstellungen: [niedrigste Rang-ID] = true
    cdPicked = {},  -- aus dem Zauberbuch gewählte Zauber: [Klasse][Zaubername] = true
    cdGroups = { SHAMAN = { { 8042, 8050, 8056 } } },  -- Zusammenfassen: [Klasse] = { { Zeilenschlüssel } }; Standard: Schocks
    abShowBuffs = true,  -- Aura-Leiste: eigene Buffs (Assist/AuraBar.lua)
    abShowDebuffs = true,  -- eigene Debuffs/DoTs am Ziel
    abShowMissing = false,  -- abgedunkelte Symbole für fehlende Selbst-Buffs (nur lesbarer Pfad); aus: sonst dauernd sichtbar
    abIconSize = 32,
    abSpacing = 4,
    abGrow = "right",  -- right, left, up, down
    saEnabled = true,  -- Stapel-Auren: Bild-Kranz um den Charakter (Assist/StackAuras.lua)
    saPulseEndless = true,  -- Stufe Max pulsiert, solange sie gilt (aus: nur wenige Durchgänge, AlertEffects.Pulse)
    saStyle = {},  -- [Regel-Id] = Stil 1..AuraSprites.STYLES der gewählten Schadensart; leer = Vorgabe der Definition
    saTheme = {},  -- [Regel-Id] = Thema (AuraSprites.THEMES); leer = Vorgabe der Definition
    saLayout = {},  -- [Regel-Id] = Anordnung (AuraSprites.SHAPES); leer = Vorgabe der Definition
    asMute = false,  -- Aura-Töne (Assist/AuraSounds.lua): alle stumm
    asChannel = "Master",  -- Master oder SFX
    asCustom = {},  -- eigene Aura-IDs (Buffs auf dem Spieler)
    asSounds = {},  -- [Schlüssel der Aura] = { gained, faded, stack = Datei-ID, stacks = Schwelle }
    minimap = { hide = false, showHosted = false, angle = 225 },  -- hide: allein; showHosted: mit Level Time (Standard aus)
    optionsWindows = {},  -- Größe, Position und letzte Seite des Einstellungsfensters (OptionsBuilder)
  },
})

-- Version 2: "Schlachtzugswarnung" und "Bereitschaftscheck" hatten falsche Datei-IDs (Knopfklick und Stufenaufstieg)
local SCHEMA_VERSION = 2
local WRONG_SOUND_IDS = { [567481] = 567397, [567478] = 567409 }
local function fixSoundId(value) return WRONG_SOUND_IDS[value] or value end
local migrations = {
  [2] = function(settings)
    settings.soundFile = fixSoundId(settings.soundFile)
    for _, config in pairs(type(settings.asSounds) == "table" and settings.asSounds or {}) do
      for _, field in ipairs({ "gained", "faded", "stack" }) do config[field] = fixSoundId(config[field]) end
    end
  end,
}

local function load()
  local root = _G[ns.CT_OPTS.savedVariables] or {}
  _G[ns.CT_OPTS.savedVariables] = root
  root.settings = root.settings or {}
  local settings = root.settings
  ns.Migrate.Run(settings, migrations, SCHEMA_VERSION)
  for key, value in pairs(ns.defaults.settings) do
    if settings[key] == nil then settings[key] = ns.CopyValue(value) end
  end
  ns.db = settings
end

ns.RegisterEvent("PLAYER_LOGIN", function() ns.RunLogin(load) end)
end)
