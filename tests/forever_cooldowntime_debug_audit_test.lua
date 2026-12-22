-- Prüfungen zu den Audit-Fehlerbehebungen (Debug/ChecksAudit.lua): sie laufen von selbst und liefern Daten.
local function result(name)
  local found
  for _, line in ipairs(LevelTimerDebugLog.lines) do
    if line:find('"name":"' .. name .. '"', 1, true) then found = line end
  end
  expectTrue("Prüfung " .. name .. " geschrieben", found ~= nil)
  expect("Prüfung " .. name .. " ohne Fehler", found and found:match('"error":"([^"]*)"'), nil)
  return found or ""
end
local function has(name, text) expectTrue(name .. ": " .. text, result(name):find(text, 1, true) ~= nil) end

wow.state.knownSpells = { [18560] = true }
wow.state.spellCooldowns = { [18560] = { 100, 3600 } }
C_SkillInfo = { GetNumSkillLines = function() return 1 end,
  GetSkillLineInfo = function() return { name = "Swords", isHeader = false, rank = 42 } end }
UnitIsMercenary = function() return true end
wow.login()
-- Rend-Stand über den echten Weg: Logout in der Schwarzfelsspitze, Login liest ihn vor dem Verbrauch durch Level Time
wow.state.instance = { name = "Schwarzfelsspitze", type = "party", difficulty = 1, mapID = 229 }
wow.fire("PLAYER_ENTERING_WORLD")
wow.fire("CHAT_MSG_MONSTER_YELL", "a", "Lord Victor Nefarius")
wow.logout()
wow.advance(30)
wow.login()
wow.fire("PLAYER_ENTERING_WORLD", false, true)
wow.state.instance = nil
wow.advance(10)
wow.runTimers()
has("LT818.skills.list", '"rank":42')
has("LT813.spellbook.coldLogin", '"later"')
has("LT813.spellbook.coldLogin", '"presets"')
has("LT817.profession.wrap", '"mooncloth":{"duration":"3600","id":18560,"start":"100"}')
has("LT816.rend.logout", '"ageSeconds":30')
has("LT816.rend.logout", '"wasRunning":true')
TakeTaxiNode(1)
TaxiRequestEarlyLanding()
wow.fire("PLAYER_CONTROL_GAINED")
has("LT817.flight.earlyLanding", '"calls":1,"exists":true')
expectTrue("Landung im Log", table.concat(LevelTimerDebugLog.lines):find('"event":"LT817.flight.earlyLanding"', 1, true) ~= nil)

wow.state.inbox = { { sender = "Fremder Mann-Realm" } }
wow.fire("MAIL_INBOX_UPDATE")
has("LT815.mail.senderFormat", '"hyphen":true,"own":false,"space":true')
wow.advance(600)
wow.state.inbox = { { sender = addon.characterKey:upper() } }
wow.fire("MAIL_INBOX_UPDATE")
has("LT815.mail.senderFormat", '"own":"name"')
expect("kein fremder Name im Log", result("LT815.mail.senderFormat"):find("Fremder", 1, true), nil)

wow.state.instance = { name = "Deadmines", type = "party", difficulty = 0, mapID = 36 }
wow.fire("PLAYER_ENTERING_WORLD")
wow.state.instance.difficulty = 1
wow.runTimers()
has("LT815.instance.difficultyOnEntry", '"difficultyID":"0"')
has("LT815.instance.difficultyOnEntry", '"after":5,"difficultyID":"1"')

SlashCmdList.LEVELTIMER("debug check")
wow.runTimers()
has("LT812.bg.mercenary", '"mercenary":"true"')
expect("keine Lua-Fehler", #wow.errors, 0)
