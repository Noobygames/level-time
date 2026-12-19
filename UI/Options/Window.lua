-- Optionen: Fußknöpfe auf allen Reitern, Fertigstellen des Fensters und die Öffnen-Funktionen.
local _, ns = ...
local O = ns.OptionsCore
local builder, addFooterButton = O.builder, O.addFooterButton

-- Fußleiste auf allen Reitern: nur noch Layout und Zusammenfassung. Historie öffnet der Minimap-Knopf, eine neue Session
-- startet Shift+Rechtsklick auf das Hauptfenster (mit Rückfrage) oder /lt newsession.
-- Edit-Modus: verschieben, skalieren und zurücksetzen aller Anzeigen (Lib/EditMode.lua); der Primärknopf des Fensters
-- Auf dem Reiter eines eingebetteten Addons (O.tabEditModes, UI/Options/CooldownTime.lua) dessen eigener Edit-Modus
O.editModeButton = addFooterButton("EDIT_MODE", function()
  builder.panel:Hide()  -- Platz für die Anzeigen
  local enterTabEditMode = O.tabEditModes[(builder.CurrentPage())]
  if enterTabEditMode then enterTabEditMode() else ns.EditMode.Enter() end
end)
O.editModeButton:SetPrimary(true)
-- Die Zusammenfassung hat sonst nur /lt recap als Weg (und die Auto-Anzeige bei Tod und Maximalstufe)
-- gehört zu Level Time: nicht auf den Reitern eingebetteter Addons (Cooldown Time, Battle Time)
local function isLevelTimerTab(tabKey)
  return O.tabEditModes[tabKey] == nil and tabKey ~= "OPTIONS_TAB_BATTLETIME"
end
addFooterButton("RECAP_TITLE", function() ns.ToggleRecap() end, isLevelTimerTab)

builder.Finish()
ns.RegisterApply(builder.RefreshIfShown)
ns.OptionsWindow = builder  -- Seiten, Suche und Hervorhebung (Tests)

-- Einstellungen auf einem Reiter oder einer Unterseite öffnen (Locale-Key wie bei addPage/addSubPage), z.B. aus dem
-- Menü des Edit-Modus; ohne Key bleibt die zuletzt gezeigte Seite
function ns.ShowOptionsPage(pageKey)
  if not ns.db then return end
  builder.Refresh(ns.db)
  builder.panel:Show()
  if pageKey then builder.ShowPage(pageKey) end
end

-- Rechtsklick auf eine Anzeige (Lib/Frames.lua): ihre Seite öffnen; ist genau sie schon offen, schließen
function ns.ToggleOptionsPage(pageKey)
  if not ns.db then return end
  local tab, sub = builder.CurrentPage()
  if builder.panel:IsShown() and (sub or tab) == pageKey then
    builder.panel:Hide()
  else
    ns.ShowOptionsPage(pageKey)
  end
end

function ns.ToggleOptions()
  if not ns.db then return end
  local panel = builder.panel
  if panel:IsShown() then
    panel:Hide()
  else
    builder.Refresh(ns.db)
    panel:Show()
  end
end

