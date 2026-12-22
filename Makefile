INSTALLER := tools/installer
ADDONTEST := tools/addontest
ARTWORK   := tools/artwork
RECORDS   := tools/records
FLIGHTS   := tools/flights
LOCALE    := tools/locale
EXTRACTOR := tools/extractor
MECHANICS := tools/mechanics
VERSION   := $(shell git describe --tags --always --dirty 2>/dev/null || echo dev)
RUN       := go -C $(INSTALLER) run . -src "$(CURDIR)" -version "$(VERSION)"

# Zusätzliche Flags, z.B. make install ARGS="-flavors retail -wow 'D:/Games/World of Warcraft'"
ARGS ?=

.PHONY: sprites-check install update dry-run debuglog checkresults predictions extract extract-check package artwork records flights locale mechanics test test-addon test-fast test-installer test-artwork test-records test-flights test-locale test-extractor test-mechanics test-site vet lint gridlint api-docs

# Interaktiver Wizard: Flavors wählen, Plan ansehen, bestätigen
install:
	$(RUN) $(ARGS)

# Ohne Rückfragen alle bereits installierten Flavors aktualisieren
update:
	$(RUN) -yes $(ARGS)

# Nur anzeigen, was passieren würde
dry-run:
	$(RUN) -dry-run -yes $(ARGS)

# ZIPs für CurseForge oder manuelle Installation: dist/LevelTimer-<version>.zip, dist/StreamGoal-<version>.zip und
# dist/LevelTimer_Core-<version>.zip, dist/BattleTime-<version>.zip, dist/CooldownTime-<version>.zip,
# dist/CooldownTime_Core-<version>.zip, dist/ShamanTimeForever-<version>.zip und dist/PaladinTimeForever-<version>.zip (eigene CurseForge-Projekte)
package:
	$(RUN) -addons LevelTimer,LevelTimer_Archive -package "$(CURDIR)/dist/LevelTimer-$(VERSION).zip"
	$(RUN) -addons LevelTimer_Core -package "$(CURDIR)/dist/LevelTimer_Core-$(VERSION).zip"
	$(RUN) -addons StreamGoal -package "$(CURDIR)/dist/StreamGoal-$(VERSION).zip"
	$(RUN) -addons BattleTime -package "$(CURDIR)/dist/BattleTime-$(VERSION).zip"
	$(RUN) -addons CooldownTime -package "$(CURDIR)/dist/CooldownTime-$(VERSION).zip"
	$(RUN) -addons CooldownTime_Core -package "$(CURDIR)/dist/CooldownTime_Core-$(VERSION).zip"
	$(RUN) -addons ShamanTimeForever -package "$(CURDIR)/dist/ShamanTimeForever-$(VERSION).zip"
	$(RUN) -addons PaladinTimeForever -package "$(CURDIR)/dist/PaladinTimeForever-$(VERSION).zip"

# Debug-Log von Level Time (/lt debug log, /lt debug check) aus den SavedVariables als JSON Lines ausgeben (nur lesen)
debuglog:
	$(RUN) -debuglog $(ARGS)

# Ergebnisse der Spiel-Checkliste (/lte todo) aus den SavedVariables: id, Status, Datum, Notiz (ARGS="-json" für JSON Lines)
checkresults:
	$(RUN) -checkresults $(ARGS)

# Vorhersagen (Schiffe, Flüge, Flügel) gegen die Beobachtung aus dem Debug-Log, nur lesen
predictions:
	$(RUN) -predictions $(ARGS)

# Spieldaten des Data Extractors (LevelTimerExtractorDB) je Flavor nach dist/extractor/<flavor>.json, mit Übersicht
extract:
	go -C $(EXTRACTOR) run . -out "$(CURDIR)/dist/extractor" $(ARGS)

# Wie extract, dazu Abgleich der Forever-Daten mit dem Dungeonführer und dem Kampflog mit den Mechaniken, dazu NPCs/Beute/Quests mit der Dungeon-DB (nur Bericht)
extract-check:
	go -C $(EXTRACTOR) run . -out "$(CURDIR)/dist/extractor" -guide "$(CURDIR)/Assist/InstanceData/forever_guide.lua" -mechanics "$(CURDIR)/Assist/InstanceData/mechanics.lua" -dungeondb "$(CURDIR)/Assist/InstanceData/dungeon_db.lua" $(ARGS)

