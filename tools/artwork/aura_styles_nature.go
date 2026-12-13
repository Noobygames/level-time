package main

import (
	"math"
	"math/rand"
)

// Natur: fünf Stile (Rankenwuchs, Dornenring, Blütenkranz, Windblätter, Irrlichter)
func init() {
	green := auraPalette{rgb{0.1, 0.55, 0.12}, rgb{0.4, 0.85, 0.25}, rgb{0.9, 1, 0.7}}
	thorn := auraPalette{rgb{0.25, 0.5, 0.08}, rgb{0.65, 0.85, 0.2}, rgb{1, 1, 0.75}}
	bloom := auraPalette{rgb{0.75, 0.3, 0.45}, rgb{1, 0.65, 0.65}, rgb{1, 1, 0.85}}
	wind := auraPalette{rgb{0.1, 0.5, 0.35}, rgb{0.5, 0.95, 0.6}, rgb{0.95, 1, 0.9}}
	wisp := auraPalette{rgb{0.15, 0.55, 0.3}, rgb{0.6, 1, 0.5}, rgb{1, 1, 0.8}}
	auraStyleSets["Nature"] = func() []auraStyle {
		return []auraStyle{
			{"Nature", "Rankenwuchs", green, natureVinePiece, natureVineMax},
			{"Nature", "Dornenring", thorn, natureThornPiece, natureThornMax},
			{"Nature", "Blütenkranz", bloom, natureBloomPiece, natureBloomMax},
			{"Nature", "Windblätter", wind, natureWindPiece, natureWindMax},
			{"Nature", "Irrlichter", wisp, natureWispPiece, natureWispMax},
		}
	}
}

// natureLeaf: ein Blatt von p in Richtung a (leicht gebogen), Länge l, Breite w, mit Mittelrippe
func natureLeaf(c *auraCanvas, p pt, a, l, w float64) {
	mid := pt{p.x + math.Cos(a+0.25)*l*0.5, p.y + math.Sin(a+0.25)*l*0.5}
	tip := pt{p.x + math.Cos(a)*l, p.y + math.Sin(a)*l}
	c.stroke([]pt{p, mid, tip}, func(t float64) float64 { return w * math.Sin(math.Pi*math.Pow(t, 0.8)) }, w, 0.75, 0.6)
	c.stroke([]pt{p, mid, tip}, constW(0.9), 1, 0.7, 1)
}

// 1 Rankenwuchs: durchgehende Ranke mit wechselständigen Blättern, Blätter wachsen mit der Stufe, Ende rollt sich ein
func natureVinePiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	off := func(i int, t float64) float64 { return 5 * math.Sin(seg[i].t*32) }
	c.stroke(along(seg, off), constW(3.2), 3.2, 0.8, 0.8)
	for j := 0; j < 3; j++ {
		i := (len(seg) - 1) * (2*j + 1) / 6
		s := seg[i]
		side := sgn(j + k)
		natureLeaf(c, s.out(off(i, 0), 0), s.n+side*0.85, (14+2*float64(k))*growth(k), 8*growth(k))
	}
	e := seg[len(seg)-1]
	curl := []pt{e.out(off(len(seg)-1, 0), 0)}
	for j := 1; j <= 5; j++ { // Einrollen
		a := e.n + float64(j)*0.9
		curl = append(curl, pt{curl[j-1].x + math.Cos(a)*(4.5-0.6*float64(j)), curl[j-1].y + math.Sin(a)*(4.5-0.6*float64(j))})
	}
	c.stroke(curl, taper2(1.6), 2, 0.8, 1)
}

func natureVineMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	c.stroke(along(path, func(int, float64) float64 { return 0 }), constW(10), 10, 0.1, 0)
	for i := 10; i < len(path); i += 25 { // Knospen
		c.dot(path[i].out(11, 0), 2.2, 0.85)
	}
}

