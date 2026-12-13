// Artwork erzeugt das CurseForge-Logo (PNG) und das Addon-Icon (TGA) aus derselben Zeichnung.
// Aufruf über "make artwork".
package main

import (
	"flag"
	"fmt"
	"image"
	"image/png"
	"os"
	"path/filepath"
)

const (
	logoSize = 512
	iconSize = 64 // Zweierpotenz für WoW; angezeigt werden ca. 16-20 px
)

func main() {
	logoPath := flag.String("logo", "curseforge/logo.png", "Ziel für das CurseForge-Logo (PNG)")
	iconPath := flag.String("icon", "Media/Icon.tga", "Ziel für das Addon-Icon (TGA)")
	previewPath := flag.String("preview", "", "Optional: Icon zusätzlich als PNG zum Ansehen")
	goalLogoPath := flag.String("goal-logo", "curseforge/streamgoal/logo.png", "Ziel für das Level-Time-Goals-Logo (PNG)")
	goalIconPath := flag.String("goal-icon", "StreamGoal/Media/Icon.tga", "Ziel für das Level-Time-Goals-Icon (TGA)")
	battleLogoPath := flag.String("battle-logo", "curseforge/battletime/logo.png", "Ziel für das Battle-Time-Logo (PNG)")
	battleIconPath := flag.String("battle-icon", "BattleTime/Media/Icon.tga", "Ziel für das Battle-Time-Icon (TGA)")
	coreLogoPath := flag.String("core-logo", "curseforge/core/logo.png", "Ziel für das Logo von Level Time Core (PNG)")
	cooldownIconPath := flag.String("cooldown-icon", "CooldownTime/Media/Icon.tga", "Ziel für das Cooldown-Time-Icon (TGA)")
	cooldownLogoPath := flag.String("cooldown-logo", "curseforge/cooldowntime/logo.png", "Ziel für das Cooldown-Time-Logo (PNG)")
	cooldownCoreLogoPath := flag.String("cooldown-core-logo", "curseforge/cooldowntimecore/logo.png", "Ziel für das Logo von Cooldown Time Core (PNG)")
	shamanLogoPath := flag.String("shaman-logo", "curseforge/shamantimeforever/logo.png", "Ziel für das Shaman-Time-Forever-Logo (PNG)")
	glintPath := flag.String("glint", "Media/Glint.tga", "Ziel für das Funkeln der Beute-Glitzer (TGA)")
	barsDir := flag.String("bars", "Media", "Ordner für die Balkentexturen (TGA)")
	wheelDir := flag.String("wheel", "StreamGoal/Media", "Ordner für die Teile des Glücksrads von Level Time Goals (TGA)")
	sparklesDir := flag.String("sparkles", "Media", "Ordner für die Beute-Glitzer-Effekttexturen (TGA)")
	sparklePreview := flag.String("sparkle-preview", "", "Nur: Kontaktbogen der Glitzer-Stile als PNG schreiben (Prüfhilfe, nicht im Repo ablegen)")
	aurasDir := flag.String("auras", "CooldownTime_Core/Media/Auras", "Ordner für die Aura-Sprites von Cooldown Time (TGA)")
	auraData := flag.String("aura-data", "CooldownTime_Core/UI/AuraStyleData.lua", "Lua-Datei mit der Lage der Aura-Sprites (wird erzeugt)")
	aurasOnly := flag.Bool("auras-only", false, "Nur die Aura-Sprites und ihre Lua-Daten schreiben (Logos usw. bleiben unberührt)")
	auraStyles := flag.String("aura-styles", "", "Nur: Stil-Vorschläge der Stapel-Auren als PNG je Schadensart in diesen Ordner schreiben (Prüfhilfe)")
	auraAtlas := flag.String("aura-atlas", "", "Nur: Atlas-PNGs der Stil-Vorschläge (Schichten ohne Hintergrund) für die animierte Vorschau")
	flag.Parse()

	if *auraAtlas != "" {
		if err := runAuraAtlas(*auraAtlas); err != nil {
			fmt.Fprintln(os.Stderr, "Fehler:", err)
			os.Exit(1)
		}
		return
	}

	if *aurasOnly {
		if err := runAuras(*aurasDir, *auraData); err != nil {
			fmt.Fprintln(os.Stderr, "Fehler:", err)
			os.Exit(1)
		}
		return
	}
	if *auraStyles != "" {
		if err := runAuraStyles(*auraStyles); err != nil {
			fmt.Fprintln(os.Stderr, "Fehler:", err)
			os.Exit(1)
		}
		return
	}

	if *sparklePreview != "" {
		if err := runSparklePreview(*sparklePreview); err != nil {
			fmt.Fprintln(os.Stderr, "Fehler:", err)
			os.Exit(1)
		}
		return
	}

	if err := run(*logoPath, *iconPath, *previewPath); err != nil {
		fmt.Fprintln(os.Stderr, "Fehler:", err)
		os.Exit(1)
	}
	if err := runGoal(*goalLogoPath, *goalIconPath); err != nil {
		fmt.Fprintln(os.Stderr, "Fehler:", err)
		os.Exit(1)
	}
	if err := writeLogo("Battle-Time-Logo", *battleLogoPath, renderBattle(logoSize, logoStyle)); err != nil {
		fmt.Fprintln(os.Stderr, "Fehler:", err)
		os.Exit(1)
	}
	if err := writeFile(*battleIconPath, func(f *os.File) error { return writeTGA(f, renderBattle(iconSize, iconStyle)) }); err != nil {
		fmt.Fprintln(os.Stderr, "Fehler:", err)
		os.Exit(1)
	}
	ctIcon := renderCooldown(iconSize, iconStyle, cooldownTimeIcon)
	if err := writeFile(*cooldownIconPath, func(f *os.File) error { return writeTGA(f, ctIcon) }); err != nil {
		fmt.Fprintln(os.Stderr, "Fehler:", err)
		os.Exit(1)
	}
	if err := writeLogo("Core-Logo", *coreLogoPath, renderCore(logoSize, logoStyle)); err != nil {
		fmt.Fprintln(os.Stderr, "Fehler:", err)
		os.Exit(1)
	}
	for _, logo := range []struct {
		name, path string
		icon       cooldownIcon
	}{
		{"Cooldown-Time-Logo", *cooldownLogoPath, cooldownTimeIcon},
		{"Cooldown-Time-Core-Logo", *cooldownCoreLogoPath, cooldownCoreIcon},
		{"Shaman-Time-Forever-Logo", *shamanLogoPath, shamanTimeIcon},
	} {
		if err := writeLogo(logo.name, logo.path, renderCooldown(logoSize, logoStyle, logo.icon)); err != nil {
			fmt.Fprintln(os.Stderr, "Fehler:", err)
			os.Exit(1)
		}
	}
	if err := runGlint(*glintPath); err != nil {
		fmt.Fprintln(os.Stderr, "Fehler:", err)
		os.Exit(1)
	}
	if err := runBars(*barsDir); err != nil {
		fmt.Fprintln(os.Stderr, "Fehler:", err)
		os.Exit(1)
	}
	if err := runWheel(*wheelDir); err != nil {
		fmt.Fprintln(os.Stderr, "Fehler:", err)
		os.Exit(1)
	}
	if err := runSparkles(*sparklesDir); err != nil {
		fmt.Fprintln(os.Stderr, "Fehler:", err)
		os.Exit(1)
	}
	if err := runAuras(*aurasDir, *auraData); err != nil {
		fmt.Fprintln(os.Stderr, "Fehler:", err)
		os.Exit(1)
	}
}

