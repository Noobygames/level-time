-- Lua-Fehler ins Debug-Log (LT-808, automatisch statt "kein Lua-Fehler" von Hand prüfen): jede Fehlermeldung einmal je
-- Sitzung (höchstens MAX_ERRORS verschiedene) mit gekürztem Stack und ob sie eines unserer Addons nennt (ours).
-- Quelle: mit BugGrabber dessen Ereignis BugGrabber.BugGrabbed (BugGrabber sperrt seterrorhandler danach), sonst wird der
-- Fehler-Handler des Clients beim Login umhüllt (der alte Handler läuft weiter, Fehlerfenster bleiben wie gewohnt).
-- "script ran too long" kommt als normale Fehlermeldung und landet damit auch hier.
local _, X = ...
local ns = X.LT
if not ns then return end
local DebugLog = X.DebugLog

local MAX_ERRORS = 50
local MESSAGE_CHARS = 300
local STACK_CHARS = 600
local OWN_ADDONS = { "LevelTimer", "CooldownTime", "ShamanTime", "BattleTime", "StreamGoal" }

local seen, count = {}, 0

local function mentionsOurs(text)
  for _, name in ipairs(OWN_ADDONS) do
    if text:find(name, 1, true) then return true end
  end
  return false
end

-- Fehler schreiben; message/stack dürfen nil sein
local function record(message, stack, source)
  if not DebugLog.IsEnabled() or count >= MAX_ERRORS then return end
  message = tostring(message or "?"):sub(1, MESSAGE_CHARS)
  if seen[message] then return end
  seen[message], count = true, count + 1
  -- ohne Zeilen dieser Datei (umhüllter Handler); "ours" nach Meldung und Fehlerstelle (erste Stack-Zeile), nicht nach
  -- tieferen Aufrufern: sonst zählt jeder Fehler aus einem Hook, den eines unserer Addons auslöst, als unserer
  if type(stack) == "string" then
    stack = stack:gsub("[^\n]*ErrorProbe%.lua[^\n]*\n?", ""):sub(1, STACK_CHARS)
  else
    stack = nil
  end
  local site = stack and stack:match("^[^\n]*") or ""
  DebugLog.Write({ area = "error", event = "lua.error", extra = { message = message, stack = stack, source = source,
    ours = mentionsOurs(message .. " " .. site) } })
end

local hooked = false
ns.OnLogin(function()
  if hooked then return end
  hooked = true
  local grabber = _G.BugGrabber
  if type(grabber) == "table" and EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("BugGrabber.BugGrabbed", function(_, tableID)
      local entry = grabber.GetErrorByID and grabber:GetErrorByID(tableID)
      if type(entry) == "table" then record(entry.message, entry.stack, "buggrabber") end
    end, X)
    return
  end
  local previous = geterrorhandler()
  seterrorhandler(function(message, ...)
    pcall(record, message, debugstack and debugstack(2, 12, 0), "handler")
    return previous(message, ...)
  end)
end)

-- Für Tests: Zähler dieser Sitzung zurücksetzen
function X.ResetErrorProbe()
  seen, count = {}, 0
end