// 2 Dornenring: dünner Grundring, je Stufe vier radiale Dornen mit Widerhaken; die Stufen unterscheiden sich in der Länge
func natureThornPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	c.stroke(along(seg, func(int, float64) float64 { return 0 }), constW(2), 2, 0.6, 1)
	for j := 0; j < 4; j++ {
		s := seg[(len(seg)-1)*(2*j+1)/8]
		l := (11 + 9*float64(j%2)) * growth(k)
		c.stroke(ray(s.p, s.n, l), taper2(4.2), 4.2, 0.9, 1)
		hook := s.out(l*0.4, 0)
		c.stroke(ray(hook, s.n+sgn(j)*0.9, l*0.35), taper2(2.2), 2.2, 0.8, 1)
	}
}

func natureThornMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	for i := 6; i < len(path); i += 12 { // lange Dornen außen zwischen den kurzen
		s := path[i]
		c.stroke(ray(s.out(2, 0), s.n, 14+r.Float64()*6), taper2(2), 2, 0.9, 1)
	}
	c.stroke(along(path, func(int, float64) float64 { return 0 }), constW(9), 9, 0.1, 0)
}

// 3 Blütenkranz: je Stufe eine einzelne Blüte, die Zahl der geöffneten Blütenblätter wächst mit der Stufe (k+1)
func natureBloomPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	s := midSpot(seg)
	c.dot(s.p, 16, 0.14)
	n := k + 1
	for j := 0; j < n; j++ {
		a := s.n + 2*math.Pi*float64(j)/float64(n)
		c.stroke(ray(s.p, a, 17), taper(7), 7, 0.8, 0.6)
	}
	c.dot(s.p, 2.6, 1)
}

func natureBloomMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	for i := 8; i < len(path); i += 20 { // fallende Blütenblätter
		s := path[i]
		natureLeaf(c, s.out(14, 0), s.n+r.Float64()*2-1, 6, 3)
	}
}

// 4 Windblätter: tangential fliegende Blätter mit Wirbelstreifen, mehrere kleine je Stufe
func natureWindPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	for j := 0; j < 3; j++ {
		s := seg[(len(seg)-1)*(2*j+1)/6]
		d := (j - 1) * 9
		base := s.out(float64(d), 0)
		streak := []pt{s.out(float64(d), -16), s.out(float64(d)+3, -8), base}
		c.stroke(streak, taper2(1.3), 1.6, 0.55, 1)
		natureLeaf(c, base, s.tangent()+sgn(j)*0.5, 16*growth(k), 7)
	}
}

func natureWindMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	for i := 0; i+30 < len(path); i += 40 { // lange Wirbelbahnen
		pts := along(path[i:i+30], func(j int, t float64) float64 { return 16 + 6*math.Sin(t*2*math.Pi) })
		c.stroke(pts, taper(2), 2, 0.6, 1)
	}
}

// 5 Irrlichter: kleine Leuchtkugeln mit Schweif (Glühwürmchen), Zahl und Größe wachsen mit der Stufe
func natureWispPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	n := 1 + k/2
	for j := 0; j < n; j++ {
		s := seg[(len(seg)-1)*(2*j+1)/(2*n)]
		p := s.out(float64(j%2)*9-4, 0)
		rad := (3 + float64(k)*0.5) * (1 - 0.15*float64(j%2))
		tail := []pt{p, {p.x - math.Cos(s.n+0.6)*14, p.y - math.Sin(s.n+0.6)*14}, {p.x - math.Cos(s.n+1.2)*24, p.y - math.Sin(s.n+1.2)*24}}
		c.stroke(tail, taper2(rad*0.9), rad, 0.35, 0.3)
		c.dot(p, rad*2.3, 0.18)
		c.dot(p, rad, 1)
	}
}

func natureWispMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	for i := 3; i < len(path); i += 9 { // Funkenstaub
		c.dot(path[i].out(6+r.Float64()*16, (r.Float64()-0.5)*8), 0.9+r.Float64(), 0.7)
	}
}