func runSparkles(dir string) error {
	sparkles := []struct {
		name string
		img  *image.NRGBA
	}{
		{"SparkleHalo", renderSparkleHalo(sparkleTexSize)},
		{"SparkleRing", renderSparkleRing(sparkleTexSize)},
		{"SparkleArcs", renderSparkleArcs(sparkleTexSize)},
		{"SparkleFlare", renderSparkleFlare(sparkleTexSize)},
		{"SparkleBeam", renderSparkleBeam(sparkleTexSize)},
		{"SparkleSigil", renderSparkleSigil(sparkleTexSize)},
		{"SparkleBracket", renderSparkleBracket(sparkleTexSize)},
		{"SparkleBracketDashed", renderSparkleBracketDashed(sparkleTexSize)},
		{"SparkleArrow", renderSparkleArrow(sparkleTexSize)},
		{"SparkleSymbols", renderSparkleSymbols()},
		{"SparkleBracketGlow", renderSparkleBracketGlow(sparkleTexSize)},
		{"SparkleArrowGlow", renderSparkleArrowGlow(sparkleTexSize)},
		{"SparkleBracketOutline", renderSparkleBracketOutline(sparkleTexSize)},
		{"SparkleBracketCore", renderSparkleBracketCore(sparkleTexSize)},
		{"SparkleArrowOutline", renderSparkleArrowOutline(sparkleTexSize)},
		{"SparkleTrail", renderSparkleTrail(sparkleTexSize)},
		{"SparkleBadge", renderSparkleBadge(sparkleTexSize)},
		{"SparkleSymbolsOutline", renderSparkleSymbolsOutline()},
		{"SparkleClockFace", renderSparkleClockFace(sparkleTexSize)},
		{"SparkleClockOutline", renderSparkleClockOutline(sparkleTexSize)},
		{"SparkleClockGlow", renderSparkleClockGlow(sparkleTexSize)},
		{"SparkleClockHands", renderSparkleClockHands()},
		{"SparkleSegments", renderSparkleSegments()},
		{"SparkleProgressTrack", renderSparkleProgressTrack(sparkleTexSize)},
		{"SparkleProgressGlow", renderSparkleProgressGlow(sparkleTexSize)},
		{"SparkleColumn", renderSparkleColumnBody()},
		{"SparkleColumnCore", renderSparkleColumnCore()},
		{"SparkleColumnShade", renderSparkleColumnShade()},
		{"SparkleLightRing", renderSparkleLightRing(sparkleTexSize)},
		{"SparkleFirefly", renderSparkleFirefly(sparkleTexSize)},
		{"SparkleMapInk", renderSparkleMapInk()},
		{"SparkleMapGlow", renderSparkleMapGlow(sparkleTexSize)},
		{"SparkleBlock", renderSparkleBlock()},
		{"SparkleBlockRingA", renderSparkleBlockRing(sparkleTexSize, 0)},
		{"SparkleBlockRingB", renderSparkleBlockRing(sparkleTexSize, 1)},
		{"SparkleStar", renderSparkleStar()},
		{"SparkleConstellation", renderSparkleConstellation()},
	}
	for _, s := range sparkles {
		path := filepath.Join(dir, s.name+".tga")
		img := s.img
		if err := writeFile(path, func(f *os.File) error { return writeTGA(f, img) }); err != nil {
			return err
		}
		fmt.Printf("Glitzer: %s\n", path)
	}
	return nil
}

