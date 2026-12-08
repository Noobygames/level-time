package main

import (
	"image"
	"math"
)

// Zeichnung für Battle Time: Stoppuhr wie bei Level Time (Ring, Krone, Seitenknopf), darin zwei gekreuzte Schwerter;
// das Zifferblatt links leicht blau (Allianz), rechts leicht rot (Horde).
var (
	allianceTint = rgb{0.10, 0.20, 0.48}
	hordeTint    = rgb{0.46, 0.09, 0.09}
	steelLight   = rgb{0.93, 0.95, 0.99}
	steelDark    = rgb{0.55, 0.60, 0.70}
)

const (
	factionTintStrength = 0.55
	bladeStart          = -18.0 // Beginn der Klinge an der Parierstange (entlang der Schwertachse)
	bladeTip            = 120.0 // Spitze
	bladePoint          = 34.0  // Länge der Spitze
	bladeHalfWidth      = 10.0
	guardFront          = -18.0
	guardBack           = -32.0
	guardHalfWidth      = 40.0
	gripEnd             = -78.0
	gripHalfWidth       = 7.0
	pommelCenter        = -88.0
	pommelRadius        = 13.0
	swordLift           = 28.0 // Kreuzungspunkt über der Zifferblatt-Mitte, damit die Griffe Platz haben
	crossOffset         = 45.0 // Schwerter kreuzen sich in der Klingenmitte statt an der Parierstange
)

// Schwertachsen (Einheitsvektoren Richtung Spitze): eines nach rechts oben, eines nach links oben
var swordDirections = [][2]float64{{math.Sqrt2 / 2, -math.Sqrt2 / 2}, {-math.Sqrt2 / 2, -math.Sqrt2 / 2}}

// swordPart: welcher Teil eines Schwerts am Punkt liegt ("" = keiner); u entlang der Achse, v quer dazu
func swordPart(u, v float64) string {
	av := math.Abs(v)
	switch {
	case u >= bladeStart && u <= bladeTip-bladePoint && av <= bladeHalfWidth:
		return "blade"
	case u > bladeTip-bladePoint && u <= bladeTip && av <= bladeHalfWidth*(bladeTip-u)/bladePoint:
		return "blade"
	case u <= guardFront && u >= guardBack && av <= guardHalfWidth:
		return "hilt"
	case u < guardBack && u >= gripEnd && av <= gripHalfWidth:
		return "hilt"
	case math.Hypot(u-pommelCenter, v) <= pommelRadius:
		return "hilt"
	}
	return ""
}

func sampleSwords(x, y float64) (rgb, bool) {
	rx, ry := x-centerX, y-(centerY-swordLift)
	for _, d := range swordDirections {
		u := rx*d[0] + ry*d[1] + crossOffset
		v := -rx*d[1] + ry*d[0]
		switch swordPart(u, v) {
		case "blade":
			// Klinge mit Grat: Mitte hell, Ränder dunkler
			return mix(steelLight, steelDark, math.Abs(v)/bladeHalfWidth), true
		case "hilt":
			return gold(y, centerY-110, centerY+110), true
		}
	}
	return rgb{}, false
}

func sampleBattle(x, y float64, s style) (rgb, float64) {
	c, alpha := rgb{}, 0.0
	if s.background {
		c, alpha = mix(bgInner, bgOuter, math.Hypot(x-256, y-256)/360), 1
	}
	dist := math.Hypot(x-centerX, y-centerY)
	switch {
	case dist <= ringOuter && dist >= ringInner:
		return gold(y, centerY-ringOuter, centerY+ringOuter), 1
	case inCrown(x, y):
		return gold(y, 52, 140), 1
	case inSideButton(x, y):
		return gold(y, 52, 200), 1
	case dist < ringInner:
		if sword, ok := sampleSwords(x, y); ok {
			return sword, 1
		}
		face := mix(faceColor, bgInner, dist/ringInner*0.6)
		tint := allianceTint
		if x > centerX {
			tint = hordeTint
		}
		return mix(face, tint, factionTintStrength*math.Min(1, math.Abs(x-centerX)/ringInner*1.6)), 1
	}
	return c, alpha
}

func renderBattle(size int, s style) *image.NRGBA {
	return renderWith(size, func(x, y float64) (rgb, float64) { return sampleBattle(x, y, s) })
}
