-- Zellen und Sortierung der Historie-Tabellen in Classic Era: wie in WoW Forever, dazu die Tabelle Beinahe-Tode.
expect("Beinahe-Tode verfügbar", addon.NearDeath.IsAvailable(), true)
dofile(ADDON_DIR .. "/tests/forever_history_cells_test.lua")
