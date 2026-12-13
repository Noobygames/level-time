-- Optionen, ein Reiter je eingebettetem Aura-Alarm-Addon (CooldownTimeCore.consumers, heute nur Cooldown Time; nach Battle
-- Time): dieselben Seiten wie das eigene Fenster des Addons, gebaut von UI/OptionsPages.lua der Engine (CooldownTime_Core).
-- Diese Addons laden vor Level Time (OptionalDeps), daher stehen sie hier schon bereit; fehlt eines oder ist es veraltet,
-- gibt es keinen Reiter. Einstellungen und Daten bleiben in deren Datenbank, nur die Oberfläche gehört Level Time: /ct und
-- der Minimap-Knopf öffnen den Reiter (AttachHost).
local _, ns = ...
if not CooldownTimeCore then return end

-- Texte des Addons ergänzen die von Level Time (nur fehlende Schlüssel), damit das Fenster sie anzeigt
local function mergeTexts(consumer)
  for language, own in pairs(ns.locales) do
    for _, source in ipairs({ consumer.locales[language] or {}, consumer.engineLocales[language] or {} }) do
      for key, text in pairs(source) do
        if own[key] == nil then own[key] = text end
      end
    end
  end
end

for _, entry in ipairs(CooldownTimeCore.consumers) do
  local api = entry.ns
  local loadable = C_AddOns and C_AddOns.IsAddOnLoadable and C_AddOns.IsAddOnLoadable(entry.addonName)
  if loadable and not rawget(api, "INERT") and api.OptionsPages and api.AttachHost then
    mergeTexts(api)
    api.AttachHost(ns)
    if api.CT_OPTS and api.CT_OPTS.icon then ns.OptionsIcons[api.CT_OPTS.tab] = api.CT_OPTS.icon end  -- Symbol am Reiter
    api.OptionsPages.Build(ns.OptionsCore.builder, true)
    -- Eigener Edit-Modus des Addons (eigene Anzeigen und Einstellungen), nicht der von Level Time
    ns.OptionsCore.tabEditModes[api.OptionsPages.TAB] = function() api.EditMode.Enter() end
  end
end
