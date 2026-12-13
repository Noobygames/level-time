package main

import (
	"image"
	"image/color"
	"math"
)

// Hilfen der Stil-Vorschau (aura_styles.go): additiv auftragen, spielähnlicher Grund mit Platzhalter-Figur.
func addPixel(out *image.NRGBA, x, y int, s color.NRGBA) {
	if s.A == 0 {
		return
	}
	d := out.NRGBAAt(x, y)
	a := float64(s.A) / 255
	add := func(dst, src uint8) uint8 { return uint8(math.Min(255, float64(dst)+float64(src)*a)) }
	out.SetNRGBA(x, y, color.NRGBA{add(d.R, s.R), add(d.G, s.G), add(d.B, s.B), 255})
}

func drawPreviewBackground(out *image.NRGBA, x0, y0 int) {
	for y := 0; y < auraSize; y++ {
		for x := 0; x < auraSize; x++ {
			d := math.Hypot(float64(x)-auraCenter, float64(y)-auraCenter) / auraCenter
			g := 0.34 - 0.14*d
			// Platzhalter-Figur: Kopf und Körper
			body := math.Abs(float64(x)-auraCenter) < 15 && y > 128-10 && y < 128+40
			head := math.Hypot(float64(x)-auraCenter, float64(y)-(128-24)) < 11
			if body || head {
				g = 0.12
			}
			out.SetNRGBA(x0+x, y0+y, color.NRGBA{uint8(g * 0.85 * 255), uint8(g * 255), uint8((g + 0.1) * 255), 255})
		}
	}
}
