package main

import (
	"bytes"
	"encoding/binary"
	"image"
	"image/color"
	"math"
	"testing"
)

func TestIconIsTransparentAroundTheWatch(t *testing.T) {
	icon := render(iconSize, iconStyle)
	if a := icon.NRGBAAt(0, 0).A; a != 0 {
		t.Errorf("Ecke sollte transparent sein, Alpha = %d", a)
	}
	if a := icon.NRGBAAt(iconSize/2, iconSize*9/16).A; a != 255 {
		t.Errorf("Mitte sollte deckend sein, Alpha = %d", a)
	}
}

func TestLogoHasNoTransparency(t *testing.T) {
	logo := render(32, logoStyle)
	if a := logo.NRGBAAt(0, 0).A; a != 255 {
		t.Errorf("Logo-Hintergrund sollte deckend sein, Alpha = %d", a)
	}
}

func TestWriteTGA(t *testing.T) {
	icon := render(8, iconStyle)
	var buf bytes.Buffer
	if err := writeTGA(&buf, icon); err != nil {
		t.Fatal(err)
	}
	data := buf.Bytes()
	if len(data) != 18+8*8*4 {
		t.Fatalf("Größe = %d", len(data))
	}
	if data[2] != 2 || data[16] != 32 || data[17] != 0x08 {
		t.Errorf("Header = %v", data[:18])
	}
	if w, h := binary.LittleEndian.Uint16(data[12:]), binary.LittleEndian.Uint16(data[14:]); w != 8 || h != 8 {
		t.Errorf("Maße = %dx%d", w, h)
	}
}

func TestGoalArtwork(t *testing.T) {
	if a := renderGoal(32, logoStyle).NRGBAAt(0, 0).A; a != 255 {
		t.Errorf("Logo-Hintergrund sollte deckend sein, Alpha = %d", a)
	}
	if a := renderGoal(iconSize, iconStyle).NRGBAAt(0, 0).A; a != 0 {
		t.Errorf("Icon-Ecke sollte transparent sein, Alpha = %d", a)
	}
}

func TestGlintIsBrightInTheMiddleAndTransparentAtTheEdges(t *testing.T) {
	glint := renderGlint(glintSize)
	if a := glint.NRGBAAt(glintSize/2, glintSize/2).A; a != 255 {
		t.Errorf("Mitte sollte voll hell sein, Alpha = %d", a)
	}
	for _, p := range [][2]int{{0, 0}, {glintSize - 1, 0}, {0, glintSize / 2}, {glintSize / 2, glintSize - 1}} {
		if a := glint.NRGBAAt(p[0], p[1]).A; a != 0 {
			t.Errorf("Rand %v sollte transparent sein, Alpha = %d", p, a)
		}
	}
	// Strahl: auf der Achse heller als daneben
	if on, off := glint.NRGBAAt(glintSize*3/4, glintSize/2).A, glint.NRGBAAt(glintSize*3/4, glintSize/2+8).A; on <= off {
		t.Errorf("Strahl fehlt: auf der Achse %d, daneben %d", on, off)
	}
}

func TestBarTextures(t *testing.T) {
	for name, brightness := range barKinds {
		bar := renderBar(brightness)
		if bar.Bounds().Dx() != barTextureWidth || bar.Bounds().Dy() != barTextureHeight {
			t.Errorf("%s: falsche Größe %v", name, bar.Bounds())
		}
		if a := bar.NRGBAAt(0, barTextureHeight/2).A; a != 255 {
			t.Errorf("%s: nicht deckend (%d)", name, a)
		}
	}
	smooth := renderBar(barKinds["BarSmooth"])
	if top, bottom := smooth.NRGBAAt(0, 0).R, smooth.NRGBAAt(0, barTextureHeight-1).R; top <= bottom {
		t.Errorf("BarSmooth: oben %d nicht heller als unten %d", top, bottom)
	}
}

