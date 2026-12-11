# ForeverAuras: Techniken für geheime Werte, Fixes bei uns und Vorschlag „Cooldown Time“

Stand: 2026-12-09. Untersucht: https://github.com/neroxrw/foreverauras (Klon `--depth 1`, ForeverAuras 1.4.48, `## Interface: 16001`), Vergleich mit dem Repo `wow-statistics` (Branch v4.5).
Abgleich mit Blizzards Forever-UI-Code `.cache/wow-ui-source/forever/Interface` (Stand des Klons: 2026-11-13) und warcraft.wiki.gg („Secret Values“).
Pfade: ForeverAuras relativ zu `ForeverAuras/` im Klon, Blizzard relativ zu `Interface/AddOns/`, unsere relativ zum Repo-Root. Nur gelesen. Kein Fremdcode ausgeführt oder übernommen.

**Methodik.** Vollständig gelesen habe ich `.toc`, README, NOTICE, LICENSE, den Anfang des CHANGELOG sowie `Secrets.lua`, `ClientAPI.lua`, `SwingTimer.lua`, `Dragonriding.lua` und `SpellCooldown.lua` (bis Zeile 520). Abschnittsweise gelesen: `BlizzardAuraDisplay.lua` (Kopf, Aura-Töne 1270-1350, Filter 545-600, Container-Aufbau 2313-2460 und 2940-2990), `CooldownViewerCatalog.lua` (120-270), `AuraOverlay.lua` (1-60, 150-300), `Conditions.lua` (520-575) und `Types_Forever.lua` (1-120). Von allen übrigen Forever-Modulen (`SecretAura*.lua`, `CDM*.lua`, `CooldownViewerTrigger.lua`, `ActionRange.lua`, `WandCooldown.lua`, `ItemStatus.lua`, `DurationText.lua`, `ProgressTextureNative.lua`, `RegionTypes/Icon.lua`, `RegionTypes/AuraBar.lua`) kenne ich Dateiköpfe und gezielte `grep`-Treffer (APIs, Events, Hooks). Nicht gelesen: `ForeverAurasOptions/` (Options-UI, ~30 000 Zeilen), `ForeverAurasModelPaths`, die Locales, `Transmission.lua` (bis auf das Exportformat) und `tests/`. Der Rest (Prototypes, GenericTrigger, Regionen) ist weitgehend unveränderter WeakAuras-Code.

**Was „geprüft“ heißt** (Spalte „Status“ in Abschnitt 3):
- **Doku**: Funktion, Flags und Payload stehen so in `Blizzard_APIDocumentationGenerated` (Forever).
- **Quelle**: im Blizzard-UI-Code nachgelesen (Mixins, Templates).
- **nur FA**: steht nur als Behauptung in einem ForeverAuras-Kommentar. Das ist ein Kandidat für einen Debug-Check, kein Fakt.

Lesehilfe für die Flags (warcraft.wiki.gg „Secret Values“): `SecretArguments = "AllowedWhenTainted"` heißt, Addon-Code darf geheime Werte übergeben. `"AllowedWhenUntainted"` heißt, das darf nur Blizzard-Code; Addons müssen dort lesbare Werte oder Objekte übergeben. `SecretReturns = true` heißt, die Rückgabe ist immer geheim. `SecretWhen…` heißt, sie ist unter dieser Beschränkung geheim.

---

## 0. Kurz: was wir damit alles machen können

- **Kernidee von ForeverAuras:** Im Kampf wird nichts gelesen. Blizzard-Objekte (Duration-Objekte, Kurven, Aura-Container, Aura-Töne) zeichnen selbst. Geheime Werte gehen ungelesen an Widgets, die sie annehmen (`SetValue`, `SetText`, `SetAlpha`, `SetVertexColor`).
- **Bug bei uns:** Der Hinweis „Waffe ohne Gift/Öl/Wetzstein“ (`Assist/ClassBuffs.lua`) ist in Forever stumm. Das globale `GetWeaponEnchantInfo` gibt es dort nur mit CVar `loadDeprecationFallbacks`. Ersatz: `C_Item.GetWeaponEnchantInfo` → **LT-658**.
- **Wasserschild-Ladungen und gewählte Buffs auch im Kampf:** Blizzards `AuraContainer` mit `CustomAuraContainerTemplate` zeigt Symbol, Swipe und Stapel ohne einen gelesenen Wert → **LT-659** (löst den Kampf-Teil von LT-349).
- **Notfall bei wenig Leben in Forever:** `UnitHealthPercent` mit Stufenkurve liefert ein geheimes Alpha für den roten Rand und die Trank-Knöpfe. Es ist reine Anzeige, ohne Zähler → **LT-660**.
- **Reichweite im Kampf:** `ACTION_RANGE_CHECK_UPDATE` nach `C_ActionBar.EnableActionRangeCheck` (laut FA im Kampf nicht geheim, noch unbestätigt) → **LT-661**.
- **Cooldown-Zahlen (LT-513):** Mit `C_ActionBar.GetActionCooldownDuration` und `C_DurationUtil.CreateDurationTextBinding` (samt Farbkurve) schreibt Blizzard die farbige Zahl auch im Kampf selbst.
- **Core-Baustein für alle Forever-Anzeigen** (Timer-Balken, Countdown, Alpha aus Kurve) → **LT-664**.
- **Battle Time:** Unsere Bossbalken im AV (LT-626) machen es schon richtig (`UnitHealthPercent` + `CurveConstants.ScaleTo100`). Neu wären Gegner-Auren (CC, Defensive) als reine Anzeige an Nameplates oder Zeilen. Gegner-Abklingzeiten und Trinkets bleiben unmöglich (kein Kampflog).
- **Aura-Töne ohne Polling:** `C_UnitAuras.AddAuraSound` spielt bei Aura an, Aura ab und Stapelgewinn selbst einen Ton, auch im Kampf.
- **Blizzards Cooldown-Manager als Datenquelle:** Hooks auf `EssentialCooldownViewer` & Co. liefern Duration-Objekte und Aura-Instanzen, die Blizzard dort setzt.
- **Neues Schwester-Addon „Cooldown Time“** (Epic **LT-662**): Abklingzeit-Leiste, Buff-/Debuff-Leiste, Aura-Töne, später Verbrauchsgüter. Fertig konfiguriert, 4 Sprachen, ohne WeakAuras-Baukasten.
- **Nicht lösbar damit:** der Taint im Questtracker (LT-604), Crits (LT-573), Bosskills und Todesursache ohne Kampflog (LT-267/LT-321) und alles, was im Kampf *entscheiden* muss (Zähler, Chat, Töne nach eigener Logik).
- **Lizenz:** ForeverAuras steht unter GPL-2 (Fork von WeakAuras/M33kAuras), wir unter Apache-2.0. Wir übernehmen keine Zeile Code. Alle Techniken sind Blizzard-API; Referenz ist Blizzards eigener Code.

