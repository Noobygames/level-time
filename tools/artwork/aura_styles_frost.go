package main

import (
	"math"
	"math/rand"
)

// Frost: fünf Stile (Eissplitter, Schneeflocken, Eiszapfen, Frostrisse, Frostwind)
func init() {
	pal := auraPalette{rgb{0.2, 0.5, 0.9}, rgb{0.55, 0.88, 1}, rgb{0.95, 1, 1}}
	deep := auraPalette{rgb{0.1, 0.3, 0.85}, rgb{0.4, 0.75, 1}, rgb{0.92, 1, 1}}
	white := auraPalette{rgb{0.35, 0.65, 0.95}, rgb{0.75, 0.95, 1}, rgb{1, 1, 1}}
	auraStyleSets["Frost"] = func() []auraStyle {
		return []auraStyle{
			{"Frost", "Eissplitter", pal, frostShardPiece, frostShardMax},
			{"Frost", "Schneeflocken", white, frostFlakePiece, frostFlakeMax},
			{"Frost", "Eiszapfen", deep, frostIciclePiece, frostIcicleMax},
			{"Frost", "Frostrisse", pal, frostCrackPiece, frostCrackMax},
			{"Frost", "Frostwind", white, frostWindPiece, frostWindMax},
		}
	}
}

// frostShard: Kristall (Raute, länglich) am Fuß p in Richtung a, Länge l
func frostShard(c *auraCanvas, p pt, a, l float64) {
	w := l * 0.2
	n := a + math.Pi/2
	mid := pt{p.x + math.Cos(a)*l*0.35, p.y + math.Sin(a)*l*0.35}
	poly := []pt{p, {mid.x + math.Cos(n)*w, mid.y + math.Sin(n)*w}, {p.x + math.Cos(a)*l, p.y + math.Sin(a)*l},
		{mid.x - math.Cos(n)*w, mid.y - math.Sin(n)*w}, p}
	c.stroke(poly, constW(1.3), 1.6, 0.9, 1)
	c.stroke([]pt{p, poly[2]}, taper(1.4), 1.4, 0.6, 1)
}

// 1 Eissplitter: radial nach außen ragende Kristalle, je Stufe ein großer mit zwei kleinen
func frostShardPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	s := midSpot(seg)
	frostShard(c, s.p, s.n, 30*growth(k))
	for _, side := range []float64{-1, 1} {
		o := seg[len(seg)/2+int(side)*len(seg)/5]
		frostShard(c, o.p, o.n+side*0.3, (13+r.Float64()*5)*growth(k))
	}
}

func frostShardMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	for i := 6; i < len(path); i += 14 {
		frostShard(c, path[i].p, path[i].n+(r.Float64()-0.5)*0.4, 9+r.Float64()*6)
	}
}

// frostFlake: Schneeflocke mit sechs Armen und Seitenästen
func frostFlake(c *auraCanvas, p pt, rad float64) {
	for i := 0; i < 6; i++ {
		a := float64(i) * math.Pi / 3
		e := pt{p.x + math.Cos(a)*rad, p.y + math.Sin(a)*rad}
		c.stroke([]pt{p, e}, constW(1.3), 1.5, 0.9, 1)
		b := pt{p.x + math.Cos(a)*rad*0.6, p.y + math.Sin(a)*rad*0.6}
		c.stroke(ray(b, a-0.8, rad*0.35), constW(1.2), 1.2, 0.8, 1)
		c.stroke(ray(b, a+0.8, rad*0.35), constW(1.2), 1.2, 0.8, 1)
	}
}

// 2 Schneeflocken: je Stufe eine Flocke auf der Strecke (ein Stück je Stufe, wächst) und zwei Kristallpunkte daneben
func frostFlakePiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	s := midSpot(seg)
	frostFlake(c, s.out(6, 0), 15*growth(k))
	for _, i := range []int{len(seg) / 6, len(seg) * 5 / 6} {
		c.dot(seg[i].out(8, 0), 2, 0.9)
	}
}

func frostFlakeMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	for i := 8; i < len(path); i += 20 {
		frostFlake(c, path[i].out(13+r.Float64()*5, 0), 5)
	}
}

// 3 Eiszapfen: hängen aufrecht nach unten von einer dünnen Frostkante
func frostIciclePiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	c.stroke(along(seg, func(int, float64) float64 { return 0 }), taper(5), 5, 0.4, 0.5)
	for j := 0; j < 4; j++ {
		s := seg[(len(seg)-1)*(2*j+1)/8]
		l := (10 + 14*r.Float64()) * growth(k)
		tip := pt{s.p.x, s.p.y + l}
		c.stroke([]pt{s.p, tip}, func(t float64) float64 { return 5 * (1 - t) }, 5, 0.35, 0.4)
		c.stroke([]pt{s.p, tip}, func(t float64) float64 { return 2.2 * (1 - t) }, 2.2, 1, 1)
		c.dot(tip, 1.4, 0.9)
	}
}

func frostIcicleMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	c.stroke(along(path, func(int, float64) float64 { return 0 }), constW(10), 10, 0.14, 0)
	for i := 0; i < len(path); i += 8 {
		c.dot(path[i].p, 1.2, 0.8)
	}
}

// 4 Frostrisse: durchgehender gezackter Riss entlang der Form mit abzweigenden Rissen
func frostCrackPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	pts := coarse(along(seg, jagged(r, 5, 5)), 5)
	c.stroke(pts, constW(7), 7, 0.2, 0)
	c.stroke(pts, constW(2), 2, 1, 1)
	for j := 1; j < len(pts)-1; j++ {
		a := midSpot(seg).n + (r.Float64()-0.5)*1.6
		if j%2 == 0 {
			a += math.Pi
		}
		mid := []pt{pts[j], {pts[j].x + math.Cos(a)*6, pts[j].y + math.Sin(a)*6}, {pts[j].x + math.Cos(a+0.5)*13, pts[j].y + math.Sin(a+0.5)*13}}
		c.stroke(mid, taper2(1.6), 1.6, 0.8, 1)
	}
}

func frostCrackMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	c.stroke(along(path, func(int, float64) float64 { return 0 }), constW(18), 18, 0.12, 0)
	for i := 5; i < len(path); i += 10 {
		c.dot(path[i].out(r.Float64()*10-5, 0), 1.2, 0.8)
	}
}

// 5 Frostwind: eingerollte Wirbel entlang der Strecke, tangential
func frostWindPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	for f := 0; f < 3; f++ {
		off := float64(f)*7 - 4
		pts := along(seg, func(i int, t float64) float64 { return off + 4*math.Sin(t*math.Pi*2+float64(f)) })
		c.stroke(pts, taper(3), 3, 0.7-0.12*float64(f), 1)
	}
	s := seg[len(seg)*3/4]
	var curl []pt // Wirbel am Ende des Bandes
	for i := 0; i <= 12; i++ {
		a := float64(i) * 0.5
		rad := 1.5 + float64(i)*0.55
		curl = append(curl, s.out(8+math.Sin(a)*rad, math.Cos(a)*rad))
	}
	c.stroke(curl, taper2(2), 2, 0.8, 1)
}

func frostWindMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	c.stroke(along(path, func(int, float64) float64 { return 1 }), constW(12), 12, 0.14, 0)
	for i := 6; i < len(path); i += 18 {
		s := path[i]
		c.stroke([]pt{s.out(9, -4), s.out(12, 4)}, taper2(1.4), 1.4, 0.9, 1)
		c.dot(s.out(12, 4), 1.6, 1)
	}
}
