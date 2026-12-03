-- LT-569: Dungeon-Run-Fenster nach DESIGN.md (groß 1000x680)
wow.login({ level = 20, xp = 0, xpMax = 10000 })
addon.InstanceRunWindow.Show()
local panel = _G[addon.GlobalName("DungeonRuns")]
expect("Fensterbreite", panel:GetWidth(), 1000)
expect("Fensterhöhe", panel:GetHeight(), 680)
