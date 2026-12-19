package main

import (
	"encoding/json"
	"fmt"
	"io"
	"math"
	"regexp"
	"sort"
	"strconv"
)

// Vorhersagen gegen die Beobachtung (Bündel D), nur lesen: aus dem Debug-Log von Level Time
//   - Schiffe/Zeppeline: "predicted departure <t>, observed <t>, diff <s> for <Strecke>" (Assist/TransportTimes.lua)
//   - Flüge: "landed <von> > <nach> after <s> s (expected <s>, <Quelle>)" (Assist/FlightTimer.lua)
//   - Flügel: event "prediction.wing" mit hint/confirmed (LevelTimer_DataExtractor/Debug/PredictionProbe.lua)
// Ausgabe je Gruppe und Schlüssel: Anzahl, mittlere und größte Abweichung (Sekunden) bzw. Trefferquote.

var (
	transportPattern = regexp.MustCompile(`^predicted departure \S+, observed \S+, diff (-?[\d.]+)(?: for (.+))?$`)
	flightPattern    = regexp.MustCompile(`^landed (.+) > (.+) after ([\d.]+) s \(expected ([\d.]+), (\S+)\)$`)
)

// predictionStats sammelt Abweichungen je Schlüssel
type predictionStats struct {
	count   int
	sumAbs  float64
	maxAbs  float64
	matches int // nur Flügel: Hinweis stimmte
	hinted  int // nur Flügel: es gab einen Hinweis
}

func (s *predictionStats) add(diff float64) {
	s.count++
	s.sumAbs += math.Abs(diff)
	s.maxAbs = math.Max(s.maxAbs, math.Abs(diff))
}

type debugEntry struct {
	Area  string `json:"area"`
	Msg   string `json:"msg"`
	Event string `json:"event"`
	Extra struct {
		MapID     int    `json:"mapID"`
		Name      string `json:"name"`
		Hint      *int   `json:"hint"`
		Confirmed int    `json:"confirmed"`
		Match     bool   `json:"match"`
	} `json:"extra"`
}

// Predictions wertet Debug-Log-Zeilen aus: Gruppe ("transport", "flight", "wing") -> Schlüssel -> Werte
func Predictions(lines []string) map[string]map[string]*predictionStats {
	result := map[string]map[string]*predictionStats{}
	stats := func(group, key string) *predictionStats {
		if result[group] == nil {
			result[group] = map[string]*predictionStats{}
		}
		if result[group][key] == nil {
			result[group][key] = &predictionStats{}
		}
		return result[group][key]
	}
	for _, line := range lines {
		var entry debugEntry
		if json.Unmarshal([]byte(line), &entry) != nil {
			continue
		}
		switch {
		case entry.Area == "transport":
			if m := transportPattern.FindStringSubmatch(entry.Msg); m != nil {
				diff, _ := strconv.ParseFloat(m[1], 64)
				key := m[2]
				if key == "" {
					key = "?"
				}
				stats("transport", key).add(diff)
			}
		case entry.Area == "flight":
			if m := flightPattern.FindStringSubmatch(entry.Msg); m != nil {
				actual, _ := strconv.ParseFloat(m[3], 64)
				expected, _ := strconv.ParseFloat(m[4], 64)
				stats("flight", m[1]+" > "+m[2]+" ("+m[5]+")").add(actual - expected)
			}
		case entry.Event == "prediction.wing":
			s := stats("wing", fmt.Sprintf("%d %s", entry.Extra.MapID, entry.Extra.Name))
			s.count++
			if entry.Extra.Hint != nil {
				s.hinted++
				if entry.Extra.Match {
					s.matches++
				}
			}
		}
	}
	return result
}

// writePredictions schreibt die Auswertung als Text, Gruppen und Schlüssel sortiert
func writePredictions(out io.Writer, result map[string]map[string]*predictionStats) {
	for _, group := range []string{"transport", "flight", "wing"} {
		keys := make([]string, 0, len(result[group]))
		for key := range result[group] {
			keys = append(keys, key)
		}
		if len(keys) == 0 {
			continue
		}
		sort.Strings(keys)
		fmt.Fprintf(out, "== %s\n", group)
		for _, key := range keys {
			s := result[group][key]
			if group == "wing" {
				fmt.Fprintf(out, "%s\tLäufe %d\tmit Hinweis %d\trichtig %d\n", key, s.count, s.hinted, s.matches)
				continue
			}
			fmt.Fprintf(out, "%s\tn %d\tØ |Abw.| %.1f s\tmax %.1f s\n", key, s.count, s.sumAbs/float64(s.count), s.maxAbs)
		}
	}
}

// runPredictions liest alle Debug-Logs der Installation und gibt je Flavor/Konto die Auswertung aus
func runPredictions(o options, out, info io.Writer) error {
	root := NormalizeRoot(o.wowDir)
	if o.wowDir == "" {
		roots := DetectRoots()
		if len(roots) == 0 {
			return fmt.Errorf("WoW nicht gefunden, bitte -wow oder WOW_DIR setzen")
		}
		root = roots[0]
	}
	logs, err := FindDebugLogs(root)
	if err != nil {
		return err
	}
	found := false
	for _, log := range logs {
		if !flavorWanted(o.flavors, log.Flavor) {
			continue
		}
		result := Predictions(log.Lines)
		if len(result) == 0 {
			continue
		}
		found = true
		fmt.Fprintf(info, "== %s / %s: %s\n", log.Flavor, log.Account, log.Path)
		writePredictions(out, result)
	}
	if !found {
		fmt.Fprintf(info, "Keine Vorhersagen im Debug-Log in %s (Schiff, Flug oder Boss in einer Flügel-Instanz)\n", root)
	}
	return nil
}