---

## 1. Was ForeverAuras ist

- Ein Fork von M33kAuras, das seinerseits von WeakAuras2 abstammt (`NOTICE.txt`, README). CurseForge-Projekt 1703325, `/fa`. Der Autor nennt es „Replacement for WeakAuras2 in WoW Forever“.
- Fünf Addons: `ForeverAuras` (Kern), `ForeverAurasOptions` (Ace3-Optionen), `ForeverAurasTemplates` (Trigger-Vorlagen), `ForeverAurasArchive`, `ForeverAurasModelPaths` (Modellliste).
- Das Exportformat bleibt das von WeakAuras (`!WA:2!` + LibDeflate, `Transmission.lua:392`). WA-Importe gehen grundsätzlich. Was im Kampf Werte liest, funktioniert nur außerhalb des Kampfs (README FAQ).
- Es gibt zwei Welten:
  - **Legacy-Auren:** WeakAuras-Logik in Lua, im Kampf blind für geheime Auren.
  - **Modern-Auren** („Aura (Modern)“, `SecretAura*.lua`, `BlizzardAuraDisplay.lua`): Blizzard zeichnet nativ; Lua liest nichts.

## 2. Feature-Inventar

| Bereich | Inhalt (Fundstelle) |
|---|---|
| Anzeigetypen | Icon, Aura-Balken, Fortschrittstextur (linear/kreisförmig, nativ über StatusBar-Radialmodus `ProgressTextureNative.lua`), Text, Textur, StopMotion, Modell, Gruppe, dynamische Gruppe (`RegionTypes/`). Unterelemente: Hintergrund, Rahmen, Glühen, Tick, Text, Dispel-Rahmen (`SubRegionTypes/`). |
| Modern-Auren | Buff/Debuff-Trigger über Blizzards Aura-Container: „Aura(s) Found/Missing/Always“, Restzeit- und Gesamtdauer-Filter, Stapel-Filter, Auto-Clone, Einheiten Spieler/Ziel/Fokus/Gruppe/Raid/Nameplates/Boss/Arena, Rang-Gruppen (Forever-Rangdaten aus talentsforever.com, `SecretAuraRanks.lua`), Gruppen-Buff-Erinnerungen am Raidrahmen (`SecretAuraGroup*.lua`), „Modern Aura Group“, die im Kampf über Frame-Ketten wächst (`SecretAuraFlow.lua`, `SecretAuraChain.lua`, `SecretAuraGrid.lua`). |
| Blizzards Cooldown-Manager | Trigger auf CDM-Einträge (`CooldownViewerTrigger.lua`), Spiegeln der Viewer-Frames (`CooldownViewerCatalog.lua`), CDM-Einrichtung nach Klassenpaket (`CDMSetup.lua`, `CDMClassPackChoice.lua`), Ziel-Debuff-Timer (`CDMAuraProgress.lua`). |
| Abklingzeiten | Zauber (mit/ohne GCD, Ladungen, Kontrollverlust), Gegenstand, Ausrüstungsplatz, GCD, Waffen-Schuss-Sperre beim Zauberstab (`SpellCooldown.lua`, `WandCooldown.lua`). |
| Weitere Trigger | Schwungtimer (`SwingTimer.lua`), Leben, Kraft, Alternativkraft, Erfahrung, Ruf, Zauberaktivierung, Aktion benutzbar, Reichweite (Aktionsleiste, `ActionRange.lua`), Totems, Waffenverzauberung, Gegenstandsanzahl, Taschenplatz, Haltbarkeit, Munition, Talente, Gestalt, Chatnachricht, Bereitschaftscheck, Encounter, Bossmods (DBM/BigWigs, `BossMods.lua`), GTFO, Bedrohung, CC, Zauber, Werte, Geld, Währung, Ort, Reiten/Drachenreiten. Der Trigger „Combat Events“ ist geerbt; ohne Kampflog bringt er in Forever nichts. |
| Bedingungen | Farbe, Alpha und Entsättigung nach Bedingung. In Forever „Power Curves“: Leben/Kraft/Restzeit-Stufen ungelesen über Kurven (`Conditions.lua:520-575`). |
| Aktionen | Ton bei Start/Ende/Stapel, nativ über `C_UnitAuras.AddAuraSound` (`BlizzardAuraDisplay.lua:1279-1350`); Glühen; Text-Ansagen (`C_VoiceChat.SpeakText`). |
| Öffentliche API | `ForeverAuras.AuraOverlay(frame, {spellIDs, unit, filter, icon, swipe, stacks, …})` legt einen nativen Aura-Slot über einen beliebigen Frame (`AuraOverlay.lua:1-35, 223`). Auch für andere Addons gedacht. |
| Werkzeuge | Profiler und Kampf-Ausstiegs-Trace (`Profiling.lua`, `CombatExitTrace.lua`), Debug-Log, Undo-Verlauf (`TimeMachine.lua`), Import/Export, Vorlagen, Minimap-Knopf, Masque, LibSharedMedia. |
| Sprachen | 11 Locales (deDE vorhanden, Optionen teils englisch). |

