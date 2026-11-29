-- Level Time Goals (LT-458): ein Schlachtfeld-Ziel, dessen Name kein Text ist (kaputtes geteiltes Paket), wird
-- abgelehnt; ein schon gespeichertes löst beim Sieg keinen Fehler aus und nimmt anderen Zielen den Sieg nicht.
local Goals = streamGoal.Goals

wow.login({ level = 10, zone = "Wald von Elwynn" })
expect("Name als Wahrheitswert abgelehnt", select(1, Goals.Create("bgwin", { battleground = true }, 1)), nil)

local broken = Goals.Create("bgwin", {}, 1)
broken.params.battleground = true  -- Stand aus einer älteren Version
local open = Goals.Create("bgwin", {}, 1)
wow.state.instance = { name = "Arathibecken", type = "pvp" }
wow.state.battlefieldWinner = 1  -- Allianz, wir sind Allianz
wow.fire("UPDATE_BATTLEFIELD_SCORE")
expect("offenes Ziel bekommt den Sieg", open.status, Goals.DONE)
expect("kaputtes Ziel zählt nichts", broken.progress, 0)