# CurseForge-Logo und Addon-Icon aus tools/artwork neu erzeugen
artwork:
	go -C $(ARTWORK) run . -logo "$(CURDIR)/curseforge/logo.png" -icon "$(CURDIR)/Media/Icon.tga" -goal-logo "$(CURDIR)/curseforge/streamgoal/logo.png" -goal-icon "$(CURDIR)/StreamGoal/Media/Icon.tga" -battle-logo "$(CURDIR)/curseforge/battletime/logo.png" -battle-icon "$(CURDIR)/BattleTime/Media/Icon.tga" -cooldown-icon "$(CURDIR)/CooldownTime/Media/Icon.tga" -core-logo "$(CURDIR)/curseforge/core/logo.png" -cooldown-logo "$(CURDIR)/curseforge/cooldowntime/logo.png" -cooldown-core-logo "$(CURDIR)/curseforge/cooldowntimecore/logo.png" -shaman-logo "$(CURDIR)/curseforge/shamantimeforever/logo.png" -glint "$(CURDIR)/Media/Glint.tga" -bars "$(CURDIR)/Media" -wheel "$(CURDIR)/StreamGoal/Media" -sparkles "$(CURDIR)/Media" -auras "$(CURDIR)/CooldownTime_Core/Media/Auras" -aura-data "$(CURDIR)/CooldownTime_Core/UI/AuraStyleData.lua"

# Speedrun-Rekorde von speedrun.com holen und Speedrun/SpeedrunRecords.lua neu schreiben (braucht Internet)
records:
	go -C $(RECORDS) run . -out "$(CURDIR)/Speedrun/SpeedrunRecords.lua"

# Selbst gemessene Flugzeiten aus den SavedVariables aller Flavors (nur lesen) nach Assist/FlightTimesData.lua und
# Flugstrecken aus den Spieldaten (wago.tools) nach Assist/FlightPathsData/<flavor>.lua,
# Flugpunkt-Namen aller Sprachen nach Assist/FlightNamesData/<flavor>.lua, Boss-Listen nach Assist/BossData/<flavor>.lua,
# z.B. make flights ARGS="-wow 'D:/Games/World of Warcraft'" (oder WOW_DIR)
flights:
	go -C $(FLIGHTS) run . -out "$(CURDIR)/Assist/FlightTimesData.lua" -paths "$(CURDIR)/Assist/FlightPathsData" -transports "$(CURDIR)/Assist/TransportData" -instances "$(CURDIR)/Assist/InstanceData" -mapcoords "$(CURDIR)/Assist/MapCoordsData" -overlays "$(CURDIR)/Assist/MapOverlayData" -names "$(CURDIR)/Assist/FlightNamesData" -bosses "$(CURDIR)/Assist/BossData" $(ARGS)

# Texte in alle vier Sprachdateien schreiben/entfernen, ohne sie zu lesen: make locale ARGS="-file texts.json" oder ARGS="-remove KEY"
locale:
	go -C $(LOCALE) run . -dir "$(CURDIR)/Locales" $(ARGS)

# Boss- und Trash-Mechaniken aus der Guide-Recherche (docs/research/mechanics/*.json) nach Assist/InstanceData/mechanics.lua
mechanics:
	go -C $(MECHANICS) run . -dir "$(CURDIR)/docs/research/mechanics" -lua "$(CURDIR)/Assist/InstanceData/mechanics.lua" $(ARGS)

test: test-addon test-installer test-artwork test-records test-flights test-locale test-extractor test-mechanics test-site sprites-check

