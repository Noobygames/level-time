package main

import "math"

// Flächen für die Motive der Stapel-Auren (LT-778, aura_motifs.go): anders als stroke (Linien mit weichem Rand) füllen
// diese Bausteine einen Umriss voll aus, damit die Alpha-Form im Spiel eine Silhouette trägt und nicht nur Glühen.

// fill addiert inten * cov(x, y) für jeden Pixel der Box (cov = Deckung 0..1 am Pixelmittelpunkt)
func (c *auraCanvas) fill(x0, y0, x1, y1, inten float64, cov func(x, y float64) float64) {
	for y := max(0, int(y0)); y <= min(auraSize-1, int(y1)+1); y++ {
		for x := max(0, int(x0)); x <= min(auraSize-1, int(x1)+1); x++ {
			if v := cov(float64(x)+0.5, float64(y)+0.5); v > 0 {
				c.h[y*auraSize+x] += inten * v
			}
		}
	}
}

func segDist(px, py float64, a, b pt) float64 {
	dx, dy := b.x-a.x, b.y-a.y
	s := 0.0
	if l2 := dx*dx + dy*dy; l2 > 0 {
		s = math.Max(0, math.Min(1, ((px-a.x)*dx+(py-a.y)*dy)/l2))
	}
	return math.Hypot(px-a.x-dx*s, py-a.y-dy*s)
}

// poly füllt einen Umriss (gerade-ungerade Regel) mit einem Pixel weichem Rand
func (c *auraCanvas) poly(pts []pt, inten float64) {
	x0, y0, x1, y1 := pts[0].x, pts[0].y, pts[0].x, pts[0].y
	for _, p := range pts {
		x0, x1, y0, y1 = math.Min(x0, p.x), math.Max(x1, p.x), math.Min(y0, p.y), math.Max(y1, p.y)
	}
	c.fill(x0-1, y0-1, x1+1, y1+1, inten, func(px, py float64) float64 {
		inside, best := false, math.MaxFloat64
		for i, j := 0, len(pts)-1; i < len(pts); j, i = i, i+1 {
			a, b := pts[j], pts[i]
			if (a.y > py) != (b.y > py) && px < (b.x-a.x)*(py-a.y)/(b.y-a.y)+a.x {
				inside = !inside
			}
			best = math.Min(best, segDist(px, py, a, b))
		}
		if inside {
			return smooth01(0.5 + best)
		}
		return smooth01(0.5 - best)
	})
}

func discCover(px, py float64, p pt, rad float64) float64 {
	return smooth01(rad + 0.5 - math.Hypot(px-p.x, py-p.y))
}

func (c *auraCanvas) disc(p pt, rad, inten float64) {
	c.fill(p.x-rad-1, p.y-rad-1, p.x+rad+1, p.y+rad+1, inten, func(px, py float64) float64 { return discCover(px, py, p, rad) })
}

// moon: beleuchtete Scheibe = Kreis minus ein gleich großer Schattenkreis, um off nach links versetzt (Terminator);
// off = 2*rad ergibt den Vollmond, kleine Werte eine Sichel auf der rechten Seite
func (c *auraCanvas) moon(p pt, rad, off, inten float64) { c.moonDir(p, rad, off, math.Pi, inten) }

func ringPts(p pt, rad float64, n int) []pt {
	pts := make([]pt, n+1)
	for i := range pts {
		a := 2 * math.Pi * float64(i) / float64(n)
		pts[i] = pt{p.x + math.Cos(a)*rad, p.y + math.Sin(a)*rad}
	}
	return pts
}

// lobe: Umriss entlang der Achse y (0..l): links wl*prof(t), rechts wr*prof(t), die Achse biegt sich zu x = bend*t^2
func lobe(l, wl, wr, bend float64, prof func(t float64) float64) []pt {
	const n = 10
	pts := make([]pt, 0, 2*n+2)
	for i := 0; i <= n; i++ {
		t := float64(i) / n
		pts = append(pts, pt{bend*t*t - wl*prof(t), l * t})
	}
	for i := n; i >= 0; i-- {
		t := float64(i) / n
		pts = append(pts, pt{bend*t*t + wr*prof(t), l * t})
	}
	return pts
}

func leafProf(t float64) float64  { return math.Pow(math.Sin(math.Pi*t), 0.8) }
func flameProf(t float64) float64 { return math.Sin(math.Pi * math.Pow(t, 0.55)) }
func thornProf(t float64) float64 { return 1 - t }

// dropPts: Tropfen, Spitze oben (y = tip), runder Bauch um den Ursprung (Radius rad)
func dropPts(rad, tip float64) []pt {
	a0 := math.Pi/2 - math.Acos(rad/tip)
	pts := []pt{{0, tip}}
	for i := 0; i <= 14; i++ {
		a := a0 - float64(i)/14*(2*math.Pi-2*a0)
		pts = append(pts, pt{math.Cos(a) * rad, math.Sin(a) * rad})
	}
	return pts
}

