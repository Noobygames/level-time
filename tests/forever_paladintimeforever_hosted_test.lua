-- Paladin Time Forever mit Level Time: eigener Reiter in dessen Einstellungen, keine fehlenden Texte.
local LT = addon.L
local missing = {}
local index = getmetatable(LT).__index
getmetatable(LT).__index = function(t, key)
  local text = index(t, key)
  if text == key then missing[#missing + 1] = key end
  return text
end
wow.login({ class = "PALADIN" })
wow.advance(1)
wow.update(1)
local pages = 0
for _, entry in ipairs(addon.OptionsWindow.PageKeys()) do
  if entry.tab == "OPTIONS_TAB_PALADINTIMEFOREVER" then pages = pages + 1 end
end
expectTrue("eigener Reiter mit Seiten", pages >= 4)
expect("Reiter heißt wie das Addon", LT.OPTIONS_TAB_PALADINTIMEFOREVER, "Paladin Time Forever")
SlashCmdList.PALADINTIMEFOREVER("")
expect("fehlende Texte", table.concat(missing, ","), "")
expect("keine Fehler", #wow.errors, 0)
