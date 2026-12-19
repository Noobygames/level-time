-- Eigenes Einstellungsfenster von Cooldown Time (nur ohne Level Time; mit Klassen-Addons dazu deren Seiten): Fenster,
-- Öffnen-Funktionen und Anbindung an Level Time.
-- Die Seiten stehen in UI/OptionsPages.lua und sind dieselben wie im Reiter "Cooldown Time" von Level Time. Mit Level Time
-- (ns.hostApi, gesetzt von dessen UI/Options/CooldownTime.lua beim Laden) öffnen /ct und der Minimap-Knopf diesen Reiter;
-- Einstellungen und Daten bleiben in CooldownTimeDB, nur die Oberfläche gehört Level Time.
CooldownTimeCore.Define("UI/Options", function(_, ns)
local L = ns.L

local builder

-- Klassen-Addons (Shaman Time Forever), deren Seiten in die Seitenleiste dieses Fensters kommen: nur im eigenen Fenster
-- von Cooldown Time, nicht mit Level Time als Gastgeber und nicht im Fenster eines Klassen-Addons
local function classEntries()
  local list = {}
  if ns.hostApi or ns.CT_OPTS.class then return list end
  for _, entry in ipairs(CooldownTimeCore.consumers) do
    if entry.opts.class and CooldownTimeCore.Usable(entry) then list[#list + 1] = entry end
  end
  return list
end

local function build()
  builder = ns.OptionsBuilder.New({
    name = ns.GlobalName("Options"),
    alpha = 1,  -- Einstellungsfenster deckend (DESIGN.md)
    title = function() return ns.DISPLAY_NAME .. " - " .. L.SETTINGS end,
    hideSingleTab = true,
  })
  local classes = classEntries()
  if #classes == 0 then
    ns.OptionsPages.Build(builder, false)
  else  -- ein Reiter mit Seitenleiste: eigene Seiten, dann die der Klassen-Addons
    local self = { ns = ns, opts = ns.CT_OPTS }
    CooldownTimeCore.BuildPages(self, builder, ns)
    for _, entry in ipairs(classes) do CooldownTimeCore.BuildPages(entry, builder, ns, true) end
    builder.FinishSubPages()
  end
  builder.Finish()
  ns.OptionsWindow = builder  -- Seiten, Suche und Hervorhebung (Tests)
end

-- Eigenes Fenster oder, mit Level Time als Gastgeber, dessen Fenster (sonst zeigen Auswahlfelder nach einer Änderung den
-- alten Wert: Level Times eigenes Apply läuft bei Einstellungen dieses Addons nicht)
ns.RegisterApply(function(db)
  if builder then return builder.RefreshIfShown(db) end
  local host = ns.hostApi
  local hostBuilder = host and host.OptionsCore and host.OptionsCore.builder
  if hostBuilder and host.db then hostBuilder.RefreshIfShown(host.db) end
end)

-- Level Time ruft das beim Laden seiner Optionen auf: ab dann gilt dessen Fenster, Sprache und Minimap-Voreinstellung
function ns.AttachHost(api)
  ns.hostApi = api
  ns.Language = function() return api.Language() end
end

-- pageKey: Seite eines Klassen-Addons in der Seitenleiste (ShowOptionsPage des Gastgebers, siehe unten)
function ns.ShowOptionsPage(pageKey)
  if not ns.db then return end
  if ns.hostApi then return ns.hostApi.ShowOptionsPage(ns.OptionsPages.TAB) end
  if not builder then build() end
  builder.Refresh(ns.db)
  builder.panel:Show()
  if pageKey then builder.ShowPage(pageKey) end
end

-- Gastgeber für Klassen-Addons ab dem Login (vor dem Bauen, damit ihr /stf schon dieses Fenster öffnet); Fenster und
-- Datenbank liefert er erst auf Zugriff
local classHost = setmetatable({
  Language = function() return ns.Language() end,
  ShowOptionsPage = function(pageKey) ns.ShowOptionsPage(pageKey) end,
}, { __index = function(_, key)
  if key == "db" then return ns.db end
  if key == "OptionsWindow" then
    if not builder then build() end
    return builder
  end
end })

ns.OnLogin(function()
  for _, entry in ipairs(classEntries()) do CooldownTimeCore.AttachHost(entry, classHost, true) end
end)

function ns.ToggleOptions()
  if not ns.db then return end
  if ns.hostApi then
    local window = ns.hostApi.OptionsWindow
    local tab, sub = window.CurrentPage()  -- Klassen-Addons liegen als Unterseite im Reiter Cooldown Time
    if window.panel:IsShown() and (tab == ns.OptionsPages.TAB or sub == ns.OptionsPages.TAB) then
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