func runWheel(dir string) error {
	parts := []struct {
		name string
		img  *image.NRGBA
	}{
		{"WheelSlice", renderWheelSlice(wheelSliceSize)},
		{"WheelRim", renderWheelRim(wheelSliceSize)},
		{"WheelHub", renderWheelHub(wheelHubSize)},
		{"WheelPointer", renderWheelPointer(wheelPointerSize)},
	}
	for _, part := range parts {
		path := filepath.Join(dir, part.name+".tga")
		img := part.img
		if err := writeFile(path, func(f *os.File) error { return writeTGA(f, img) }); err != nil {
			return err
		}
		fmt.Printf("Glücksrad: %s\n", path)
	}
	return nil
}

func runBars(dir string) error {
	for name, brightness := range barKinds {
		path := filepath.Join(dir, name+".tga")
		bar := renderBar(brightness)
		if err := writeFile(path, func(f *os.File) error { return writeTGA(f, bar) }); err != nil {
			return err
		}
		fmt.Printf("Balken: %s\n", path)
	}
	return nil
}

func runGlint(path string) error {
	glint := renderGlint(glintSize)
	if err := writeFile(path, func(f *os.File) error { return writeTGA(f, glint) }); err != nil {
		return err
	}
	fmt.Printf("Funkeln: %s\n", path)
	return nil
}

func run(logoPath, iconPath, previewPath string) error {
	logo := render(logoSize, logoStyle)
	if err := writeFile(logoPath, func(f *os.File) error { return png.Encode(f, logo) }); err != nil {
		return err
	}

	icon := render(iconSize, iconStyle)
	if err := writeFile(iconPath, func(f *os.File) error { return writeTGA(f, icon) }); err != nil {
		return err
	}

	if previewPath != "" {
		if err := writeFile(previewPath, func(f *os.File) error { return png.Encode(f, icon) }); err != nil {
			return err
		}
	}
	fmt.Printf("Logo: %s\nIcon: %s\n", logoPath, iconPath)
	return nil
}

func runGoal(logoPath, iconPath string) error {
	logo := renderGoal(logoSize, logoStyle)
	if err := writeFile(logoPath, func(f *os.File) error { return png.Encode(f, logo) }); err != nil {
		return err
	}
	icon := renderGoal(iconSize, iconStyle)
	if err := writeFile(iconPath, func(f *os.File) error { return writeTGA(f, icon) }); err != nil {
		return err
	}
	fmt.Printf("Level-Time-Goals-Logo: %s\nLevel-Time-Goals-Icon: %s\n", logoPath, iconPath)
	return nil
}

// writeLogo schreibt ein CurseForge-Logo als PNG (Schwester-Addons ohne eigenes Icon im Spiel)
func writeLogo(name, path string, logo *image.NRGBA) error {
	if err := writeFile(path, func(f *os.File) error { return png.Encode(f, logo) }); err != nil {
		return err
	}
	fmt.Println(name+":", path)
	return nil
}

func writeFile(path string, encode func(*os.File) error) error {
	if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
		return err
	}
	f, err := os.Create(path)
	if err != nil {
		return err
	}
	if err := encode(f); err != nil {
		f.Close()
		return err
	}
	return f.Close()
}
