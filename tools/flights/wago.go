package main

import (
	"bytes"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"regexp"
	"time"
)

// Spieldaten von wago.tools: neuester Build je Produkt (api/builds) und DB2-Tabellen als CSV (db2/<Tabelle>/csv).
// Produkt je Flavor (Ordnername wie Client.Flavor im Addon); "wowf" ist WoW Forever.

const (
	wagoBase      = "https://wago.tools"
	wagoUserAgent = "LevelTimer-flights-tool"
	wagoTimeout   = 2 * time.Minute
)

// Products ordnet jedem Flavor das Produkt auf wago.tools zu.
var Products = map[string]string{
	"retail":      "wow",
	"classic_era": "wow_classic_era",
	"anniversary": "wow_anniversary",
	"forever":     "wowf",
}

// TransportFlavors haben Schiffs- und Zeppelin-Zeiten (Assist/TransportTimes.lua, nicht in Retail).
var TransportFlavors = map[string]bool{"classic_era": true, "anniversary": true, "forever": true}

// BorrowSpeed: Flavor ohne eigene Messungen nimmt die Geschwindigkeit dieses Flavors (gleiche Classic-Flugrouten);
// das Addon zeigt die Zeit dann als Schätzung. Retail hat andere Geschwindigkeiten und leiht nicht.
var BorrowSpeed = map[string]string{
	"classic_era": "forever",
	"anniversary": "forever",
}

type wagoClient struct {
	http *http.Client
	base string // leer = wagoBase (Tests setzen einen Testserver)
}

func newWagoClient() *wagoClient {
	return &wagoClient{http: &http.Client{Timeout: wagoTimeout}}
}

func (c *wagoClient) baseURL() string {
	if c.base != "" {
		return c.base
	}
	return wagoBase
}

func (c *wagoClient) get(path string) (io.ReadCloser, error) {
	request, err := http.NewRequest(http.MethodGet, c.baseURL()+path, nil)
	if err != nil {
		return nil, err
	}
	request.Header.Set("User-Agent", wagoUserAgent)
	response, err := c.http.Do(request)
	if err != nil {
		return nil, err
	}
	if response.StatusCode != http.StatusOK {
		response.Body.Close()
		return nil, fmt.Errorf("%s: HTTP %d", path, response.StatusCode)
	}
	return response.Body, nil
}

type wagoBuild struct {
	Version   string `json:"version"`
	CreatedAt string `json:"created_at"`
}

// Die Buildnummer steht roh in Kommentaren der erzeugten Lua-Dateien: nur Ziffern und Punkte zulassen
var buildVersionPattern = regexp.MustCompile(`^[0-9.]+$`)

// LatestBuilds liefert je Produkt die Version des neuesten Builds.
func (c *wagoClient) LatestBuilds() (map[string]string, error) {
	body, err := c.get("/api/builds")
	if err != nil {
		return nil, err
	}
	defer body.Close()
	var builds map[string][]wagoBuild
	if err := json.NewDecoder(body).Decode(&builds); err != nil {
		return nil, fmt.Errorf("api/builds: %w", err)
	}
	latest := map[string]string{}
	for product, list := range builds {
		var newest wagoBuild
		for _, build := range list {
			if build.CreatedAt > newest.CreatedAt {
				newest = build
			}
		}
		if newest.Version == "" {
			continue
		}
		if !buildVersionPattern.MatchString(newest.Version) {
			return nil, fmt.Errorf("api/builds: ungültige Buildnummer %q für %s", newest.Version, product)
		}
		latest[product] = newest.Version
	}
	return latest, nil
}

func (c *wagoClient) table(name, build string) ([]byte, error) {
	return c.tableLocale(name, build, "")
}