## 3. Techniken: wie ForeverAuras auf Forever Daten bekommt oder zeigt

### 3.1 Übersicht

| # | Technik | API / Event / Frame | Forever-Secret-Status (Doku) | ForeverAuras | Status |
|---|---|---|---|---|---|
| T1 | Beschränkung erkennen | `C_Secrets.ShouldAurasBeSecret()`, `ShouldCooldownsBeSecret()`. Bei Fehler oder geheimer Antwort gilt „beschränkt“. Neu prüfen bei `ADDON_RESTRICTION_STATE_CHANGED`, `PLAYER_IN_COMBAT_CHANGED`, `ENCOUNTER_STATE_CHANGED`, `PVP_MATCH_*`, bei `Enum.AddOnRestrictionState.Activating` einen Frame später noch einmal. | `SecretPredicateAPIDocumentation.lua` (C_Secrets), Event in `RestrictedActionsDocumentation.lua:99` | `ClientAPI.lua:6-16`, `Secrets.lua:11-38` | Doku (C_Secrets, `ADDON_RESTRICTION_STATE_CHANGED`, `PLAYER_IN_COMBAT_CHANGED` `PlayerScriptDocumentation.lua:1864`, `ENCOUNTER_STATE_CHANGED` `InstanceEncounterDocumentation.lua:53`); `PVP_MATCH_*` nicht einzeln nachgeschlagen |
| T2 | Einzel-Aura-Freigabe | `C_Secrets.ShouldSpellAuraBeSecret(id)`, `GetSpellAuraSecrecy`, `GetSpellCastSecrecy` | GetPlayerAuraBySpellID: `RequiresNonSecretAura` | Aufrufe: `ShouldAurasBeSecret` 50×, `ShouldSpellCooldownBeSecret` 12× (z. B. `SpellCooldown.lua`/`CDM*.lua`), `ShouldUnitStatsBeSecret` 4×, `ShouldUnitIdentityBeSecret` 3×, `ShouldSpellAuraBeSecret`, `GetSpellAuraSecrecy`, `GetSpellCastSecrecy`, `ShouldTotemSlotBeSecret` je 2× (`grep -c` über `ForeverAuras/*.lua`) | Doku (`SecretPredicateAPIDocumentation.lua:45-230`). **Bei uns schon so** (`Lib/Auras.lua:151-170`). |
| T3 | Aura-Container (Kerntechnik) | `CreateFrame("AuraContainer", nil, parent, "CustomAuraContainerTemplate")`, `AddAuraSlot` / `AddAuraGroup(key, filterString, {candidateFilters={includeSpellIDs, excludeSpellIDs, maxDuration, includeDispelTypes, …}, maxFrameCount, sortMethod, initializeFrame})`, `SetUnit(token)`, `SetAuraProcessingPolicy(None)`, `SetAuraGroupLayout` | Template mit `allowUntaintedCreation`, Mixins `source="secure"` (`Blizzard_AuraContainer/Blizzard_CustomAuraContainer.xml`) | `AuraOverlay.lua:237-261`, `BlizzardAuraDisplay.lua:2407-2443, 2950-2989` | Quelle (`Blizzard_CustomAuraContainer.lua:286, 417`, Filter `Blizzard_AuraContainerUtil.lua:40-160`) |
| T4 | Button-Bindings | Im `initializeFrame`: `button:SetIcon(texture)`, `SetDurationCooldown(cooldown)` mit `cooldown:SetUseAuraDisplayTime(true)`, `SetApplicationCount(fontString)`, `SetDurationText`, `SetDurationBar(statusBar, {direction})`. Blizzard schreibt Werte und Sichtbarkeit selbst (FontString bekommt `SecretAspect.Text/Shown`). | `SetUseAuraDisplayTime`: SecretArguments AllowedWhenUntainted (Argument `true` ist nicht geheim) | `AuraOverlay.lua:167-218`, `ProgressTextureNative.lua:300` | Quelle (`Blizzard_CustomAuraButton.lua:87, 159, 178, 224, 243`) |
| T5 | Filter-Strings | `HELPFUL`/`HARMFUL` plus Blizzard-Klassen `CANCELABLE`, `CROWD_CONTROL`, `BIG_DEFENSIVE`, `EXTERNAL_DEFENSIVE`, `IMPORTANT`, `RAID_IN_COMBAT`, `RAID_PLAYER_DISPELLABLE`, `INCLUDE_NAME_PLATE_ONLY`; Prüfung mit `AuraUtil.IsValidFilterString` | – | `BlizzardAuraDisplay.lua:555-584, 1109` | Quelle (`AddAuraSlot` assertet `IsValidFilterString`) |
| T6 | „Fehlt“ ohne Lesen | Eine unsichtbare Aura-Gruppe gibt ihrem Container nur Breite, solange die Aura da ist. Ein daran verankerter Clip versteckt das „Fehlt“-Symbol. Frames, die einem Container folgen, brauchen `DisableUntrustedLayoutScriptsTemplate`. | Template `Blizzard_SharedXMLBase/ForbiddenAspectTemplates.xml:18` | `SecretAuraSingle.lua:9-16`, `SecretAuraStand.lua:3`, `SecretAuraFlow.lua:4-14` | Quelle (Template), Verhalten nur FA |
| T7 | Abklingzeit als Duration-Objekt | `C_Spell.GetSpellCooldownDuration(id, ignoreGCD)`, `GetSpellChargeDuration`, `GetSpellLossOfControlCooldownDuration`, leerer Timer `C_DurationUtil.CreateDuration()`. Öffentliche Flags aus `C_Spell.GetSpellCooldown`: `isEnabled`, `isActive`. Alle Abfragen einmal je Frame zwischengespeichert. | `GetSpellCooldownDuration`: AllowedWhenTainted, **keine** SecretWhen-Flags; `GetSpellCooldown`: `SecretWhenCooldownsRestricted` | `SpellCooldown.lua:51, 71, 113, 195-240, 370` | Doku. Dass `isEnabled`/`isActive` im Kampf lesbar bleiben: nur FA. |
| T8 | „Nur GCD?“ | `duration:IsZero()` auf dem GCD-freien Timer; FA behandelt das Ergebnis trotzdem als möglicherweise geheim | Doku: `IsZero` ohne Secret-Flags | `SpellCooldown.lua:53-54, 228-229` | Doku sagt lesbar, FA misstraut → Debug-Check (LT-663) |
| T9 | Kurven statt Vergleich | `C_CurveUtil.CreateCurve()`, `SetType(Enum.LuaCurveType.Step)`, `AddPoint`; `duration:EvaluateTotalDuration(curve)` / `EvaluateRemainingDuration(curve)` → geheimer Wert → `SetAlpha`. Beispiel: GCD-Zahlen ausblenden mit einer Schwelle aus dem Zaubertempo. | `EvaluateTotalDuration`: `SecretWhenCurveSecret`; `SetAlpha`: **AllowedWhenTainted** | `SpellCooldown.lua:427-518` | Doku |
| T10 | Bool → Farbe/Alpha | `C_CurveUtil.EvaluateColorValueFromBoolean(secretBool, ifTrue, ifFalse)` → `SetAlpha`/`SetDesaturation`/Farbe | AllowedWhenTainted (`CurveUtilDocumentation.lua:49-63`) | `SpellCooldown.lua:560-562`, `Conditions.lua:1046-1098, 1910` | Doku |
| T11 | Leben/Kraft ungelesen | `UnitHealthPercent(unit, usePredicted, curve)`, `UnitPowerPercent(unit, type, …, curve)`, `CurveConstants.ScaleTo100` | `UnitHealth`/`UnitHealthPercent`: **SecretReturns** (immer geheim); `UnitPowerPercent`: `SecretWhenUnitPowerRestricted` | `Conditions.lua:522-560`, `Prototypes.lua:3443, 3994` | Doku. `CurveConstants` in `Blizzard_SharedXMLBase/CurveConstants.lua:1-10`. |
| T12 | Timer-Balken und Swipe | `StatusBar:SetTimerDuration(durationObj, interpolation, direction)`, `Cooldown:SetCooldownFromDurationObject(obj, true)`; Fortschritt `StatusBar:SetValue/SetMinMaxValues` mit geheimen Zahlen | `SetTimerDuration`/`SetCooldownFromDurationObject`: AllowedWhenUntainted (Objekt ist kein Secret); `SetValue`/`SetMinMaxValues`: **AllowedWhenTainted** (`SimpleStatusBarAPIDocumentation.lua:231, 357`); `Cooldown:SetCooldown`: AllowedWhenUntainted, also **nicht** mit geheimen Zahlen | `ProgressTextureNative.lua:214`, `RegionTypes/AuraBar.lua:1270-1276`, `RegionTypes/Icon.lua:785` | Doku |
| T13 | Countdown-Text | `duration:FormatRemainingDuration(formatter, Enum.DurationTimeModifier)` mit `C_StringUtil.CreateNumericRuleFormatter():SetBreakpoints(...)`; selbst aktualisierend `C_DurationUtil.CreateDurationTextBinding()` (mit Text-Farbkurve) | `FormatRemainingDuration`: `SecretWhenNumericFormatterSecret`; `FontString:SetText`: AllowedWhenTainted | `DurationText.lua:268-279`, `SecretAuraSingle.lua:3122` | Doku (`DurationTextBindingObjectAPIDocumentation.lua`) |
| T14 | Blizzards CDM anzapfen | `hooksecurefunc` auf `EssentialCooldownViewer`, `UtilityCooldownViewer`, `BuffIconCooldownViewer`, `BuffBarCooldownViewer`: `OnAcquireItemFrame`, an Item-Frames `SetAuraInstanceInfo`, `OnCooldownIDSet`, `RefreshData`; an `frame.Cooldown`: `SetCooldownFromDurationObject`, `SetCooldown`, `Clear`, `Pause/Resume`; an `frame.Bar`: `SetTimerDuration`, `SetMinMaxValues`, `SetValue`. Die abgefangenen geheimen Werte gehen 1:1 an eigene StatusBars. Dazu `C_CooldownViewer.GetCooldownViewerCategorySet/GetCooldownViewerCooldownInfo`, Events `COOLDOWN_VIEWER_*`. | `GetCooldownViewerCooldownInfo`: MayReturnNothing, keine SecretWhen-Flags | `CooldownViewerCatalog.lua:30, 124-270, 339-346`, `CooldownViewerTrigger.lua:17-37` | Doku (C_CooldownViewer). Hook-Verhalten im Kampf: nur FA. |
| T15 | Aura-Töne | `C_UnitAuras.AddAuraSound(Enum.UnitAuraSoundTrigger.Added/Removed/ApplicationsIncreased, {unitToken, spellID, soundFileID/soundFileName, outputChannel})` → ID; `RemoveAuraSound(id)` | AllowedWhenUntainted (Argumente lesbar) | `BlizzardAuraDisplay.lua:1279-1350` | Doku (`UnitAuraDocumentation.lua`) |
| T16 | Schwungtimer | Event `PLAYER_SWING(swingDuration, swingType)`, `C_SwingTimer.EnableRangeCheck`, `PLAYER_SWING_RANGE_UPDATE` | Payload ohne Secret-Flags (`SwingTimerDocumentation.lua:43-65`); FA prüft trotzdem `issecretvalue` | `SwingTimer.lua:26-50` | Doku. **Bei uns schon so** (`Assist/SwingTimer.lua:307`). |
| T17 | Reichweite | `C_ActionBar.FindSpellActionButtons`, `EnableActionRangeCheck(slot, true)`, Event `ACTION_RANGE_CHECK_UPDATE(slot, isInRange, checksRange)` | Payload ohne Secret-Flags (`ActionBarFrameDocumentation.lua:1038-1045`) | `ActionRange.lua:3-4, 57, 65` | Doku. „Im Kampf nicht geheim“: nur FA (LT-661). |
| T18 | Waffenverzauberung | `C_Item.GetWeaponEnchantInfo(Enum.WeaponSlot.*)` → Liste `{hasEnchant, enchantType, timeLeft, charges, enchantID, enchantIconID}`; Blizzard nutzt es selbst in `Blizzard_BuffFrame/BuffFrame.lua:766` | keine Secret-Flags | `ItemStatus.lua:48, 70, 97` | Doku |
| T19 | Unit-Frames finden | `hooksecurefunc("CompactUnitFrame_SetUnit")`, `("UnitFrame_SetUnit")`, um Container an Raid- und Gruppenrahmen zu hängen | – | `BlizzardAuraDisplay.lua:3825-3826` | Quelle |
| T21 | Aura-Instanz-Pfad | `frame.auraInstanceID` aus CDM-Frames, dann `C_UnitAuras.GetAuraDuration(unit, instanceID)` (Duration-Objekt) bzw. `GetAuraDataByAuraInstanceID`. FA-Kommentar: Für Auren, die im Kampf aufgebracht wurden, sind Instanz und Zeiten geheim; `GetAuraDuration` und `SetTimeFromEnd` lehnen das dann ab. FA weicht deshalb auf das Spiegeln der Bar-Werte aus (T14). | `GetAuraDuration`: `RequiresUnitAuraAccess`, `RequiresValidUnitAuraInstance`, keine SecretWhen-Flags; `GetAuraDataByAuraInstanceID`: `RequiresUnitAuraAccess`, `SecretWhenUnitAuraRestricted` | `CooldownViewerCatalog.lua:235-237, 660-663, 714-721`, `BuffTrigger2.lua:2039` | Doku; die Ablehnung im Kampf: nur FA |
| T20 | Bauen nach Kampfende | Container, die unter Beschränkung nicht gebaut werden konnten, wandern in eine Warteschlange und werden nach `ADDON_RESTRICTION_STATE_CHANGED` neu gebaut („locked button“, Platzierung im `initializeFrame` vor dem Sperren) | – | `BlizzardAuraDisplay.lua:11-90, 2950-2975` | nur FA |

