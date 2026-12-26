-- Level Time Goals: alle Texte landen in den Sprachtabellen von Level Time (die gemeinsamen Bausteine lesen sie dort).
-- Vollständigkeit und Platzhalter prüft locales_test.lua.
for _, language in ipairs(addon.languages) do
  local strings = streamGoal.locales[language.code]
  expectTrue("Texte für " .. language.code, strings ~= nil and next(strings) ~= nil)
  for key, text in pairs(strings or {}) do
    expect(language.code .. " in Level Time eingehängt " .. key, addon.locales[language.code][key], text)
  end
end
