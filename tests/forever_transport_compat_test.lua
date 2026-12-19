-- Schiffs- und Zeppelinzeiten anderer Addons (FojjiCore Dungeon Journal): aus, solange Level Time sie zeigt; zurück,
-- wenn Level Time sie nicht mehr zeigt; eine eigene Wahl des Spielers bleibt.
local changes = {}
FojjiCoreNS = { DJ = { opt = { ferryTimes = true } } }
function FojjiCoreNS.DJ:SetOption(key, value)
  self.opt[key] = value
  table.insert(changes, key .. "=" .. tostring(value))
end
local journal = FojjiCoreNS.DJ

wow.login()
wow.runTimers()
expect("Zeiten aus (Standard): Fojji unberührt", journal.opt.ferryTimes, true)
addon.Set("transportTimers", true)
expect("Zeiten an: Fojjis Schiffszeiten aus", journal.opt.ferryTimes, false)
expect("über dessen SetOption", table.concat(changes, ","), "ferryTimes=false")
expect("gemerkt", addon.db.transportOtherHidden, true)

addon.Set("transportTimers", false)
expect("Zeiten aus: Fojjis Schiffszeiten zurück", journal.opt.ferryTimes, true)
expect("Merker gelöscht", addon.db.transportOtherHidden, false)

addon.Set("transportTimers", true)
expect("wieder an: wieder aus", journal.opt.ferryTimes, false)
-- Spieler schaltet sie bei Fojji selbst wieder ein: bleibt an
journal.opt.ferryTimes = true
addon.ApplySettings()
expect("eigene Wahl bei Fojji bleibt", journal.opt.ferryTimes, true)
addon.Set("transportTimers", false)
expect("nichts zurückzustellen", journal.opt.ferryTimes, true)
expect("keine Fehler", #wow.errors, 0)
FojjiCoreNS = nil
