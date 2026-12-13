-- Eigenes Einstellungsfenster von Cooldown Time (nur ohne Level Time): Fenster, Öffnen-Funktionen und Anbindung an Level Time.
-- Die Seiten stehen in UI/OptionsPages.lua und sind dieselben wie im Reiter "Cooldown Time" von Level Time. Mit Level Time
-- (ns.hostApi, gesetzt von dessen UI/Options/CooldownTime.lua beim Laden) öffnen /ct und der Minimap-Knopf diesen Reiter;
-- Einstellungen und Daten bleiben in CooldownTimeDB, nur die Oberfläche gehört Level Time.
CooldownTimeCore.Define("UI/Options", function(_, ns)
local L = ns.L

local builder

local function build()
  builder = ns.OptionsBuilder.New({
    name = ns.GlobalName("Options"),
    alpha = 1,  -- Einstellungsfenster deckend (DESIGN.md)
    title = function() return ns.DISPLAY_NAME .. " - " .. L.SETTINGS end,
    hideSingleTab = true,
  })
  ns.OptionsPages.Build(builder, false)
  builder.Finish()
  ns.OptionsWindow = builder  -- Seiten, Suche und Hervorhebung (Tests)
end

ns.RegisterApply(function(db)
  if builder then builder.RefreshIfShown(db) end
end)

-- Level Time ruft das beim Laden seiner Optionen auf: ab dann gilt dessen Fenster, Sprache und Minimap-Voreinstellung
function ns.AttachHost(api)
  ns.hostApi = api
  ns.Language = function() return api.Language() end
end

function ns.ShowOptionsPage()
  if not ns.db then return end
  if ns.hostApi then return ns.hostApi.ShowOptionsPage(ns.OptionsPages.TAB) end
  if not builder then build() end
  builder.Refresh(ns.db)
  builder.panel:Show()
end

function ns.ToggleOptions()
  if not ns.db then return end
  if ns.hostApi then
    local window = ns.hostApi.OptionsWindow
    if window.panel:IsShown() and window.CurrentPage() == ns.OptionsPages.TAB then
      window.panel:Hide()
      return
    end
  elseif builder and builder.panel:IsShown() then
    builder.panel:Hide()
    return
  end
  ns.ShowOptionsPage()
end
end)
