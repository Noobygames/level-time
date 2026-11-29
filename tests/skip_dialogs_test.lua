-- Rückfragen abkürzen: Bestätigungswort beim Löschen vorausgefüllt, Filme ohne Rückfrage beenden
wow.login({ level = 20 })

local function showDelete(which)
  StaticPopup1.which = which
  StaticPopup1:Show()
  StaticPopup1EditBox:SetText("")
  wow.fire("DELETE_ITEM_CONFIRM", "Mondsichelstab", 3, 1)
end

showDelete("DELETE_GOOD_ITEM")
expect("aus: Feld leer", StaticPopup1EditBox:GetText(), "")
addon.Set("easyDelete", true)
showDelete("DELETE_GOOD_ITEM")
expect("Wort vorausgefüllt", StaticPopup1EditBox:GetText(), DELETE_ITEM_CONFIRM_STRING)
-- LT-506: der Dialog erscheint erst nach unserem Handler (Blizzards Handler läuft später): einen Frame danach gefüllt
StaticPopup1:Hide()
StaticPopup1EditBox:SetText("")
wow.fire("DELETE_ITEM_CONFIRM", "Mondsichelstab", 3, 1)
StaticPopup1.which = "DELETE_GOOD_ITEM"
StaticPopup1:Show()
wow.runTimers()
expect("später Dialog: Wort vorausgefüllt", StaticPopup1EditBox:GetText(), DELETE_ITEM_CONFIRM_STRING)
showDelete("DELETE_ITEM")
wow.runTimers()
expect("einfacher Dialog ohne Feld: nichts", StaticPopup1EditBox:GetText(), "")
StaticPopup1:Hide()

local function pressKey(key)
  CinematicFrame._scripts.OnKeyUp(CinematicFrame, key)
end
pressKey("ESCAPE")
expect("aus: keine Bestätigung", rawget(CinematicFrameCloseDialogConfirmButton, "_clicks"), nil)
addon.Set("fasterMovieSkip", true)
pressKey("ESCAPE")
expect("Esc bestätigt", rawget(CinematicFrameCloseDialogConfirmButton, "_clicks"), 1)
pressKey("W")
expect("andere Taste: nichts", rawget(CinematicFrameCloseDialogConfirmButton, "_clicks"), 1)
expect("keine Fehler", #wow.errors, 0)