### 3.2 Was daraus folgt (Regeln für uns)

1. **Logik nur mit lesbaren Werten.** Im Kampf darf nichts entscheiden, was geheim ist. Anzeigen bekommen geheime Werte ungelesen (T9-T13).
2. **Widgets, die Secrets annehmen (Forever-Doku):** `StatusBar:SetValue/SetMinMaxValues`, `FontString:SetText/SetFormattedText/SetTextColor`, `Region/Frame:SetAlpha`, `SetVertexColor`. Nicht dazu gehört `Cooldown:SetCooldown(start, dur)`; dafür gibt es das Duration-Objekt (`SetCooldownFromDurationObject`).
3. **Aura-Container außerhalb des Kampfs bauen und platzieren.** Im Kampf aktualisiert Blizzard sie selbst. Layout-Änderungen im Kampf sind laut FA teils gesperrt (T20).
4. **Abfragen je Frame zwischenspeichern.** FA misst die Cooldown-APIs mit „einigen Zehntel Millisekunden“ je Aufruf (`SpellCooldown.lua:78-84`).

## 4. Bugs und offene Tickets bei uns, die sich damit lösen lassen

| Ticket / Stelle | Hilft ForeverAuras? | Wie |
|---|---|---|
| **Neu: LT-658** `Assist/ClassBuffs.lua:203-208` | **Ja, Bug.** | Das globale `GetWeaponEnchantInfo` steht in Forever nur in `Blizzard_Deprecated/Shared/Deprecated_12_1_0.lua:44`, und die Datei lädt nur mit CVar `loadDeprecationFallbacks` (Zeile 4). Ohne CVar ist der Hinweis stumm. Ersatz: T18. Ein Sweep aller Funktionen aus `Blizzard_Deprecated/Shared` über unseren Code fand nur diese eine Stelle. |
| LT-349 Wasserschild-Ladungen (`Assist/CollapsedBuffs.lua`) | **Ja**, für den Kampf-Teil → LT-659 | T3/T4: ein Slot je gewähltem Buff, `SetApplicationCount` + `SetDurationCooldown`. Blizzard zeigt Stapel und Restzeit auch, wenn sie geheim sind. |
| LT-135 / `Assist/Emergency.lua`, `Tracking/NearDeath.lua` (in Forever aus) | **Teilweise** → LT-660 | T11 + T10: Der rote Rand und die Knopf-Rahmen bekommen Alpha aus `UnitHealthPercent(player, true, Stufenkurve)`. Beinahe-Tod-Zähler und Hysterese bleiben unmöglich, weil sie einen Vergleich brauchen. |
| `Assist/ManaCallout.lua` (Forever: Mana immer geheim) | **Nein** für die Chat-Ansage | Eine Chat-Ansage braucht einen Vergleich. Möglich wäre nur ein sichtbarer „Mana niedrig“-Rahmen über `UnitPowerPercent` + Kurve. Kein Ticket, weil der Nutzen gering ist. |
| `Assist/TargetRange.lua` (im Kampf aus) | **Wahrscheinlich** → LT-661 | T17, mit Debug-Check, ob der Payload im Kampf lesbar ist. |
| LT-513 Cooldown-Zahlen | **Ja** (Kommentar am Ticket) | T13: `C_ActionBar.GetActionCooldownDuration(slot)` + `CreateDurationTextBinding` mit Farbkurve; T9 blendet den GCD aus; danach `SetHideCountdownNumbers(true)` für Blizzards Zahl. |
| LT-626 AV-Bossbalken | **Schon umgesetzt** (Kommentar) | `BattleTime/Assist/BattlegroundBosses.lua:64-66` nutzt T11. Die offene API-Frage ist per Doku beantwortet: `SetValue` ist AllowedWhenTainted. |
| LT-603 Gegnerliste im BG | **Teilweise** (Kommentar) | Leben: T11/T12. Neu sind Gegner-Auren als Anzeige: T3 mit `SetUnit("nameplateN")`, Filter `CROWD_CONTROL`/`BIG_DEFENSIVE`. Gegner-Abklingzeiten und Trinkets: nein (kein Kampflog, auch FA nicht). |
| LT-267 Kampflog fehlt | **Schwungtimer schon so**, sonst nein (Kommentar) | FA nutzt wie wir `PLAYER_SWING`. Für Todesursache und Bosskills hat FA keinen Ersatz. |
| LT-604 Taint im Questtracker | **Nein** (Kommentar) | FA fasst den Tracker nicht an und lädt TaintLess (`.toc`). Für unseren Taint gibt es dort also kein Gegenmittel; der Verdacht gegen `TrackerCollapse` bleibt per Debug-Log zu klären. |
| LT-106 Aura-Fehler beim Bosskampf (Prüfung offen) | **Bestätigt unseren Fix** | FA macht dasselbe: vorher `ShouldAurasBeSecret`, dann `pcall` (T1). Zusätzlich prüft FA bei `ADDON_RESTRICTION_STATE_CHANGED` mit Zustand `Activating` einen Frame später noch einmal. Das schließt das Fenster, in dem die Sperre kurz vor dem Kampf beginnt. |
| LT-278 / LT-279 / LT-280 (Gegner-Zauber, Kills, Ersatzquellen ohne Kampflog) | **Nein** | FA liest Zauber nur über `UNIT_SPELLCAST_*` des Spielers oder eigener Einheiten. Für fremde Kills und Zauber gibt es keine neue Quelle. |
| LT-573 Crits, LT-321 Bosskills (UNIT_DIED-GUIDs geheim), LT-285 C_DamageMeter | **Nein** | FA hat keine Technik für Schadens-, Heilungs- oder Kill-Daten. Der Trigger „Combat Events“ ist toter WA-Code. |
| `Lib/Auras.lua` allgemein | **Bestätigt** | Unser Weg (`ShouldAurasBeSecret` vorher prüfen, `ShouldSpellAuraBeSecret` + `GetPlayerAuraBySpellID` für Einzel-Auren) deckt sich mit FAs Legacy-Pfad. Verbesserung: bei `ADDON_RESTRICTION_STATE_CHANGED` sofort `Auras.Invalidate()` statt bis zu 2 s zu warten. Klein, kein eigenes Ticket. |

