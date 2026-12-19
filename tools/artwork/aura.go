package main

import (
	"image"
	"image/color"
	"math"
)

// Zeichenfläche der Aura-Sprites von Cooldown Time (Stile in aura_styles*.go, Export in aura_export.go): gezeichnet wird
// in eine "Hitze"-Karte (additiv) mit Bloom; daraus entstehen Alpha und ein Farbverlauf Rand -> Mitte -> heller Kern,
// gedacht für den Blend-Modus ADD. Alles deterministisch (feste Seeds).
const (
	auraSize   = 256
	auraCenter = auraSize / 2.0
)

type auraPalette struct{ edge, mid, core rgb }

type pt struct{ x, y float64 }

type auraCanvas struct {
	h    [auraSize * auraSize]float64
	mask []float64 // Deckkraft je Pixel (Schicht-Formen, layerMask); nil = überall voll
	gap  float64   // Schicht-Formen: Abstand der Schichten (layerGap), 0 = keine; Motive werden dann kleiner (unit)
}

func smooth01(e float64) float64 {
	e = math.Max(0, math.Min(1, e))
	return e * e * (3 - 2*e)
}

// stroke zeichnet einen Linienzug mit Breitenprofil w(t), t = 0..1 entlang der Linie.
// core steuert den hellen Kern relativ zum weichen Rand.
func (c *auraCanvas) stroke(pts []pt, w func(t float64) float64, wmax, inten, core float64) {
	cum := make([]float64, len(pts))
	for i := 1; i < len(pts); i++ {
		cum[i] = cum[i-1] + math.Hypot(pts[i].x-pts[i-1].x, pts[i].y-pts[i-1].y)
	}
	total := cum[len(pts)-1]
	if total == 0 {
		return
	}
	minX, maxX, minY, maxY := pts[0].x, pts[0].x, pts[0].y, pts[0].y
	for _, p := range pts {
		minX, maxX = math.Min(minX, p.x), math.Max(maxX, p.x)
		minY, maxY = math.Min(minY, p.y), math.Max(maxY, p.y)
	}
	x0, x1 := int(math.Max(0, minX-wmax-1)), int(math.Min(auraSize-1, maxX+wmax+1))
	y0, y1 := int(math.Max(0, minY-wmax-1)), int(math.Min(auraSize-1, maxY+wmax+1))
	for y := y0; y <= y1; y++ {
		for x := x0; x <= x1; x++ {
			px, py := float64(x)+0.5, float64(y)+0.5
			best, bt := math.MaxFloat64, 0.0
			for i := 1; i < len(pts); i++ {
				ax, ay := pts[i-1].x, pts[i-1].y
				dx, dy := pts[i].x-ax, pts[i].y-ay
				l2 := dx*dx + dy*dy
				s := 0.0
				if l2 > 0 {
					s = math.Max(0, math.Min(1, ((px-ax)*dx+(py-ay)*dy)/l2))
				}
				if d := math.Hypot(px-ax-dx*s, py-ay-dy*s); d < best {
					best, bt = d, (cum[i-1]+s*math.Sqrt(l2))/total
				}
			}
			ww := w(bt)
			if ww < 0.05 || best >= ww {
				continue
			}
			e := smooth01(1 - best/ww)
			k := best / (0.4 * ww)
			c.h[y*auraSize+x] += inten * (0.6*e + core*math.Exp(-k*k))
		}
	}
}

func (c *auraCanvas) dot(p pt, rad, inten float64) {
	c.stroke([]pt{{p.x - 0.01, p.y}, p}, func(float64) float64 { return rad }, rad, inten, 0.8)
}

func constW(v float64) func(float64) float64 { return func(float64) float64 { return v } }

// taper: spitz an beiden Enden, in der Mitte w
func taper(w float64) func(float64) float64 {
	return func(t float64) float64 { return w * math.Sin(math.Pi*math.Min(1, math.Max(0, t))) }
}

// boxBlur: waagerecht und senkrecht je ein Durchlauf mit Fenster 2r+1 (Rand = 0)
func boxBlur(src []float64, r int) []float64 {
	tmp, dst := make([]float64, len(src)), make([]float64, len(src))
	norm := 1 / float64(2*r+1)
	for y := 0; y < auraSize; y++ {
		sum := 0.0
		for x := 0; x < r; x++ {
			sum += src[y*auraSize+x]
		}
		for x := 0; x < auraSize; x++ {
			if x+r < auraSize {
				sum += src[y*auraSize+x+r]
			}
			if x-r-1 >= 0 {
				sum -= src[y*auraSize+x-r-1]
			}
			tmp[y*auraSize+x] = sum * norm
		}
	}
	for x := 0; x < auraSize; x++ {
		sum := 0.0
		for y := 0; y < r; y++ {
			sum += tmp[y*auraSize+x]
		}
		for y := 0; y < auraSize; y++ {
			if y+r < auraSize {
				sum += tmp[(y+r)*auraSize+x]
			}
			if y-r-1 >= 0 {
				sum -= tmp[(y-r-1)*auraSize+x]
			}
			dst[y*auraSize+x] = sum * norm
		}
	}
	return dst
}

// Leuchtstärke: Bloom (weiter und enger Weichzeichner) auf die Hitze, heißer Kern, gesättigter Hof
const (
	auraBloomWide   = 1.9
	auraBloomNarrow = 1.0
	auraHeatRange   = 2.2 // Hitze, ab der die Farbe den hellen Kern erreicht
	auraAlphaGain   = 2.6
)

// auraEdgeFade: Breite (Pixel), auf der die Aura zum Rand des 256er Ankers hin auf 0 ausblendet; der Anker ist der Rand,
// an dem die Textur im Spiel endet, ein deckender Rand wäre dort ein harter Schnitt
const auraEdgeFade = 4.0

func (c *auraCanvas) image(p auraPalette) *image.NRGBA {
	wide, narrow := boxBlur(boxBlur(c.h[:], 7), 7), boxBlur(c.h[:], 3)
	img := image.NewNRGBA(image.Rect(0, 0, auraSize, auraSize))
	for i, h0 := range c.h {
		h := h0 + auraBloomWide*wide[i] + auraBloomNarrow*narrow[i]
		if h <= 0.004 {
			continue
		}
		t := math.Min(1, h/auraHeatRange)
		var col rgb
		if t < 0.4 {
			col = mix(p.edge, p.mid, t/0.4)
		} else {
			col = mix(p.mid, p.core, math.Pow((t-0.4)/0.6, 1.4))
		}
		a := 1 - math.Exp(-auraAlphaGain*h)
		a *= smoothstep(0, auraEdgeFade, float64(min(i%auraSize, i/auraSize, auraSize-1-i%auraSize, auraSize-1-i/auraSize)))
		if c.mask != nil {
			a *= c.mask[i]
		}
		img.SetNRGBA(i%auraSize, i/auraSize, color.NRGBA{uint8(col.r*255 + 0.5), uint8(col.g*255 + 0.5), uint8(col.b*255 + 0.5), uint8(a*255 + 0.5)})
	}
	return img
}