# Lua-Szenarien aus tests/ gegen eine nachgebaute WoW-API.
# -count=1: Go kennt die Lua-Dateien nicht und würde sonst veraltete Ergebnisse aus dem Cache zeigen.
# Schonend (während Streams): 4 Szenarien gleichzeitig, 7 GiB Heap-Limit (max. ~8 GB RAM), niedrige Priorität; LT_TEST_PARALLEL=<n> und LT_TEST_MEMLIMIT=<MiB> ändern das.
test-addon:
	go -C $(ADDONTEST) test -count=1 -timeout 30m ./...

# Alle Kerne, wenn nebenbei nichts läuft
test-fast:
	LT_TEST_PARALLEL=999 LT_TEST_MEMLIMIT=16384 go -C $(ADDONTEST) test -count=1 -timeout 30m ./...

test-installer:
	go -C $(INSTALLER) test ./...

# Sprite-Prüfung aller Addon-Texturen (Python, Pillow + numpy): Selbsttest, dann Befunde (abgeschnittene Auren, Saum) streng
# Windows: python; Linux/CI: System-python3 (dort liegen python3-pil/python3-numpy aus apt)
PYTHON ?= $(if $(filter Windows_NT,$(OS)),python,python3)
sprites-check:
	$(PYTHON) tools/sprites/build_sprites.py selftest
	$(PYTHON) tools/sprites/build_sprites.py validate --strict

test-artwork:
	go -C $(ARTWORK) test ./...

test-records:
	go -C $(RECORDS) test ./...

test-flights:
	go -C $(FLIGHTS) test ./...

test-locale:
	go -C $(LOCALE) test ./...

test-extractor:
	go -C $(EXTRACTOR) test ./...

test-mechanics:
	go -C $(MECHANICS) test ./...

# Auswertungs-Seite (docs/site): LT1-Decoder und CSV-Lesen gegen die Testdaten aus tests/site_fixtures_test.lua
test-site:
	node docs/site/site.test.js

vet:
	go -C $(INSTALLER) vet ./...
	go -C $(ADDONTEST) vet ./...
	go -C $(ARTWORK) vet ./...
	go -C $(RECORDS) vet ./...
	go -C $(FLIGHTS) vet ./...
	go -C $(LOCALE) vet ./...
	go -C $(EXTRACTOR) vet ./...
	go -C $(MECHANICS) vet ./...

# Blizzards UI-Code samt generierter API-Doku (Interface/AddOns/Blizzard_APIDocumentationGenerated) je Client
# aus Gethe/wow-ui-source nach .cache/wow-ui-source/<Branch>; flach und nur Interface/, erneuter Aufruf aktualisiert
API_BRANCHES := forever classic_era live
API_DIR      := .cache/wow-ui-source
api-docs:
	@for b in $(API_BRANCHES); do \
	  d="$(API_DIR)/$$b"; \
	  if [ -d "$$d/.git" ]; then \
	    git -C "$$d" fetch -q --depth 1 origin "$$b" && git -C "$$d" reset -q --hard FETCH_HEAD; \
	  else \
	    git clone -q --depth 1 --branch "$$b" --filter=blob:none --sparse https://github.com/Gethe/wow-ui-source.git "$$d" && \
	    git -C "$$d" sparse-checkout set Interface; \
	  fi; \
	  echo "$$b: $$(git -C "$$d" log -1 --format='%s (%cs)')"; \
	done

# Statische Prüfung aller Lua-Dateien mit luacheck 0.23.0 (Regeln in .luacheckrc)
lint:
	luacheck . -q
	git ls-files '*.lua' | grep -v '^tests/\|/Locales/' | $(PYTHON) tools/gridlint/grid_lint.py -

code-graph-build:
	code-review-graph build 			# parse the codebase

code-graph-install:
	code-review-graph install              # set up the AI coding tools found on this machine

code-graph-changes:
	code-review-graph detect-changes --brief  # see what your last change touches

code-graph-update:
	code-review-graph update  # update the code graph with the latest changes
# Offsets außerhalb des 4-px-Rasters in allen Addon-Lua-Dateien (Treffer mit "grid-ok" im Kommentar ausnehmen); Exit 1 bei Treffern
gridlint:
	git ls-files '*.lua' | grep -v '^tests/\|/Locales/' | $(PYTHON) tools/gridlint/grid_lint.py -