## 5. Neue Möglichkeiten für Level Time und Battle Time

**Level Time**
- Gewählte Buffs, Wasserschild und Blitzschlagschild im Kampf mit Stapeln (LT-659).
- Notfall-Rand in Forever (LT-660), Reichweite im Kampf (LT-661), farbige Cooldown-Zahlen (LT-513).
- Essen-/Satt-Ton ohne Polling über `AddAuraSound` (Teil von LT-668, auch für Level Time verwendbar).
- Verbrauchsgüter-Übersicht vor Dungeons (LT-669; vorher entscheiden: Level Time oder Cooldown Time).
- Waffenverzauberung mit Restzeit und Ladungen über `C_Item.GetWeaponEnchantInfo` (LT-658, später als Restzeit-Anzeige).

**Battle Time**
- Gegner-Auren als reine Anzeige an der eigenen Gegnerliste oder am Ziel (CC, große Defensive, wichtige Buffs) über T3 mit Blizzards Klassen-Filtern. Ob das kommt, entscheidet LT-603.
- Restzeit von Buffs eigener Flaggenträger oder Stapel des WSG-Debuffs: über T3 möglich, solange es eine Einheit gibt (Ziel, Fokus, Gruppe). Kein Ticket, bis LT-603 entschieden ist.
- Leben von Bossen und Gegnern: schon da (T11).
- **Nicht möglich:** Gegner-Trinkets und -Abklingzeiten, Kills und Schaden im BG (kein Kampflog, UNIT_DIED-GUIDs geheim).

