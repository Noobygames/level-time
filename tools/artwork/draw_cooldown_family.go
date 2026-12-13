package main

// Weitere Logos der Cooldown-Time-Familie: gleiche Stoppuhr mit Zauber-Symbol (draw_cooldown.go), anderes Motiv.

const (
	coreGearScale = gearTip / 76.0 // Zahnrad von Level Time Core passend ins Symbol verkleinert
)

// Cooldown Time Core (Engine): Zahnrad statt Stern, Farben wie Cooldown Time
var cooldownCoreIcon = cooldownIcon{
	light: cooldownTimeIcon.light,
	dark:  cooldownTimeIcon.dark,
	edge:  cooldownTimeIcon.edge,
	glyph: func(rx, ry float64) bool { return inGear(rx*coreGearScale, ry*coreGearScale) },
}

// Shaman Time Forever: Blitz in Schamanen-Blau
var shamanTimeIcon = cooldownIcon{
	light: rgb{0.25, 0.62, 1.00},
	dark:  rgb{0.02, 0.18, 0.48},
	edge:  rgb{0.88, 0.96, 1.00},
	glyph: inBolt,
}

// boltShape: Blitz als Vieleck (Punkte relativ zur Symbol-Mitte, y nach unten)
var boltShape = [][2]float64{
	{18, -78}, {-38, 8}, {-4, 8}, {-22, 78}, {42, -14}, {8, -14}, {30, -78},
}

// inBolt: Punkt-in-Vieleck (gerade/ungerade Regel)
func inBolt(rx, ry float64) bool {
	inside := false
	for i, j := 0, len(boltShape)-1; i < len(boltShape); j, i = i, i+1 {
		a, b := boltShape[i], boltShape[j]
		if (a[1] > ry) != (b[1] > ry) && rx < (b[0]-a[0])*(ry-a[1])/(b[1]-a[1])+a[0] {
			inside = !inside
		}
	}
	return inside
}
