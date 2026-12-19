package main

import (
	"encoding/binary"
	"image"
	"image/color"
	"io"
)

// writeTGA schreibt ein unkomprimiertes 32-Bit-TGA mit Alphakanal, wie es alle WoW-Clients laden.
// Zeilen von unten nach oben (TGA-Standard), Kantenlängen sollten Zweierpotenzen sein.
func writeTGA(w io.Writer, img *image.NRGBA) error {
	img = bleedColor(img)
	bounds := img.Bounds()
	width, height := bounds.Dx(), bounds.Dy()

	header := make([]byte, 18)
	header[2] = 2 // unkomprimiert, Truecolor
	binary.LittleEndian.PutUint16(header[12:], uint16(width))
	binary.LittleEndian.PutUint16(header[14:], uint16(height))
	header[16] = 32   // Bit pro Pixel
	header[17] = 0x08 // 8 Bit Alpha, Ursprung unten links
	if _, err := w.Write(header); err != nil {
		return err
	}

	row := make([]byte, width*4)
	for y := height - 1; y >= 0; y-- {
		for x := 0; x < width; x++ {
			c := img.NRGBAAt(bounds.Min.X+x, bounds.Min.Y+y)
			row[x*4+0] = c.B
			row[x*4+1] = c.G
			row[x*4+2] = c.R
			row[x*4+3] = c.A
		}
		if _, err := w.Write(row); err != nil {
			return err
		}
	}
	return nil
}

// writeTGARLE schreibt wie writeTGA, aber lauflängenkodiert (TGA-Typ 10): gleiche Pixel in Folge werden zu einem
// Paket, die vielen durchsichtigen Flächen der Aura-Sprites schrumpfen so fast ganz weg (verlustfrei). Pakete enden an
// jedem Zeilenende (Spezifikation empfiehlt das, manche Leser brauchen es).
func writeTGARLE(w io.Writer, img *image.NRGBA) error {
	bounds := img.Bounds()
	width, height := bounds.Dx(), bounds.Dy()

	header := make([]byte, 18)
	header[2] = 10 // RLE, Truecolor
	binary.LittleEndian.PutUint16(header[12:], uint16(width))
	binary.LittleEndian.PutUint16(header[14:], uint16(height))
	header[16] = 32
	header[17] = 0x08
	if _, err := w.Write(header); err != nil {
		return err
	}

	const maxRun = 128
	pixel := func(x, y int) [4]byte {
		c := img.NRGBAAt(bounds.Min.X+x, bounds.Min.Y+y)
		return [4]byte{c.B, c.G, c.R, c.A}
	}
	var out []byte
	for y := height - 1; y >= 0; y-- {
		for x := 0; x < width; {
			p := pixel(x, y)
			run := 1
			for x+run < width && run < maxRun && pixel(x+run, y) == p {
				run++
			}
			if run > 1 {
				out = append(out, byte(0x80|(run-1)), p[0], p[1], p[2], p[3])
				x += run
				continue
			}
			// Rohpaket: bis zum nächsten Paar gleicher Pixel
			start := x
			for x < width && x-start < maxRun && (x+1 >= width || pixel(x, y) != pixel(x+1, y)) {
				x++
			}
			if x == start { // Einzelpixel vor einer Wiederholung am Paketende
				x++
			}
			out = append(out, byte(x-start-1))
			for i := start; i < x; i++ {
				q := pixel(i, y)
				out = append(out, q[:]...)
			}
		}
	}
	_, err := w.Write(out)
	return err
}

// bleedPasses: so viele Pixel breit wird die Farbe der Kante in den durchsichtigen Bereich verlängert
const bleedPasses = 8

// bleedColor gibt eine Kopie zurück, in der Pixel mit Alpha 0 die Farbe des nächsten sichtbaren Nachbarn tragen
// (Dilation; Alpha bleibt). Sonst mischt der Client beim Skalieren Schwarz in die Kante: dunkler Saum. Was weiter
// als bleedPasses von jedem Bild entfernt liegt, bekommt den Mittelwert der sichtbaren Pixel.
func bleedColor(img *image.NRGBA) *image.NRGBA {
	out := image.NewNRGBA(img.Bounds())
	copy(out.Pix, img.Pix)
	b := out.Bounds()
	filled := make([]bool, b.Dx()*b.Dy())
	var sr, sg, sb, n int
	for y := 0; y < b.Dy(); y++ {
		for x := 0; x < b.Dx(); x++ {
			if c := out.NRGBAAt(b.Min.X+x, b.Min.Y+y); c.A > 0 {
				filled[y*b.Dx()+x] = true
				sr, sg, sb, n = sr+int(c.R), sg+int(c.G), sb+int(c.B), n+1
			}
		}
	}
	if n == 0 {
		return out
	}
	w, h := b.Dx(), b.Dy()
	for pass := 0; pass < bleedPasses; pass++ {
		next := append([]bool(nil), filled...)
		for y := 0; y < h; y++ {
			for x := 0; x < w; x++ {
				if filled[y*w+x] {
					continue
				}
				var r, g, bl, k int
				for _, d := range [][2]int{{-1, 0}, {1, 0}, {0, -1}, {0, 1}} {
					nx, ny := x+d[0], y+d[1]
					if nx >= 0 && ny >= 0 && nx < w && ny < h && filled[ny*w+nx] {
						c := out.NRGBAAt(b.Min.X+nx, b.Min.Y+ny)
						r, g, bl, k = r+int(c.R), g+int(c.G), bl+int(c.B), k+1
					}
				}
				if k > 0 {
					out.SetNRGBA(b.Min.X+x, b.Min.Y+y, color.NRGBA{uint8(r / k), uint8(g / k), uint8(bl / k), 0})
					next[y*w+x] = true
				}
			}
		}
		filled = next
	}
	avg := color.NRGBA{uint8(sr / n), uint8(sg / n), uint8(sb / n), 0}
	for y := 0; y < h; y++ {
		for x := 0; x < w; x++ {
			if !filled[y*w+x] {
				out.SetNRGBA(b.Min.X+x, b.Min.Y+y, avg)
			}
		}
	}
	return out
}