## 6. Vorschlag „Cooldown Time“ (Epic LT-662)

**Idee:** Ein Schwester-Addon wie Battle Time (eigenes CurseForge-Projekt, bettet `LevelTimer_Core` ein, gehostet in Level Time als Tab). Zielgruppe sind Forever-Spieler, die keine WeakAuras-Bastelei wollen.

| Phase | Inhalt | Ticket | Baut auf |
|---|---|---|---|
| Vorab | Debug-Checks: Duration-Objekte, `IsZero`, Flags, Kurven, Container und Aura-Töne im Kampf | LT-663 | T7-T10, T3, T15 |
| Basis | Core-Baustein (Timer-Balken, Countdown, Alpha aus Kurve), auch für Level Time und Battle Time | LT-664 | T9-T13 |
| Basis | Projekt anlegen (.toc, Embed, `/ct`, Locales, Tests, CurseForge) | LT-665 | `BattleTime/` als Vorbild |
| MVP | Abklingzeit-Leiste: Zauber, Gegenstände, Ladungen, GCD gefiltert, farbiger Countdown | LT-666 | T7-T9, T12-T14 |
| MVP | Buff-/Debuff-Leiste (eigene Buffs, eigene DoTs am Ziel), „fehlt“-Symbol | LT-667 | T3-T6 |
| MVP | Aura-Töne (Start, Ende, Stapel) | LT-668 | T15 |
| Später | Verbrauchsgüter-Leiste und -Erinnerung | LT-669 | T3, T18, `Lib/Auras.lua` |
| Später (ohne Ticket) | Blizzards CDM als Quelle (Vorauswahl je Spezialisierung), Ziel-Debuffs an Nameplates, Schwung- und Zauberstab-Timer (Level Time hat den Schwungtimer schon); Uptime-Statistik jetzt LT-697 | – | T14, T3 |

