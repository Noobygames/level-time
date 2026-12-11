-- Optionen, Reiter Cooldown Time (nach Battle Time): dieselben Seiten wie das eigene Fenster des Addons Cooldown Time, gebaut
-- von dessen UI/OptionsPages.lua. Cooldown Time lädt vor Level Time (OptionalDeps), daher steht es hier schon bereit; fehlt
-- es oder ist es veraltet, gibt es keinen Reiter. Einstellungen und Daten bleiben in CooldownTimeDB, nur die Oberfläche
-- gehört Level Time: /ct und der Minimap-Knopf von Cooldown Time öffnen diesen Reiter (AttachHost).
local _, ns = ...
local loadable = C_AddOns and C_AddOns.IsAddOnLoadable and C_AddOns.IsAddOnLoadable("CooldownTime")
local api = loadable and CooldownTimeAPI
if not api or rawget(api, "INERT") or not api.OptionsPages or not api.AttachHost then return end

-- Texte von Cooldown Time ergänzen die von Level Time (nur fehlende Schlüssel), damit das Fenster sie anzeigt
for language, strings in pairs(api.locales) do
  local own = ns.locales[language]
  if own then
    for key, text in pairs(strings) do
      if own[key] == nil then own[key] = text end
    end
  end
end

api.AttachHost(ns)
api.OptionsPages.Build(ns.OptionsCore.builder, true)