func rot(pts []pt, a float64) []pt {
	out := make([]pt, len(pts))
	for i, p := range pts {
		out[i] = pt{p.x*math.Cos(a) - p.y*math.Sin(a), p.x*math.Sin(a) + p.y*math.Cos(a)}
	}
	return out
}

// spotAt: Punkt bei Anteil f (0..1) der Teilstrecke
func spotAt(seg []auraSpot, f float64) auraSpot { return seg[int(f*float64(len(seg)-1))] }

// put: gefülltes Motivstück (lokale Form, y nach außen) um a gedreht, mit Maßstab sc, auf Spot s
func (c *auraCanvas) put(s auraSpot, local []pt, a, sc float64, upright bool, inten float64) {
	c.poly(polyAt(s, sink(rot(local, a)), sc, upright), inten)
}

// motifInset: Motivstücke stehen um so viele Pixel (Maßstab 1) hinter dem Pfad, sonst ragen sie am Ring über den Anker
const motifInset = 6.0

func sink(pts []pt) []pt {
	out := make([]pt, len(pts))
	for i, p := range pts {
		out[i] = pt{p.x, p.y - motifInset}
	}
	return out
}

// line: Linie im gleichen lokalen System (Rippen, Facetten, Glyphen)
func (c *auraCanvas) line(s auraSpot, local []pt, a, sc float64, upright bool, w, inten float64) {
	c.stroke(polyAt(s, sink(rot(local, a)), sc, upright), constW(w*sc), w*sc+0.5, inten, 1)
}

// unit: Maßstab eines Motivstücks der Stufe k; Schicht-Formen lassen wegen der Maske (layerMask) nur gut einen Pixelstreifen
func (c *auraCanvas) unit(k int) float64 {
	if c.gap > 0 {
		return growth(k) * 1.3 * 0.34
	}
	return growth(k) * 1.3
}

// repeat: fn alle every Pfadpunkte (Max-Bilder)
func repeat(path []auraSpot, from, every int, fn func(s auraSpot, i int)) {
	for i, n := from, 0; i < len(path); i, n = i+every, n+1 {
		fn(path[i], n)
	}
}

// --- Bausteine der Motiv-Varianten (LT-783, Stile 2..5 in aura_styles_<art>.go) ---

// emb: gefülltes Emblem (lokale Form, y nach außen) um a gedreht, d Einheiten nach außen versetzt, Maßstab sc, auf Spot s
func (c *auraCanvas) emb(s auraSpot, local []pt, d, a, sc float64, upright bool, inten float64) {
	c.poly(polyAt(s, shift(rot(local, a), 0, d), sc, upright), inten)
}

// embLine: Linie im gleichen lokalen System wie emb
func (c *auraCanvas) embLine(s auraSpot, local []pt, d, a, sc float64, w, inten float64) {
	c.stroke(polyAt(s, shift(rot(local, a), 0, d), sc, false), constW(w*sc), w*sc+0.5, inten, 1)
}

func shift(pts []pt, dx, dy float64) []pt {
	out := make([]pt, len(pts))
	for i, p := range pts {
		out[i] = pt{p.x + dx, p.y + dy}
	}
	return out
}

// starPts: Stern mit n Zacken (Außenradius ro, Innenradius ri), erste Zacke zeigt nach y+
func starPts(n int, ro, ri float64) []pt {
	pts := make([]pt, 0, 2*n)
	for i := 0; i < 2*n; i++ {
		a := math.Pi/2 + float64(i)*math.Pi/float64(n)
		rad := ro
		if i%2 == 1 {
			rad = ri
		}
		pts = append(pts, pt{math.Cos(a) * rad, math.Sin(a) * rad})
	}
	return pts
}

// ellPts: Ellipse (Halbachsen a quer, b nach außen) als Umriss
func ellPts(a, b float64, n int) []pt {
	pts := make([]pt, n)
	for i := range pts {
		t := 2 * math.Pi * float64(i) / float64(n)
		pts[i] = pt{math.Cos(t) * a, math.Sin(t) * b}
	}
	return pts
}

// annulus: gefüllter Ring (Innenradius r0, Außenradius r1), das Loch bleibt dunkel
func (c *auraCanvas) annulus(p pt, r0, r1, inten float64) {
	c.fill(p.x-r1-1, p.y-r1-1, p.x+r1+1, p.y+r1+1, inten, func(px, py float64) float64 {
		return discCover(px, py, p, r1) * (1 - discCover(px, py, p, r0))
	})
}

