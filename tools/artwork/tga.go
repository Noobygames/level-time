package main

import (
	"encoding/binary"
	"image"
	"io"
)

// writeTGA schreibt ein unkomprimiertes 32-Bit-TGA mit Alphakanal, wie es alle WoW-Clients laden.
// Zeilen von unten nach oben (TGA-Standard), Kantenlängen sollten Zweierpotenzen sein.
func writeTGA(w io.Writer, img *image.NRGBA) error {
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
