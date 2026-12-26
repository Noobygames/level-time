package main

import (
	"image"
	"math"
)

// Zeichnung für Level Time Core (Bibliothek): Stoppuhr wie bei Level Time (Ring, Krone, Seitenknopf), darin ein
// goldenes Zahnrad.
const (
	gearTeeth      = 8
	gearHole       = 30.0  // Loch in der Mitte
	gearBody       = 82.0  // Radkörper
	gearTip        = 112.0 // Spitze der Zähne
	gearToothShare = 0.45  // Anteil eines Zahns am Winkelabschnitt
)

// inGear: Punkt relativ zur Zifferblatt-Mitte liegt auf dem Zahnrad
func inGear(rx, ry float64) bool {
	dist := math.Hypot(rx, ry)
	if dist < gearHole || dist > gearTip {
		return false
	}
	if dist <= gearBody {
		return true
	}
	// Zahn: Winkel innerhalb des Zahnanteils seines Abschnitts
	segment := 2 * math.Pi / gearTeeth
	angle := math.Mod(math.Atan2(ry, rx)+2*math.Pi, segment)
	return math.Abs(angle-segment/2) <= segment*gearToothShare/2
}

func sampleCore(x, y float64, s style) (rgb, float64) {
	return sampleWatch(x, y, s, func(dist float64) rgb {
		if inGear(x-centerX, y-centerY) {
			return gold(y, centerY-gearTip, centerY+gearTip)
		}
		return dialFace(dist)
	})
}

func renderCore(size int, s style) *image.NRGBA {
	return renderWith(size, func(x, y float64) (rgb, float64) { return sampleCore(x, y, s) })
}
