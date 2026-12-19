package main

import (
	"bytes"
	"strings"
	"testing"
)

func TestPredictions(t *testing.T) {
	lines := []string{
		`{"area":"transport","msg":"predicted departure 100, observed 103, diff 3 for path1:1>2"}`,
		`{"area":"transport","msg":"predicted departure 200, observed 195, diff -5 for path1:1>2"}`,
		`{"area":"transport","msg":"predicted departure 300, observed 301, diff 1"}`,
		`{"area":"flight","msg":"landed Orgrimmar > Crossroads after 130.4 s (expected 120, own)"}`,
		`{"area":"flight","msg":"landed Orgrimmar > Crossroads after 99 s (expected nil, nil)"}`,
		`{"area":"prediction","event":"prediction.wing","extra":{"mapID":229,"name":"BRS","hint":1,"confirmed":1,"match":true}}`,
		`{"area":"prediction","event":"prediction.wing","extra":{"mapID":229,"name":"BRS","confirmed":2,"match":false}}`,
		`kaputt`,
	}
	result := Predictions(lines)
	route := result["transport"]["path1:1>2"]
	if route == nil || route.count != 2 || route.maxAbs != 5 || route.sumAbs != 8 {
		t.Fatalf("Strecke: %+v", route)
	}
	if result["transport"]["?"] == nil {
		t.Fatal("alte Zeile ohne Strecke fehlt")
	}
	flight := result["flight"]["Orgrimmar > Crossroads (own)"]
	if flight == nil || flight.count != 1 || flight.maxAbs < 10.3 || flight.maxAbs > 10.5 {
		t.Fatalf("Flug: %+v (ohne Erwartung darf nicht zählen)", flight)
	}
	wing := result["wing"]["229 BRS"]
	if wing == nil || wing.count != 2 || wing.hinted != 1 || wing.matches != 1 {
		t.Fatalf("Flügel: %+v", wing)
	}
	var out bytes.Buffer
	writePredictions(&out, result)
	if !strings.Contains(out.String(), "== wing") || !strings.Contains(out.String(), "path1:1>2\tn 2") {
		t.Fatalf("Ausgabe: %s", out.String())
	}
}
