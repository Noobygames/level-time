-- Basis für Level-Time-Addons: jedes Modul in diesem Ordner meldet sich mit LevelTimerCore.Define an und wird
-- erst von LevelTimerCore.Embed gebaut, einmal je Addon und gebunden an dessen eigenen Namespace (eigene Datenbank,
-- Texte, Event-Rahmen, Standardwerte). Ein Addon ruft Embed als erste Datei seiner .toc auf.
LevelTimerCore = {}

-- Schnittstellenstand der Basis: ein Addon verlangt mindestens diese Zahl (Bootstrap), damit eine veraltete Basis
-- neben einem neueren Addon eine lesbare Meldung statt Lua-Fehlern liefert. Bei jeder Erweiterung der Module erhöhen.
LevelTimerCore.API = 9  -- 9: gemeinsame Abstände (Widgets.WINDOW_PAD_X, ROW_LIST, ...), OptionsBuilder.WIDTH_FILL

local modules = {}  -- { { name, build }, ... } in Definitionsreihenfolge

-- build(addonName, ns) füllt ns; wird bei jedem Embed ausgeführt
function LevelTimerCore.Define(name, build)
  for _, module in ipairs(modules) do
    assert(module.name ~= name, "core module defined twice: " .. name)
  end
  modules[#modules + 1] = { name = name, build = build }
end

-- identity = { displayName = "Level Time", addonId = "LevelTimer" }
function LevelTimerCore.Embed(addonName, ns, identity)
  -- Name, den Spieler sehen (Addon-Liste, Fenster, Chat). Technische Namen (Ordner, .toc, SavedVariables,
  -- Frame-Namen, Slash-Befehl) bleiben die Addon-Id, sonst gingen Daten verloren.
  ns.DISPLAY_NAME = identity.displayName

  -- Technische Addon-Id: Grundlage aller globalen Namen (Rahmen, StaticPopup-Schlüssel, LDB-Objekt, Addon-Nachrichten).
  -- Fest statt addonName, damit ein umbenannter Ordner keine gespeicherten Positionen oder Namen ändert.
  ns.ADDON_ID = identity.addonId
  local popupPrefix = ns.ADDON_ID:upper() .. "_"

  -- Globaler Rahmenname: addonId .. suffix (z.B. GlobalName("Alert") = "LevelTimerAlert")
  function ns.GlobalName(suffix)
    return ns.ADDON_ID .. suffix
  end

  -- Schlüssel in StaticPopupDialogs: "LEVELTIMER_" .. suffix
  function ns.PopupKey(suffix)
    return popupPrefix .. suffix
  end

  for _, module in ipairs(modules) do
    module.build(addonName, ns)
  end

  ns.SetChatName(identity.displayName)
end