**Was wir anders oder besser machen als ForeverAuras**
- Fertige Profile je Klasse mit Forever-Rängen statt eines leeren Baukastens. Es gibt keinen Lua-Code der Nutzer, keine Import-Strings und keine 30 000 Zeilen Optionen.
- Level-Time-Oberfläche, Einstellungen nach `docs/clickdummy/DESIGN.md`, 4 Sprachen über `make locale`, Tests im Stub.
- Statistik-Anbindung (z. B. Buff-Uptime je Level, Abklingzeit-Nutzung außerhalb des Kampfs). Das kann nur unser Ökosystem.
- Bewusst klein. Dass im Kampf nur angezeigt wird, sagen wir offen (Tooltip-Hinweis) statt es zu verstecken.

**Risiken**
- *Lizenz:* ForeverAuras ist GPL-2, wir Apache-2.0. Wir übernehmen keinen Code, keine Optionstabellen und keine Texte. Referenz ist Blizzards eigener Code (`Blizzard_AuraContainer`, `Blizzard_CooldownViewer`, `CurveConstants.lua`). Die Techniken sind öffentliche Blizzard-API.
- *CurseForge-Moderation:* Die Beschreibung erwähnt keinen fremden Code. Aussagekräftige eigene Screenshots helfen. Die Nähe zu einem bestehenden Addon (Merge-Risiko wie in `addon-split-plan`) begrenzen wir mit klar eigenem Fokus (Leveler, vorkonfiguriert, Statistik).
- *Überschneidung:* ForeverAuras (Power-User) und Blizzards CDM (Basis) gibt es schon. Ohne die Statistik und die Vorkonfiguration lohnt Cooldown Time kaum.
- *API-Drift:* Container-API und Duration-API sind neu (Kommentare „PTR development“ in `Blizzard_Deprecated`). Feature-Guards und Debug-Checks (LT-663) sind Pflicht.
- *Kampfsperren:* Container im Kampf neu bauen oder verschieben ist laut FA teils gesperrt (T20). Wir bauen beim Login oder bei Einstellungsänderungen außerhalb des Kampfs.

### 6.1 Umsetzungsplan (Stand 2026-12-09)

Tickets mit Datenfluss-Tabelle (Datenpunkt, Quelle mit Forever-Doku-Datei, Verarbeitung lesbar/geheim, Ziel), Checks und Akzeptanzkriterien stehen in Vikunja. Klickdummy: `docs/clickdummy/project/CooldownTimeHud.dc.html` (Leisten außerhalb und im Kampf, Marke „nur Anzeige“) und `CooldownTimeOptions.dc.html` (Reiter in Level Time, eigenes Fenster, Töne).

| Schritt | Ticket | Inhalt |
|---|---|---|
| 1 | LT-663 | Debug-Checks `LT663.cd.*`, `LT663.auras.*` (u. a. neu `cd.restriction`, `cd.charges`, `cd.inventory`, `auras.soundLimit`) |
| 2 | LT-664 | `LevelTimer_Core/Lib/SecretDisplay.lua` (Timer-Balken, Swipe, Countdown, Alpha aus Kurve/Bool) |
| 3 | LT-665 | Projekt `CooldownTime/` (.toc, Embed, `/ct`, Locales, Szenarien `cooldowntime_*`) |
| 4 | LT-696, LT-695 | Gehosteter Betrieb in Level Time; Vorauswahl je Klasse mit Forever-Rängen |
| 5 | LT-666, LT-667, LT-668, LT-694 | MVP: Abklingzeit-Leiste, Buff-/Debuff-Leiste, Töne, Einstellungen |
| 6 | LT-698 | Spielprüfung (Forever, mit und ohne Level Time) |
| 7 | LT-697, LT-669 | Buff-Uptime je Level (nur gehostet, nur unbeschränkte Zeit), Verbrauchsgüter |

