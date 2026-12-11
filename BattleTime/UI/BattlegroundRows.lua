-- Zeilen des Hauptfensters im Schlachtfeld (Reiter Schlachtfeld = dritter Reiter, solange man in einem Schlachtfeld ist):
-- ns.BATTLEGROUND_ROWS = { { label, value() -> Text, secretField, sample } } in Anzeigereihenfolge (kompakt zeigt die
-- ersten drei). UI/WindowModel.lua baut daraus die Zeilen, die Layouts zeigen sie.
-- Forever: die Werte der Rangliste (Schaden, Heilung, Todesstöße, Tode, Ehrenhafte Siege) sind während der Partie
-- geheim. Solche Zeilen (secretField) liefern AbbreviateNumbers(Wert) und nichts anderes: nie vergleichen, rechnen,
-- formatieren oder auf nil prüfen. Das Modell merkt sich die Eigenschaft aus der Definition (row.secret), nie aus dem
-- Wert. Ehre kommt aus dem eigenen Zähler (Zuwachs seit Betreten), Marken und Ruf aus Tracking/BattlegroundHistory.lua.
local _, ns = ...
if not ns.HOSTED then return end  -- hängt sich nur in Level Time ein
local Format = ns.Format
local Stats = ns.Stats
local Status = ns.BattlegroundStatus
local History = ns.BattlegroundHistory

local NO_VALUE = Format.NO_VALUE
local SECONDS_PER_HOUR = 3600
local MIN_RATE_SECONDS = 60       -- Ehre/h erst ab einer Minute Spielzeit
local SCORE_REQUEST_SECONDS = 5   -- Rangliste neu anfordern, solange der Reiter offen ist
local SAMPLE_COUNT = 999900       -- "999.9k"

local BattlegroundRows = {}
ns.BattlegroundRows = BattlegroundRows

-- Ob das Fenster gerade die Schlachtfeld-Ansicht zeigt
function BattlegroundRows.IsActive()
  return ns.db ~= nil and ns.db.windowScope == Stats.INSTANCE and Status.IsInBattleground()
end

-- Spielzeit der Partie in Sekunden (Spielstand von Blizzard, sonst seit Betreten)
function BattlegroundRows.Seconds()
  local duration = Status.Duration()
  if duration then return duration end
  local current = History.Current()
  return current and GetTime() - current.enteredAt or nil
end

local function sample() return Format.Number(SAMPLE_COUNT) end

-- Zeile aus der Rangliste: Ergebnis von AbbreviateNumbers, auch wenn der Wert geheim ist
local function score(label, field)
  return {
    label = label, secretField = field, sample = sample,
    value = function()
      local info = Status.OwnScore()
      if type(info) ~= "table" then return NO_VALUE end
      local ok, text = pcall(AbbreviateNumbers, info[field])  -- fehlendes Feld: Strich statt Fehler
      if not ok then return NO_VALUE end
      return text
    end,
  }
end

local function plain(label, value)
  return { label = label, value = value, sample = sample }
end

local function number(value)
  return value and Format.Number(value) or NO_VALUE
end

local function honorRate()
  local current, seconds = History.Current(), BattlegroundRows.Seconds()
  if not (current and current.honor and seconds and seconds >= MIN_RATE_SECONDS) then return NO_VALUE end
  return Format.Number(math.floor(current.honor * SECONDS_PER_HOUR / seconds + 0.5))
end

-- Teamstand "Allianz : Horde" aus den Widgets oben mittig (im Alteractal die Verstärkung), Strich ohne lesbaren Stand
local function teamScore()
  local scores = Status.ShownScores()
  return scores and string.format("%d : %d", scores.Alliance, scores.Horde) or NO_VALUE
end

ns.BATTLEGROUND_ROWS = {
  score("BG_COL_DAMAGE", "damageDone"),
  score("BG_COL_HEALING", "healingDone"),
  plain("ROW_HONOR", function() local current = History.Current(); return number(current and current.honor) end),
  plain("ROW_HONOR_RATE", honorRate),
  score("ROW_BG_KB", "killingBlows"),
  score("BG_COL_DEATHS", "deaths"),
  score("ROW_BG_HK", "honorableKills"),
  plain("HISTORY_BG_MARKS", function() local current = History.Current(); return number(current and current.marks) end),
  plain("ROW_BG_REP", function() local current = History.Current(); return number(current and current.rep) end),
  plain("ROW_BG_SCORE", teamScore),
}

ns.WindowModel.SetExternalView({
  IsActive = BattlegroundRows.IsActive, Seconds = BattlegroundRows.Seconds, rows = ns.BATTLEGROUND_ROWS,
})

ns.RegisterEvent("UPDATE_BATTLEFIELD_SCORE", function()
  if ns.TimerWindow and BattlegroundRows.IsActive() then ns.TimerWindow.MarkDirty() end
end)

ns.Every(SCORE_REQUEST_SECONDS, function()
  if RequestBattlefieldScoreData and BattlegroundRows.IsActive() then RequestBattlefieldScoreData() end
end)