func TestWheelSliceCoversOneTwelfthPointingUp(t *testing.T) {
	slice := renderWheelSlice(wheelSliceSize)
	mid := wheelSliceSize / 2
	if a := slice.NRGBAAt(mid, wheelSliceSize/4).A; a != 255 {
		t.Errorf("oben in der Mitte sollte deckend sein, Alpha = %d", a)
	}
	for _, p := range [][2]int{{mid, wheelSliceSize * 3 / 4}, {wheelSliceSize / 4, mid}, {0, 0}, {mid, 0}} {
		if a := slice.NRGBAAt(p[0], p[1]).A; a != 0 {
			t.Errorf("(%d,%d) sollte transparent sein, Alpha = %d", p[0], p[1], a)
		}
	}
	covered := 0.0
	for y := 0; y < wheelSliceSize; y++ {
		for x := 0; x < wheelSliceSize; x++ {
			covered += float64(slice.NRGBAAt(x, y).A) / 255
		}
	}
	half := float64(wheelSliceSize) / 2
	want := math.Pi * wheelRadius * wheelRadius * half * half / wheelSlices
	if math.Abs(covered-want)/want > 0.05 {
		t.Errorf("Fläche = %.0f, erwartet etwa %.0f", covered, want)
	}
}

func TestWheelPointerPointsDown(t *testing.T) {
	pointer := renderWheelPointer(wheelPointerSize)
	top := pointer.NRGBAAt(wheelPointerSize/4, wheelPointerSize/8).A
	bottom := pointer.NRGBAAt(wheelPointerSize/4, wheelPointerSize*7/8).A
	if top == 0 || bottom != 0 {
		t.Errorf("oben breit, unten spitz erwartet: oben %d, unten %d", top, bottom)
	}
}

// RLE-TGA entpackt wieder genau die Pixel von writeTGA (Läufe, Rohpakete, Zeilenenden, 128er-Grenze)
func TestWriteTGARLE(t *testing.T) {
	img := image.NewNRGBA(image.Rect(0, 0, 300, 3))
	for x := 0; x < 300; x++ {
		img.SetNRGBA(x, 1, color.NRGBA{uint8(x), uint8(x / 2), 7, 255}) // lauter Einzelpixel
		if x%3 == 0 {
			img.SetNRGBA(x, 2, color.NRGBA{9, 9, 9, 128})
		}
	}
	var raw, rle bytes.Buffer
	if err := writeTGA(&raw, img); err != nil {
		t.Fatal(err)
	}
	if err := writeTGARLE(&rle, bleedColor(img)); err != nil { // writeTGA bleedet die Farbe selbst
		t.Fatal(err)
	}
	data := rle.Bytes()
	if data[2] != 10 || data[16] != 32 || data[17] != 0x08 {
		t.Fatalf("Header = %v", data[:18])
	}
	var pixels []byte
	for i := 18; i < len(data); {
		count := int(data[i]&0x7f) + 1
		if data[i]&0x80 != 0 {
			for n := 0; n < count; n++ {
				pixels = append(pixels, data[i+1:i+5]...)
			}
			i += 5
		} else {
			pixels = append(pixels, data[i+1:i+1+count*4]...)
			i += 1 + count*4
		}
	}
	if !bytes.Equal(pixels, raw.Bytes()[18:]) {
		t.Fatal("entpackte Pixel weichen ab")
	}
	if rle.Len() >= raw.Len() {
		t.Errorf("RLE nicht kleiner: %d >= %d", rle.Len(), raw.Len())
	}
}

// Dilation: durchsichtige Pixel erben die Farbe der Kante, Alpha bleibt (sonst dunkler Saum beim Skalieren)
func TestBleedColor(t *testing.T) {
	img := image.NewNRGBA(image.Rect(0, 0, 32, 32))
	img.SetNRGBA(16, 16, color.NRGBA{200, 100, 50, 255})
	out := bleedColor(img)
	if c := out.NRGBAAt(2, 2); c.A != 0 || c.R != 200 || c.G != 100 || c.B != 50 {
		t.Errorf("Pixel (2,2) = %v, erwartet Farbe 200/100/50 bei Alpha 0", c)
	}
	if out.NRGBAAt(16, 16) != img.NRGBAAt(16, 16) {
		t.Error("sichtbarer Pixel verändert")
	}
}