// moonDir: Sichel wie moon, der Schattenkreis liegt in Richtung dir (Bildwinkel)
func (c *auraCanvas) moonDir(p pt, rad, off, dir, inten float64) {
	shadow := pt{p.x + math.Cos(dir)*off, p.y + math.Sin(dir)*off}
	c.fill(p.x-rad-1, p.y-rad-1, p.x+rad+1, p.y+rad+1, inten, func(px, py float64) float64 {
		return discCover(px, py, p, rad) * (1 - discCover(px, py, shadow, rad))
	})
}

// cut: löscht Hitze in einem Umriss (Negativform: Pupille, Rune in einer Platte); Bloom bleibt außen
func (c *auraCanvas) cut(pts []pt, keep float64) {
	x0, y0, x1, y1 := pts[0].x, pts[0].y, pts[0].x, pts[0].y
	for _, p := range pts {
		x0, x1, y0, y1 = math.Min(x0, p.x), math.Max(x1, p.x), math.Min(y0, p.y), math.Max(y1, p.y)
	}
	var tmp auraCanvas
	tmp.poly(pts, 1)
	for y := max(0, int(y0)-1); y <= min(auraSize-1, int(y1)+2); y++ {
		for x := max(0, int(x0)-1); x <= min(auraSize-1, int(x1)+2); x++ {
			i := y*auraSize + x
			c.h[i] *= 1 - (1-keep)*math.Min(1, tmp.h[i])
		}
	}
}

// band: Fläche zwischen Innenkante (d0) und Außenkante h(t) entlang der Teilstrecke (Kronen, Flammenwände)
func band(seg []auraSpot, d0 float64, h func(t float64) float64) []pt {
	inner := along(seg, func(int, float64) float64 { return d0 })
	outer := along(seg, func(_ int, t float64) float64 { return h(t) })
	for i := len(outer) - 1; i >= 0; i-- {
		inner = append(inner, outer[i])
	}
	return inner
}

// lensPts: Mandel (Auge, Blatt quer), Länge 2l entlang x, halbe Höhe h
func lensPts(l, h float64) []pt {
	var pts []pt
	for i := 0; i <= 12; i++ {
		t := float64(i)/6 - 1
		pts = append(pts, pt{t * l, h * (1 - t*t)})
	}
	for i := 11; i > 0; i-- {
		t := float64(i)/6 - 1
		pts = append(pts, pt{t * l, -h * (1 - t*t)})
	}
	return pts
}

// crescentPts: schmale Sichel (Hieb, Kralle), Länge 2l entlang x, Dicke w, nach y+ gewölbt
func crescentPts(l, w float64) []pt {
	var pts []pt
	for i := 0; i <= 12; i++ {
		t := float64(i)/6 - 1
		pts = append(pts, pt{t * l, w * (1 - t*t)})
	}
	for i := 11; i > 0; i-- {
		t := float64(i)/6 - 1
		pts = append(pts, pt{t * l, 0.35 * w * (1 - t*t)})
	}
	return pts
}

// ellRing: Ellipsen-Ring um p (Halbachsen a entlang dir, b quer, Strichstärke th), das Innere bleibt dunkel
func (c *auraCanvas) ellRing(p pt, dir, a, b, th, inten float64) {
	ca, sa, m := math.Cos(dir), math.Sin(dir), math.Max(a, b)+th+1
	c.fill(p.x-m, p.y-m, p.x+m, p.y+m, inten, func(px, py float64) float64 {
		x, y := (px-p.x)*ca+(py-p.y)*sa, -(px-p.x)*sa+(py-p.y)*ca
		rho := math.Hypot(x/a, y/b)
		return smooth01(th/2 + 0.5 - math.Abs(rho-1)*math.Min(a, b))
	})
}

// ribbon: Umriss um eine Mittellinie mit Breite w(t) (Tentakel, Ranken als Fläche)
func ribbon(center []pt, w func(t float64) float64) []pt {
	n := len(center)
	left, right := make([]pt, n), make([]pt, n)
	for i, p := range center {
		a, b := center[max(0, i-1)], center[min(n-1, i+1)]
		tan := math.Atan2(b.y-a.y, b.x-a.x)
		hw := w(float64(i)/float64(n-1)) / 2
		left[i] = pt{p.x - math.Sin(tan)*hw, p.y + math.Cos(tan)*hw}
		right[i] = pt{p.x + math.Sin(tan)*hw, p.y - math.Cos(tan)*hw}
	}
	for i := n - 1; i >= 0; i-- {
		left = append(left, right[i])
	}
	return left
}

// curl: Mittellinie (lokal, Start im Ursprung nach y+), die sich mit turn je Schritt einrollt
func curl(step, turn float64, n int) []pt {
	pts := []pt{{0, 0}}
	p, a := pt{}, math.Pi/2
	for j := 0; j < n; j++ {
		a += turn * 2 * float64(j) / float64(n*n) // Krümmung nimmt zur Spitze zu, zusammen etwa turn
		p = pt{p.x + math.Cos(a)*step, p.y + math.Sin(a)*step}
		pts = append(pts, p)
	}
	return pts
}
