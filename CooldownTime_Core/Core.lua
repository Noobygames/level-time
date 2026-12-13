-- Engine für Aura-Alarm-Addons (Cooldown Time und weitere): jedes Modul in diesem Ordner meldet sich mit
-- CooldownTimeCore.Define an und wird erst von CooldownTimeCore.Embed gebaut, einmal je Addon und gebunden an dessen
-- eigenen Namespace (eigene Datenbank, Befehle, Texte). Ein Addon ruft Embed in seiner Bootstrap-Datei auf, nach
-- LevelTimerCore.Embed; danach registriert es seine Klassendaten (ns.ClassSets.Register). Gleiches Muster wie LevelTimer_Core/Core.lua.
CooldownTimeCore = {}

-- Schnittstellenstand der Engine: ein Addon verlangt mindestens diese Zahl (Bootstrap), damit eine veraltete Engine
-- neben einem neueren Addon eine lesbare Meldung statt Lua-Fehlern liefert. Bei jeder Erweiterung der Module erhöhen.
CooldownTimeCore.API = 2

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
