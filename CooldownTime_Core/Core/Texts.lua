-- Texte mit Addon-Namen oder Chat-Befehl tragen %s (Locales); hier einmal je Addon gefüllt aus ns.CT_OPTS und
-- ns.DISPLAY_NAME. Ein Schlüssel nimmt nur eine Art: Name oder Befehl, an jeder %s-Stelle.
-- Die Texte der Engine (CooldownTimeCore.locales) liegen als Rückfall unter den Texten des Addons: dessen Sprachdatei
-- weist ns.locales[Sprache] zu, __newindex hängt den Rückfall an und füllt die eigenen %s (den Reiter-Namen).
CooldownTimeCore.Define("Core/Texts", function(_, ns)

-- Die Anzeige-Namen im Edit-Modus tragen keinen Addon-Namen mehr: jedes Addon hat einen eigenen Edit-Modus, dessen
-- Titel das Addon nennt (lange Namen sprengten die kleinen Rahmen).
local NAME_TEXTS = { ns.CT_OPTS.tab }
local SLASH_TEXTS = { "CT_HELP", "CT_MINIMAP_HIDDEN", "CT_PREVIEW_TIP" }

-- Füllt die eigenen Einträge der Tabelle (rawget: ein Rückfall-Eintrag gehört der Engine-Kopie)
local function fill(strings, keys, value)
  for _, key in ipairs(keys) do
    local text = rawget(strings, key)
    if text then strings[key] = (text:gsub("%%s", function() return value end)) end
  end
end

ns.PREVIEW_KEY = "CT_PREVIEW_" .. ns.CT_OPTS.slashId

-- Kopie je Addon, weil Name und Befehl je Addon anders sind
local fallback = {}
for language, source in pairs(CooldownTimeCore.locales) do
  local copy = {}
  for key, text in pairs(source) do copy[key] = text end
  fill(copy, NAME_TEXTS, ns.DISPLAY_NAME)
  fill(copy, SLASH_TEXTS, ns.CT_OPTS.slash[1])
  -- Test-Knopf unter eigenem Schlüssel: Level Time teilt eine Texttabelle für alle Reiter, sein Tooltip nennt den Befehl
  copy[ns.PREVIEW_KEY] = copy.CT_PREVIEW
  copy[ns.PREVIEW_KEY .. "_TIP"] = copy.CT_PREVIEW_TIP
  fallback[language] = copy
end
ns.engineLocales = fallback  -- gefüllte Engine-Texte, für Level Time (UI/Options/CooldownTime.lua)

setmetatable(ns.locales, { __newindex = function(locales, language, strings)
  fill(strings, NAME_TEXTS, ns.DISPLAY_NAME)
  fill(strings, SLASH_TEXTS, ns.CT_OPTS.slash[1])
  setmetatable(strings, { __index = fallback[language] })
  rawset(locales, language, strings)
end })
end)
