package main

import (
	"image"
	"math"
)

// Zeichnung für Cooldown Time: Stoppuhr wie bei Level Time (Ring, Krone, Seitenknopf), darin ein quadratisches
// Zauber-Symbol (eigene Zeichnung, kein Blizzard-Bild) mit einer Abklingzeit-Abdunklung im Uhrzeigersinn.
// Die Familie (Engine, Klassen-Addons) teilt die Zeichnung und tauscht nur Farben und Motiv (cooldownIcon).
type cooldownIcon struct {
	light, dark, edge rgb
	glyph             func(rx, ry float64) bool
}

var cooldownTimeIcon = cooldownIcon{
	light: rgb{0.30, 0.86, 0.88},
	dark:  rgb{0.04, 0.34, 0.45},
	edge:  rgb{0.80, 1.00, 0.98},
	glyph: inGlyph,
}

const (
	cooldownHalf       = 100.0 // halbe Kantenlänge des Symbols
	cooldownCorner     = 22.0
	cooldownBorder     = 7.0
	cooldownSweepAngle = 120.0 // Grad ab 12 Uhr im Uhrzeigersinn: bis hier ist der Cooldown abgelaufen
	cooldownEdgeWidth  = 3.5
	cooldownDim        = 0.62 // Stärke der Abdunklung
	glyphRadius        = 62.0
)

// sweepAngle: Winkel des Punkts in Grad, 0 = 12 Uhr, im Uhrzeigersinn
func sweepAngle(rx, ry float64) float64 {
	return math.Mod(math.Atan2(rx, -ry)*180/math.Pi+360, 360)
}

// inGlyph: vierzackiger Stern als Zauber-Motiv
func inGlyph(rx, ry float64) bool {
	return math.Sqrt(math.Abs(rx))+math.Sqrt(math.Abs(ry)) <= 2*math.Sqrt(glyphRadius/2)*0.78
}

func sampleCooldownIcon(rx, ry float64, icon cooldownIcon) (rgb, bool) {
	if !inRoundRect(rx, ry, -cooldownHalf, -cooldownHalf, cooldownHalf, cooldownHalf, cooldownCorner) {
		return rgb{}, false
	}
	var c rgb
	inner := inRoundRect(rx, ry, -cooldownHalf+cooldownBorder, -cooldownHalf+cooldownBorder,
		cooldownHalf-cooldownBorder, cooldownHalf-cooldownBorder, cooldownCorner-cooldownBorder)
	switch {
	case !inner:
		c = gold(ry, -cooldownHalf, cooldownHalf)
	case icon.glyph(rx, ry):
		c = mix(icon.edge, icon.light, math.Hypot(rx, ry)/glyphRadius)
	default:
		c = mix(icon.light, icon.dark, (ry+cooldownHalf)/(2*cooldownHalf)*1.3)
	}
	a := sweepAngle(rx, ry)
	if a > cooldownSweepAngle {
		c = mix(c, faceColor, cooldownDim)
	}
	// helle Kante des Zeigers vom Mittelpunkt zur Symbolkante
	rad := cooldownSweepAngle * math.Pi / 180
	if along := rx*math.Sin(rad) - ry*math.Cos(rad); along >= 0 &&
		math.Abs(rx*math.Cos(rad)+ry*math.Sin(rad)) <= cooldownEdgeWidth {
		c = icon.edge
	}
	return c, true
}

func sampleCooldown(x, y float64, s style, icon cooldownIcon) (rgb, float64) {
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
		if c, ok := sampleCooldownIcon(x-centerX, y-centerY, icon); ok {
			return c, 1
		}
		return mix(faceColor, bgInner, dist/ringInner*0.6), 1
	}
	return c, alpha
}

func renderCooldown(size int, s style, icon cooldownIcon) *image.NRGBA {
	return renderWith(size, func(x, y float64) (rgb, float64) { return sampleCooldown(x, y, s, icon) })
}
