-- LT-814: jeder Abschnitts-Schalter der Weltrekorde setzt nur sich selbst zurück.
wow.login({ level = 20 })
local O = addon.OptionsWindow
SlashCmdList.LEVELTIMER("config")
addon.Set("optionsAdvanced", true)
addon.db.recordBrackets["1-10"], addon.db.recordBrackets["1-20"] = false, false
addon.ApplySettings()
O.ShowPage("OPTIONS_PAGE_RECORDS")
local shown = {}
for _, mark in ipairs(O.ChangedMarks()) do
  local label = rawget(mark:GetParent(), "label")
  if mark:IsShown() and label and tostring(label._text):find("%d+%-%d+") then table.insert(shown, mark) end
end
expect("nur die geänderten Abschnitte markiert", #shown, 2)
shown[1]._scripts.OnClick(shown[1])
local back = (addon.db.recordBrackets["1-10"] == nil and 1 or 0) + (addon.db.recordBrackets["1-20"] == nil and 1 or 0)
expect("genau einer zurückgesetzt", back, 1)
