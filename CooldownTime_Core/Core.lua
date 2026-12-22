-- Engine für Aura-Alarm-Addons (Cooldown Time und weitere): jedes Modul in diesem Ordner meldet sich mit
-- CooldownTimeCore.Define an und wird erst von CooldownTimeCore.Embed gebaut, einmal je Addon und gebunden an dessen
-- eigenen Namespace (eigene Datenbank, Befehle, Texte). Ein Addon ruft Embed in seiner Bootstrap-Datei auf, nach
-- LevelTimerCore.Embed; danach registriert es seine Klassendaten (ns.ClassSets.Register). Gleiches Muster wie LevelTimer_Core/Core.lua.
CooldownTimeCore = {}

-- Schnittstellenstand der Engine: ein Addon verlangt mindestens diese Zahl (Bootstrap), damit eine veraltete Engine
-- neben einem neueren Addon eine lesbare Meldung statt Lua-Fehlern liefert. Bei jeder Erweiterung der Module erhöhen.
-- Die Engine braucht selbst Level Time Core ab CORE_API; ist die Basis älter, meldet sie 0. So bleiben auch ältere
-- Addons still, die nur die Engine-Nummer prüfen.
-- 3: Rules.Scan, CooldownSpells.AllPresets, AuraAlerts.RebuildOnAuraChange, Regelfelder startsOff und combatOnly
local ENGINE_API, CORE_API = 3, 10
CooldownTimeCore.API = (LevelTimerCore.API or 0) >= CORE_API and ENGINE_API or 0

-- Eingebettete Addons in Reihenfolge des Embed: { { addonName, ns, opts }, ... } (Level Time baut je eines einen Reiter)
CooldownTimeCore.consumers = {}

-- Texte der Engine je Sprache (Locales/*.lua); Embed legt sie als Rückfall unter die Texte des Addons
CooldownTimeCore.locales = {}

local modules = {}  -- { { name, build }, ... } in Definitionsreihenfolge

-- build(addonName, ns) füllt ns; wird bei jedem Embed ausgeführt
function CooldownTimeCore.Define(name, build)
  for _, module in ipairs(modules) do
    assert(module.name ~= name, "cooldown core module defined twice: " .. name)
  end
  modules[#modules + 1] = { name = name, build = build }
end

-- opts = { savedVariables, class (optional), slash = { "/ct", ... }, slashId, tab } (Cooldown Time: Core/Bootstrap.lua)
function CooldownTimeCore.Embed(addonName, ns, opts)
  ns.CT_OPTS = opts
  CooldownTimeCore.consumers[#CooldownTimeCore.consumers + 1] = { addonName = addonName, ns = ns, opts = opts }
  for _, module in ipairs(modules) do
    module.build(addonName, ns)
  end
end

-- Klassen-Addons (z.B. Shaman Time Forever) melden ihre Klasse beim Laden an (nach Embed); andere Addons mit der Engine
-- zeigen für diese Klasse nichts, damit Alarme nicht doppelt erscheinen (Core/ClassSets.lua). Der Besitzer ist der
-- Anzeigename des Addons (ns.DISPLAY_NAME); wer zuerst anmeldet, behält die Klasse.
local claims = {}

function CooldownTimeCore.ClaimClass(class, displayName)
  claims[class] = claims[class] or displayName
end

function CooldownTimeCore.ClassOwner(class)
  return claims[class]
end

-- Einstellungsfenster eines Gastgebers (Level Time oder das eigene Fenster von Cooldown Time): Klassen-Addons hängen ihre
-- Seiten mit dem Addon-Namen im Titel an die Seitenleiste des eigenen Fensters von Cooldown Time ("Shaman Time Forever: Alarme").
-- In Level Time hat jedes Klassen-Addon dagegen einen eigenen Reiter.

-- Addon ist bereit für Seiten im Fenster eines anderen (nicht still gelegt, mit Seiten und Anbindung)
function CooldownTimeCore.Usable(entry)
  local api = entry.ns
  return not rawget(api, "INERT") and api.OptionsPages and api.AttachHost and true or false
end

-- Texte des Addons ergänzen die des Gastgebers (nur fehlende Schlüssel), damit dessen Fenster sie anzeigt
local function mergeTexts(consumer, hostNs)
  for language, own in pairs(hostNs.locales) do
    for _, source in ipairs({ consumer.locales[language] or {}, consumer.engineLocales[language] or {} }) do
      for key, text in pairs(source) do
        if own[key] == nil then own[key] = text end
      end
    end
  end
end

local function sidebarKey(api, key)
  return key .. "_" .. api.CT_OPTS.slashId
end

-- Anbindung eines Addons an den Gastgeber (hostApi: db, Language, OptionsWindow, ShowOptionsPage); ein Klassen-Addon
-- öffnet danach die erste seiner Seiten in der Seitenleiste (sidebar; /stf, Minimap-Knopf)
function CooldownTimeCore.AttachHost(entry, hostApi, sidebar)
  local api = entry.ns
  api.AttachHost(hostApi)
  if sidebar then api.OptionsPages.TAB = sidebarKey(api, api.OptionsPages.FIRST_PAGE) end
end

-- Seiten des Addons in das Fenster base bauen. sidebar (Klassen-Addon in der Seitenleiste von Cooldown Time): keine eigene Seite,
-- Unterseiten mit Addon-Namen (die Schlüssel der Seiten sind in beiden Addons gleich); Abschließen (base.FinishSubPages)
-- übernimmt der Gastgeber nach allen Addons.
function CooldownTimeCore.BuildPages(entry, base, hostNs, sidebar)
  local api = entry.ns
  mergeTexts(api, hostNs)
  local target
  if sidebar then
    target = setmetatable({
      AddPage = function() end,
      FinishSubPages = function() end,
      AddSubPage = function(key)
        local derived = sidebarKey(api, key)
        for _, own in pairs(hostNs.locales) do
          if own[key] then own[derived] = api.DISPLAY_NAME .. ": " .. own[key] end
        end
        base.AddSubPage(derived)
      end,
    }, { __index = base })
  else
    target = setmetatable({ FinishSubPages = function() end }, { __index = base })
  end
  api.OptionsPages.Build(target, true)
end

-- Warnt schon ein Addon mit der Engine vor knappem Bestand dieses Gegenstands (eingeschaltete, verfügbare
-- Regel mit condition "item")? Level Times Reagenzien-Hinweis (Assist/Reagents.lua) schweigt dann für ihn.
function CooldownTimeCore.CoversItem(itemID)
  for _, consumer in ipairs(CooldownTimeCore.consumers) do
    local Rules = consumer.ns.AuraRules
    for _, rule in ipairs(Rules and consumer.ns.db and Rules.ForPlayer() or {}) do
      if rule.condition == "item" and rule.itemID == itemID and Rules.IsEnabled(rule) and Rules.Available(rule) then
        return true
      end
    end
  end
  return false
end
