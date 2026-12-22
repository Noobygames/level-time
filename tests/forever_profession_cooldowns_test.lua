-- LT-577: Hinweis, sobald ein Berufs-Cooldown wieder frei ist (Transmutation, Salzstreuer)
local L = addon.L
local PC = addon.ProfessionCooldowns
local DAY = 86400
local ARCANITE, SALT_SHAKER = 17187, 15846

wow.state.knownSpells = { [ARCANITE] = true }
wow.state.itemCounts = { [SALT_SHAKER] = 1 }
wow.login()
local readyAt = addon.character.professionCooldowns

local function printed(text)
  for _, line in ipairs(wow.printed) do
    if line:find(text, 1, true) then return true end
  end
  return false
end
local transmuteReady = string.format(L.PROF_CD_READY, L.PROF_CD_TRANSMUTE)
local saltReady = string.format(L.PROF_CD_READY, L.PROF_CD_SALT_SHAKER)

expect("nie gelaufen: nichts gemerkt", readyAt.transmute, nil)
expectTrue("nie gelaufen: kein Hinweis", not printed(transmuteReady))

-- Transmutation benutzt: Bereit-Zeit gemerkt
wow.state.spellCooldowns = { [ARCANITE] = { wow.state.now, DAY } }
wow.state.itemCooldowns = { [SALT_SHAKER] = { wow.state.now, 3 * DAY } }
PC.Check()
expect("Bereit-Zeit gemerkt", readyAt.transmute, time() + DAY)
expect("Salzstreuer gemerkt", readyAt.saltShaker, time() + 3 * DAY)

-- Geheimer Wert (Forever im Kampf): nichts ändern
local secretBefore = readyAt.transmute
wow.state.spellCooldowns = { [ARCANITE] = { wow.SECRET, DAY } }
PC.Check()
expect("geheim: unverändert", readyAt.transmute, secretBefore)

-- Client meldet zu früh "frei" (Daten beim Login noch nicht da): kein Hinweis
wow.state.spellCooldowns = {}
PC.Check()
expectTrue("zu früh frei: kein Hinweis", not printed(transmuteReady))
expect("zu früh frei: Zeit bleibt", readyAt.transmute, secretBefore)

-- Cooldown offline abgelaufen: Hinweis beim Login, einmal
wow.advance(DAY)
wow.login()
expectTrue("Hinweis Transmutation", printed(transmuteReady))
expect("Hinweis nur einmal: vergessen", addon.character.professionCooldowns.transmute, nil)
expectTrue("Salzstreuer noch nicht", not printed(saltReady))

-- Salzstreuer läuft ab, während man online ist
wow.advance(2 * DAY)
wow.state.itemCooldowns = {}
PC.Check()
expectTrue("Hinweis Salzstreuer", printed(saltReady))

-- Ohne Einstellung keine Prüfung
addon.Set("remindProfessionCooldowns", false)
wow.state.spellCooldowns = { [ARCANITE] = { wow.state.now, DAY } }
wow.advance(60)
wow.update(31)
expect("ausgeschaltet: nichts gemerkt", addon.character.professionCooldowns.transmute, nil)

-- LT-817: nach einem PC-Neustart liegt der Start eines laufenden Cooldowns um 2^32/1000 s zu hoch
addon.Set("remindProfessionCooldowns", true)
wow.state.itemCooldowns = {}
addon.character.professionCooldowns.transmute = nil
wow.state.spellCooldowns = { [ARCANITE] = { wow.state.now - 30000 + 2 ^ 32 / 1000, DAY } }
PC.Check()
expectNear("Bereit-Zeit trotz Überlauf", addon.character.professionCooldowns.transmute, time() + DAY - 30000, 2)
-- unerklärlicher Wert: Gemerktes bleibt
local kept = addon.character.professionCooldowns.transmute
wow.state.spellCooldowns = { [ARCANITE] = { wow.state.now + 10 * DAY, DAY } }
PC.Check()
expect("unplausibel: unverändert", addon.character.professionCooldowns.transmute, kept)
