package main

import (
	"fmt"
	"image"
	"image/color"
	"math"
	"math/rand"
	"os"
	"path/filepath"
)

// Aura-Sprites für Cooldown Time: pro Thema zwei kleine Motivbilder (<Thema>_Motif1/2.tga, 128x128, Spitze zeigt nach
// oben/außen) und ein Leucht-Kranz <Thema>_Max.tga (128x128, voller Ring, im Spiel auf 256 gestreckt). Die Anordnung
// (Ring, Top, Sides, Proc) setzt Lua zusammen (CooldownTime/UI/AuraSprites.lua, LAYOUTS); die Platzierungstabelle unten
// (auraLayouts) und die Konstanten dort müssen mit dem Lua-Gegenstück übereinstimmen (kein Test prüft das).
// Gezeichnet wird in eine "Hitze"-Karte (additiv) mit Bloom; daraus entstehen Alpha und ein Farbverlauf
// Rand -> Mitte -> heller Kern, gedacht für den Blend-Modus ADD. Alles deterministisch (feste Seeds).
const (
	auraSize        = 256
	auraCenter      = auraSize / 2.0
	auraMotifSize   = 128  // Kantenlänge der Motivbilder und des Kranzbilds
	auraMotifRadius = 84.0 // Abstand der Motivmitte von der Ringmitte (Pixel im 256er Bild) = MOTIF_RADIUS in Lua
	auraVariants    = 2
	auraWreathDots  = 20
)

// Platzierung: Winkel in Grad, mathematisch (0 = rechts, 90 = oben, gegen den Uhrzeigersinn), je Stufe die Motive;
// das Motivbild wird um (Winkel - 90) Grad gedreht, damit die Spitze nach außen zeigt. = LAYOUTS in Lua.
// wreaths: Kranzbilder der Stufe Max ("Max" = voller Ring, "Arc" = oberer Bogen) mit Drehung in Grad gegen den
// Uhrzeigersinn; das Bild füllt den ganzen 256er Anker.
type auraWreath struct {
	file string
	rot  float64
}

type auraLayout struct {
	name    string
	steps   [][]float64
	wreaths []auraWreath
}

var auraLayouts = []auraLayout{
	{"Ring", [][]float64{{90, -90}, {18, -162}, {54, -126}, {-18, 162}, {-54, 126}}, []auraWreath{{"Max", 0}}},
	{"Top", [][]float64{{150}, {120}, {90}, {60}, {30}}, []auraWreath{{"Arc", 0}}},
	{"Sides", [][]float64{{-50, 230}, {-25, 205}, {0, 180}, {25, 155}, {50, 130}}, []auraWreath{{"Arc", -90}, {"Arc", 90}}},
}

// Proc: sechs Motive im Ring, 5 % größer (= PROC in Lua)
var auraProcAngles = []float64{60, 0, -60, -120, 180, 120}

const auraProcScale = 1.05

// auraVariant: Bildvariante (0-basiert) des j-ten Motivs (0-basiert) der Stufe k (1-basiert), Proc: k = 0; = Lua
func auraVariant(k, j int) int { return (k + j) % auraVariants }

type auraPalette struct{ edge, mid, core rgb }

type auraTheme struct {
	key     string
	palette auraPalette
	motif   func(c *auraCanvas, r *rand.Rand, slot int, a, scale float64) // ein Motiv am Winkel a
	ringAmp func(i int, r *rand.Rand) float64                             // Unruhe des Max-Kranzes (radial)
	ringPts int
}

type pt struct{ x, y float64 }

type auraCanvas struct{ h [auraSize * auraSize]float64 }

// polar liefert den Punkt bei Winkel a und Radius rad um die Bildmitte, v verschiebt tangential.
// auraFit zieht alle Motive etwas zur Mitte, damit Spitzen und Hof nicht am Bildrand abgeschnitten werden.
const auraFit = 0.92