// tableLocale lädt eine DB2-Tabelle als CSV; locale (z.B. "deDE") wählt die Sprache der Name_lang-Spalten.
func (c *wagoClient) tableLocale(name, build, locale string) ([]byte, error) {
	query := "?build=" + url.QueryEscape(build)
	if locale != "" {
		query += "&locale=" + url.QueryEscape(locale)
	}
	body, err := c.get("/db2/" + name + "/csv" + query)
	if err != nil {
		return nil, err
	}
	defer body.Close()
	return io.ReadAll(body)
}

// Taxi lädt TaxiPath und TaxiPathNode eines Builds einmal und rechnet daraus die Flugstrecken und die
// Transport-Rundkurse (Schiffe, Zeppeline).
func (c *wagoClient) Taxi(build string) (*Paths, *TransportPaths, error) {
	taxiPath, err := c.table("TaxiPath", build)
	if err != nil {
		return nil, nil, err
	}
	taxiPathNode, err := c.table("TaxiPathNode", build)
	if err != nil {
		return nil, nil, err
	}
	paths, err := ParsePaths(build, bytes.NewReader(taxiPath), bytes.NewReader(taxiPathNode))
	if err != nil {
		return nil, nil, err
	}
	transports, err := ParseTransports(build, bytes.NewReader(taxiPathNode))
	return paths, transports, err
}

// Instances lädt LFGDungeons, MapDifficulty und Map eines Builds und rechnet die Instanz-Stammdaten.
// Zweiter Rückgabewert: LFG-Namen ohne zugeordnete Karte.
func (c *wagoClient) Instances(build, flavor string) (*Instances, []string, error) {
	var tables [3][]byte
	for i, name := range []string{"LFGDungeons", "MapDifficulty", "Map"} {
		data, err := c.table(name, build)
		if err != nil {
			return nil, nil, err
		}
		tables[i] = data
	}
	return ParseInstances(build, flavor, bytes.NewReader(tables[0]), bytes.NewReader(tables[1]), bytes.NewReader(tables[2]))
}

// MapCoords lädt UiMap und UiMapAssignment eines Builds und rechnet die Weltbereiche der Karten.
func (c *wagoClient) MapCoords(build string) (*MapCoords, error) {
	uiMap, err := c.table("UiMap", build)
	if err != nil {
		return nil, err
	}
	assignment, err := c.table("UiMapAssignment", build)
	if err != nil {
		return nil, err
	}
	return ParseMapCoords(build, bytes.NewReader(uiMap), bytes.NewReader(assignment))
}

// MapOverlays lädt WorldMapOverlay und WorldMapOverlayTile eines Builds.
func (c *wagoClient) MapOverlays(build string) (*MapOverlays, error) {
	overlays, err := c.table("WorldMapOverlay", build)
	if err != nil {
		return nil, err
	}
	tiles, err := c.table("WorldMapOverlayTile", build)
	if err != nil {
		return nil, err
	}
	return ParseMapOverlays(build, bytes.NewReader(overlays), bytes.NewReader(tiles))
}

// Bosses lädt DungeonEncounter eines Builds in den Sprachen aus NameLocales.
func (c *wagoClient) Bosses(build string) (*Bosses, error) {
	tables := make([]io.Reader, len(NameLocales))
	for i, locale := range NameLocales {
		data, err := c.tableLocale("DungeonEncounter", build, locale)
		if err != nil {
			return nil, err
		}
		tables[i] = bytes.NewReader(data)
	}
	return ParseBosses(build, tables)
}

// TaxiNames lädt die Flugpunkt-Namen (TaxiNodes) eines Builds in den angegebenen Sprachen.
func (c *wagoClient) TaxiNames(build string, locales []string) (NodeNames, error) {
	names := NodeNames{}
	for _, locale := range locales {
		data, err := c.tableLocale("TaxiNodes", build, locale)
		if err != nil {
			return nil, err
		}
		if names[locale], err = ParseNodeNames(bytes.NewReader(data)); err != nil {
			return nil, fmt.Errorf("%s: %w", locale, err)
		}
	}
	return names, nil
}
