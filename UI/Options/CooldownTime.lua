-- Optionen, ein Reiter je eingebettetem Aura-Alarm-Addon (CooldownTimeCore.consumers, heute nur Cooldown Time; nach Battle
-- Time): dieselben Seiten wie das eigene Fenster des Addons, gebaut von UI/OptionsPages.lua der Engine (CooldownTime_Core).
-- Klassen-Addons (opts.class, z.B. Shaman Time Forever) haben immer einen eigenen Reiter mit ihrem vollen Namen.
-- Diese Addons laden vor Level Time (OptionalDeps), daher stehen sie hier schon bereit; fehlt eines oder ist es veraltet,
-- gibt es keinen Reiter. Einstellungen und Daten bleiben in deren Datenbank, nur die Oberfläche gehört Level Time: /ct und
-- der Minimap-Knopf öffnen den Reiter (AttachHost).
local _, ns = ...
if not CooldownTimeCore then return end

local function usable(entry)
  local loadable = C_AddOns and C_AddOns.IsAddOnLoadable and C_AddOns.IsAddOnLoadable(entry.addonName)
  return loadable and CooldownTimeCore.Usable(entry)
end

local host  -- erstes Addon ohne Klasse (Cooldown Time): trägt die Seitenleiste
for _, entry in ipairs(CooldownTimeCore.consumers) do
  if not host and not entry.opts.class and usable(entry) then host = entry end
end

-- BuildPages lässt die Unterseiten offen (FinishSubPages ist dort leer); hier abschließen, sonst hängen die Unterseiten der
-- nächsten Seite (Komfort) noch an diesem Reiter
local function attach(entry, base)
  CooldownTimeCore.AttachHost(entry, ns)
  CooldownTimeCore.BuildPages(entry, base, ns)
  base.FinishSubPages()
end

if host then
  local base = ns.OptionsCore.builder
  if host.ns.CT_OPTS.icon then ns.OptionsIcons[host.ns.CT_OPTS.tab] = host.ns.CT_OPTS.icon end  -- Symbol am Reiter
  attach(host, base)
  -- Eigener Edit-Modus des Addons (eigene Anzeigen und Einstellungen), nicht der von Level Time
  ns.OptionsCore.tabEditModes[host.ns.OptionsPages.TAB] = function() host.ns.EditMode.Enter() end
end

-- Alle übrigen Addons (auch Klassen-Addons): je ein eigener Reiter
for _, entry in ipairs(CooldownTimeCore.consumers) do
  local api = entry.ns
  if entry ~= host and usable(entry) then
    if api.CT_OPTS.icon then ns.OptionsIcons[api.CT_OPTS.tab] = api.CT_OPTS.icon end  -- Symbol am Reiter
    attach(entry, ns.OptionsCore.builder)
    ns.OptionsCore.tabEditModes[api.OptionsPages.TAB] = function() api.EditMode.Enter() end
  end
end
