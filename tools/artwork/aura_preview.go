package main

import (
	"fmt"
	"image"
	"image/color"
	"image/png"
	"math"
	"os"
	"path/filepath"
)

// Vorschau der Aura-Sprites (`-aura-preview Ordner`): pro Thema ein PNG, je Layout (Ring, Top, Sides) eine Zeile mit
// Stufe 1..5 kumulativ, Max (auf Stufe 5) und in der ersten Zeile Proc, auf spielähnlichem grau-blauem Grund,
// Blend-Modus ADD, mit Platzhalter-Figur in der Mitte. Die Platzierung ist die von Lua (AuraSprites.lua, siehe
// auraLayouts in aura.go). Nur eine Prüfhilfe, nicht im Repo ablegen.
func runAuraPreview(dir string) error {
	const cols = 7
	for _, th := range auraThemes() {
		motifs := []*image.NRGBA{renderMotif(th, 0), renderMotif(th, 1)}
		wreaths := map[string]*image.NRGBA{"Max": renderWreath(th, false), "Arc": renderWreath(th, true)}
		out := image.NewNRGBA(image.Rect(0, 0, auraSize*cols, auraSize*len(auraLayouts)))
		for row, layout := range auraLayouts {
			for col := 0; col < cols; col++ {
				cell := image.Rect(col*auraSize, row*auraSize, (col+1)*auraSize, (row+1)*auraSize)
				drawPreviewBackground(out, cell.Min.X, cell.Min.Y)
				switch {
				case col < 5:
					placeSteps(out, cell, motifs, layout, col+1)
				case col == 5:
					placeSteps(out, cell, motifs, layout, 5)
					for _, w := range layout.wreaths {
						placeWreath(out, cell, wreaths[w.file], w.rot)
					}
				case row == 0:
					for i, ang := range auraProcAngles {
						placeSprite(out, cell, motifs[auraVariant(0, i)], ang, auraProcScale)
					}
				}
			}
		}
		path := filepath.Join(dir, th.key+".png")
		if err := writeFile(path, func(f *os.File) error { return png.Encode(f, out) }); err != nil {
			return err
		}
		fmt.Println("Aura-Vorschau:", path)
	}
	return nil
}

func placeSteps(out *image.NRGBA, cell image.Rectangle, motifs []*image.NRGBA, layout auraLayout, upTo int) {
	for k := 1; k <= upTo; k++ {
		for j, ang := range layout.steps[k-1] {
			placeSprite(out, cell, motifs[auraVariant(k, j)], ang, 1)
		}
	}
}

// placeSprite: Motivbild bei Winkel ang (Grad, mathematisch) im Abstand auraMotifRadius, um (ang - 90) Grad gedreht
// (gegen den Uhrzeigersinn), bilinear abgetastet, additiv.
func placeSprite(out *image.NRGBA, cell image.Rectangle, sprite *image.NRGBA, ang, scale float64) {
	rad := ang * math.Pi / 180
	cx, cy := auraCenter+auraMotifRadius*math.Cos(rad), auraCenter-auraMotifRadius*math.Sin(rad)
	rot := (ang - 90) * math.Pi / 180
	sin, cos := math.Sincos(rot)
	half := auraMotifSize / 2 * scale * 1.5
	for y := int(cy - half); y <= int(cy+half); y++ {
		for x := int(cx - half); x <= int(cx+half); x++ {
			if x < 0 || y < 0 || x >= auraSize || y >= auraSize {
				continue
			}
			dx, dy := (float64(x)+0.5-cx)/scale, (float64(y)+0.5-cy)/scale
			// Umkehrung der Drehung gegen den Uhrzeigersinn (y zeigt nach unten)
			u, v := dx*cos-dy*sin+auraMotifSize/2, dx*sin+dy*cos+auraMotifSize/2
			addPixel(out, cell.Min.X+x, cell.Min.Y+y, sampleBilinear(sprite, u, v))
		}
	}
}

// placeWreath: Kranzbild auf 256 gestreckt, um rot Grad gedreht (gegen den Uhrzeigersinn)
func placeWreath(out *image.NRGBA, cell image.Rectangle, wreath *image.NRGBA, rot float64) {
	sin, cos := math.Sincos(rot * math.Pi / 180)
	for y := 0; y < auraSize; y++ {
		for x := 0; x < auraSize; x++ {
			dx, dy := float64(x)+0.5-auraCenter, float64(y)+0.5-auraCenter
			u, v := (dx*cos-dy*sin)/2+auraMotifSize/2, (dx*sin+dy*cos)/2+auraMotifSize/2
			addPixel(out, cell.Min.X+x, cell.Min.Y+y, sampleBilinear(wreath, u, v))
		}
	}
}

func sampleBilinear(img *image.NRGBA, u, v float64) color.NRGBA {
	u, v = u-0.5, v-0.5
	x0, y0 := int(math.Floor(u)), int(math.Floor(v))
	fx, fy := u-float64(x0), v-float64(y0)
	var r, g, b, a float64
	for i := 0; i < 4; i++ {
		dx, dy := i&1, i>>1
		w := (1-fx)*(1-float64(dx)) + fx*float64(dx)
		w *= (1-fy)*(1-float64(dy)) + fy*float64(dy)
		x, y := x0+dx, y0+dy
		if x < 0 || y < 0 || x >= img.Bounds().Dx() || y >= img.Bounds().Dy() {
			continue
		}
		p := img.NRGBAAt(x, y)
		pa := float64(p.A) * w
		r, g, b, a = r+float64(p.R)*pa, g+float64(p.G)*pa, b+float64(p.B)*pa, a+pa
	}
	if a == 0 {
		return color.NRGBA{}
	}
	return color.NRGBA{uint8(r/a + 0.5), uint8(g/a + 0.5), uint8(b/a + 0.5), uint8(a + 0.5)}
}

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
