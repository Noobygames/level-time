-- Zeitabstände der Dungeon-Fenster (Live-Tracker, Lauf-Fenster, Recap, LT-797): schneller = info (blau) mit ▲, langsamer
-- = warning (orange) mit ▼, immer mit Pfeil und Vorzeichen (Farbe nie allein). Grün/Rot bleiben Status (gewonnen,
-- verloren, Tode) und gehören nicht zu Abständen. Der Pfeil ist eine eingefärbte Client-Textur (kein Zeichen, das die
-- Schrift nicht haben muss).
--   RunDelta.Text(seconds)           -- Abstand in Sekunden (negativ = schneller), nil = "-"
--   RunDelta.Decorate(delta, text)   -- eigener Text mit Pfeil und Farbe nach dem Vorzeichen von delta (Tode: +1 = schlechter)
--   RunDelta.ColorName(delta)        -- "info" | "warning" | "muted" (für Balken und Texte)
local _, ns = ...
local Theme = ns.Theme
local Format = ns.Format

local RunDelta = {}
ns.RunDelta = RunDelta

local ARROW_SIZE = 12
local TEXTURE_SIZE = 32  -- Kantenlänge der Pfeil-Textur des Clients
local BYTE = 255
local ARROW_UP, ARROW_DOWN = "Interface\\Buttons\\Arrow-Up-Up", "Interface\\Buttons\\Arrow-Down-Up"

function RunDelta.ColorName(delta)
  if delta < 0 then return "info" end
  if delta > 0 then return "warning" end
  return "muted"
end

-- Pfeil in der Farbe des Themes (|T...:r:g:b|t färbt die Textur)
local function arrow(path, colorName)
  local color = Theme.COLORS[colorName]
  return string.format("|T%s:%d:%d:0:0:%d:%d:0:%d:0:%d:%d:%d:%d|t", path, ARROW_SIZE, ARROW_SIZE, TEXTURE_SIZE, TEXTURE_SIZE,
    TEXTURE_SIZE, TEXTURE_SIZE, math.floor(color[1] * BYTE + 0.5), math.floor(color[2] * BYTE + 0.5),
    math.floor(color[3] * BYTE + 0.5))
end

function RunDelta.Decorate(delta, text)
  local name = RunDelta.ColorName(delta)
  if delta == 0 then return Theme.Hex(name) .. text .. "|r" end
  return arrow(delta < 0 and ARROW_UP or ARROW_DOWN, name) .. " " .. Theme.Hex(name) .. text .. "|r"
end

function RunDelta.Text(seconds)
  if not seconds then return Theme.Hex("muted") .. "-|r" end
  return RunDelta.Decorate(seconds, Format.SignedDuration(seconds))
end