func auraPolar(a, rad, v float64) pt {
	rad, v = rad*auraFit, v*auraFit
	return pt{auraCenter + math.Cos(a)*rad - math.Sin(a)*v, auraCenter + math.Sin(a)*rad + math.Cos(a)*v}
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

// line baut einen Linienzug in n Segmenten von (a, r0, v0) nach (a, r1, v1) im Polarrahmen, mit optionaler Abweichung.
func line(a, r0, r1 float64, n int, dev func(i int, t float64) float64) []pt {
	pts := make([]pt, n+1)
	for i := 0; i <= n; i++ {
		t := float64(i) / float64(n)
		pts[i] = auraPolar(a, r0+(r1-r0)*t, dev(i, t))
	}
	return pts
}

func straight(int, float64) float64 { return 0 }

// arc: Kreisbogen um die Mitte von Winkel a0 bis a1 bei Radius rad, wobei dev den Radius verändert
func arc(a0, a1, rad float64, n int, dev func(t float64) float64) []pt {
	pts := make([]pt, n+1)
	for i := 0; i <= n; i++ {
		t := float64(i) / float64(n)
		a := a0 + (a1-a0)*t
		d := 0.0
		if dev != nil {
			d = dev(t)
		}
		pts[i] = auraPolar(a, rad+d, 0)
	}
	return pts
}

func auraSeed(theme string, step int) *rand.Rand {
	seed := int64(step) * 7919
	for _, ch := range theme {
		seed = seed*31 + int64(ch)
	}
	return rand.New(rand.NewSource(seed))
}

// drawWreath: durchgehender Leucht-Kranz (weicher Hof, helle Linie, kleine Funken), Unruhe je Thema.
// arc: nur der obere Bogen (Winkel 30 bis 150 Grad), die Enden laufen spitz aus; Sides dreht ihn um +-90 Grad.
func (th auraTheme) drawWreath(c *auraCanvas, r *rand.Rand, arc bool) {
	n, from, span := th.ringPts, -math.Pi/2, 2*math.Pi
	if arc {
		from, span = -5*math.Pi/6, 2*math.Pi/3
		n = n/3 + 4
	}
	pts := make([]pt, n+1)
	for i := 0; i <= n; i++ {
		var t float64
		if arc {
			t = float64(i) / float64(n)
		} else {
			t = float64(i%n) / float64(n)
		}
		pts[i] = auraPolar(from+t*span, 92+th.ringAmp(i%n, r), 0)
	}
	soft, line := constW(15), constW(3.2)
	if arc {
		end := func(t float64) float64 { return math.Pow(math.Sin(math.Pi*t), 0.5) }
		soft = func(t float64) float64 { return 15 * end(t) }
		line = func(t float64) float64 { return 3.2 * end(t) }
	}
	c.stroke(pts, soft, 15, 0.22, 0)
	c.stroke(pts, line, 3.2, 0.9, 1.0)
	dots := auraWreathDots
	if arc {
		dots = auraWreathDots / 3
	}
	for i := 0; i < dots; i++ {
		ang := from + float64(i)*math.Pi/10 + 0.1
		if arc {
			ang = from + (float64(i)+0.5)*span/float64(dots)
		}
		c.dot(auraPolar(ang, 104+r.Float64()*8, 0), 2.2, 0.7)
	}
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
		img.SetNRGBA(i%auraSize, i/auraSize, color.NRGBA{uint8(col.r*255 + 0.5), uint8(col.g*255 + 0.5), uint8(col.b*255 + 0.5), uint8(a*255 + 0.5)})
	}
	return img
}

// renderMotif: Motivbild v (0-basiert), Spitze nach oben, Bildmitte = Motivmitte (Abstand auraMotifRadius vom Ring).
func renderMotif(th auraTheme, v int) *image.NRGBA {
	c := &auraCanvas{}
	th.motif(c, auraSeed(th.key, 10+v), v, -math.Pi/2, 1)
	return cropImage(c.image(th.palette), int(auraCenter)-auraMotifSize/2, int(auraCenter-auraMotifRadius)-auraMotifSize/2)
}

// renderWreath: Leucht-Kranz (voller Ring "Max" oder oberer Bogen "Arc"), auf 128x128 verkleinert
func renderWreath(th auraTheme, arc bool) *image.NRGBA {
	c := &auraCanvas{}
	th.drawWreath(c, auraSeed(th.key, 6), arc)
	return halve(c.image(th.palette))
}

// cropImage schneidet ein auraMotifSize-Quadrat ab (x0, y0 dürfen außerhalb liegen: dort transparent)
func cropImage(src *image.NRGBA, x0, y0 int) *image.NRGBA {
	out := image.NewNRGBA(image.Rect(0, 0, auraMotifSize, auraMotifSize))
	for y := 0; y < auraMotifSize; y++ {
		for x := 0; x < auraMotifSize; x++ {
			if sx, sy := x0+x, y0+y; sx >= 0 && sy >= 0 && sx < auraSize && sy < auraSize {
				out.SetNRGBA(x, y, src.NRGBAAt(sx, sy))
			}
		}
	}
	return out
}

// halve: 2x2-Mittel (nach Alpha gewichtet)
func halve(src *image.NRGBA) *image.NRGBA {
	out := image.NewNRGBA(image.Rect(0, 0, auraSize/2, auraSize/2))
	for y := 0; y < auraSize/2; y++ {
		for x := 0; x < auraSize/2; x++ {
			var r, g, b, a float64
			for _, d := range [4][2]int{{0, 0}, {1, 0}, {0, 1}, {1, 1}} {
				p := src.NRGBAAt(2*x+d[0], 2*y+d[1])
				w := float64(p.A)
				r, g, b, a = r+float64(p.R)*w, g+float64(p.G)*w, b+float64(p.B)*w, a+w
			}
			if a > 0 {
				out.SetNRGBA(x, y, color.NRGBA{uint8(r/a + 0.5), uint8(g/a + 0.5), uint8(b/a + 0.5), uint8(a/4 + 0.5)})
			}
		}
	}
	return out
}

// auraFiles: Dateiname (ohne .tga) und Bild je Thema
func auraFiles(th auraTheme) map[string]*image.NRGBA {
	files := map[string]*image.NRGBA{th.key + "_Max": renderWreath(th, false), th.key + "_Arc": renderWreath(th, true)}
	for v := 0; v < auraVariants; v++ {
		files[fmt.Sprintf("%s_Motif%d", th.key, v+1)] = renderMotif(th, v)
	}
	return files
}

func runAuras(dir string) error {
	for _, th := range auraThemes() {
		for name, img := range auraFiles(th) {
			img := img
			if err := writeFile(filepath.Join(dir, name+".tga"), func(f *os.File) error { return writeTGA(f, img) }); err != nil {
				return err
			}
		}
		fmt.Printf("Aura: %s\n", filepath.Join(dir, th.key+"_*.tga"))
	}
	return nil
}