**Client-Stand (Doku geprüft):** Duration-/Curve-APIs (`SpellDocumentation.lua`, `DurationUtilDocumentation.lua`, `CurveUtilDocumentation.lua`) gibt es in `forever`, `classic_era` und `live`. `CustomAuraContainerTemplate` und `C_UnitAuras.AddAuraSound` fehlen in `classic_era`. `C_Item.GetWeaponEnchantInfo` nur in `forever` (sonst globale `GetWeaponEnchantInfo`). `GetInventoryItemCooldown` steht in keiner Doku-Datei (Check `LT663.cd.inventory`).

**Offene Entscheidungen:** `Lib/Auras.lua` und `Assist/Sounds.lua` (Level Time) nach `LevelTimer_Core` verschieben, damit Cooldown Time allein dieselben Helfer hat; Era unterstützen oder nur Forever/Retail; LT-669 in Level Time statt Cooldown Time; Symbolgröße 32 im HUD (Abweichung von den Icongrößen 16/20/24 in `DESIGN.md`).

## 7. Risiken und Lizenz (Zusammenfassung)

- ForeverAuras: GPL-2.0 (`LICENSE`, `NOTICE.txt`), dazu Medien und Schriften unter eigenen Lizenzen (Creative-Commons-Varianten, Font-Lizenzen, `Media/`) sowie Rangdaten unter CC BY 4.0 (`SecretAuraRanks.lua`). Wir (Apache-2.0) übernehmen nichts davon.
- Dieses Dokument nennt nur API-Namen, Abläufe und Fundstellen.
- Unbestätigt (nur FA, bzw. Doku und FA widersprechen sich), deshalb Debug-Checks: `IsZero` geheim? (T8), Flags `isEnabled`/`isActive` im Kampf (T7), Payload von `ACTION_RANGE_CHECK_UPDATE` im Kampf (T17), Container-Bau im Kampf (T20), CDM-Hooks im Kampf (T14), Ablehnung von `GetAuraDuration` im Kampf (T21). Dazu LT-658: stumm laut Doku und Quelle, im Spiel noch nicht gesehen (Check `LT658.classbuffs.weaponEnchant`). Gegenstands-Abklingzeiten (`C_Container.GetItemCooldown`) haben laut Doku keine SecretWhen-Flags (Check `LT663.cd.item`).

## 8. Ticketliste

**Neu angelegt**

| Ticket | Titel | Typ | Prio |
|---|---|---|---|
| LT-658 | Hinweis „Waffe ohne Gift/Öl/Wetzstein“ funktioniert in WoW Forever | Bug | 4 |
| LT-659 | Gewählte Buffs (z. B. Wasserschild) mit Ladungen und Restzeit auch im Kampf sichtbar (Forever) | Feature | 3 |
| LT-660 | Notfall bei wenig Leben auch in WoW Forever: roter Rand und leuchtende Trank-Knöpfe (nur Anzeige) | Feature | 3 |
| LT-661 | Reichweiten-Anzeige am Ziel bleibt im Kampf sichtbar (Forever, über die Aktionsleisten-Reichweite) | Feature | 2 |
| LT-662 | Cooldown Time: eigenes Addon für Abklingzeiten, Buffs und Timer, das in WoW Forever auch im Kampf funktioniert | Epic | 1 |
| LT-663 | Prüfen: Forever-Verhalten von Duration-Objekten, Kurven und Aura-Containern im Kampf (Debug-Checks für Cooldown Time) | Analyse | 2 |
| LT-664 | Core-Bausteine für Forever-Anzeigen: Timer-Balken, Countdown-Text und Ein-/Ausblenden mit geheimen Werten | Feature | 2 |
| LT-665 | Cooldown Time: Projekt anlegen (eigene .toc, Core-Einbettung, Einstellungs-Tab, CurseForge) | Task | 1 |
| LT-666 | Cooldown Time: Leiste mit eigenen Abklingzeiten (Zauber, Gegenstände, Schmuck) inkl. Ladungen, auch im Kampf | Feature | 1 |
| LT-667 | Cooldown Time: Buff- und Debuff-Leiste (eigene Buffs, Ziel-Debuffs) mit Restzeit und Stapeln über Blizzards Aura-Container | Feature | 1 |
| LT-668 | Cooldown Time: Ton, wenn ein gewählter Buff kommt, endet oder einen Stapel gewinnt (auch im Kampf) | Feature | 1 |
| LT-669 | Cooldown Time: Verbrauchsgüter-Leiste (Essen, Fläschchen, Elixiere, Waffenöl) mit Restzeit und Erinnerung vor Dungeon/BG | Feature | 1 |

Relationen: LT-663 bis LT-669 sind Unteraufgaben von LT-662. LT-663 geht LT-664 voraus, LT-664 geht LT-666 und LT-667 voraus. Als verwandt verknüpft sind LT-659 mit LT-349 und LT-664, LT-660 mit LT-135 und LT-664, LT-664 mit LT-626 und LT-513, LT-669 mit LT-658.

**Kommentar an bestehenden Tickets:** LT-513 (Technik), LT-626 (API-Frage beantwortet), LT-603 (Gegner-Auren möglich, Abklingzeiten nicht), LT-267 (Schwungtimer schon so), LT-604 (keine Hilfe).
