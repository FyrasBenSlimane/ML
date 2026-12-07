# Fulla UI: what the team built and what Fyras can reuse

Survey of `lib/` on the `fulla` branch (about 23,000 lines of Dart). Everything is read from the code; nothing has been run, because Flutter isn't installed on this Mac.

## 1. Two spaces, two styles

| | Patient side | Doctor side |
|---|---|---|
| Entry | `screens/home_screen.dart`: 6 `FloatingPlanet`s on a `SpaceBackground` | `screens/doctor_screen.dart`: a plum sidebar (`kPrune`) with a `_menu` index; in narrow layout, `IconButton`s in the top bar |
| Style | "Clay / 3D": `widgets/fx3d.dart` | Flat "pro tool": `widgets/flat.dart` |
| Background | `Aurora(base: [2 pastel colours])` | `kPage` (#F7F3F6) |
| Cards | `ClayCard(radius: 30–34, shadow:, bottom:)` | `Card2D` (white, thin `kLine` border) |
| Buttons | `Pill3D(color:, height: 52)` | `Button2D(color:, outlined:)` |
| Choices | big tappable tiles (`AnimatedContainer`) | `Chip2D(selected:)`, `Slider`, ± steppers |
| Gauges | `GlossBar`, `Orb`, `Heart3D`, `Flower3D` | `Bar2D`, `StatusChip`, `Dot2D` |
| Motion | `TweenAnimationBuilder` (slide-in, elastic scale), `celebrate(context)` heart burst after any save | `Reveal(delay: 80/180/280…)` staggered cards, animated counters |
| Tone | "tu", soft words, **never a score, never the word "risque"** | "vous"; numbers, thresholds, SHAP; footer "le médecin décide" |

Colours always come from `theme.dart` (`NsColors`): `pink`, `violet`, `ink`, `sub`, `ok` (green), `doubt` (orange), `alert` (pink-red). Titles use `brandTitle(size:)`.

## 2. Each member's UI

| Member | Patient side | Doctor side | Patterns worth copying |
|---|---|---|---|
| **Emna** | Planète Pétale: an `AvatarChat` questionnaire (voice + `QuickReplies`), `IntroScreen`, `LabScreen`, light table, appointment screen | "Caravane" tabs: received cases (`CaravaneInbox`, `StatusChip`, `EmptyState`), lab, light table | Chat with an avatar (`widgets/chat_kit.dart`), a proposed message the doctor can edit before sending |
| **Fatma** | Planète Soin: `CarePlanView`, i.e. the doctor's decision shown as hearts 1-2-3 joined by `GlossBar`, plus a poetic `SoinExplorer`, plus a "J'ai une question" `Pill3D` that opens an input | `CarePlanPanel`: patient `Chip2D`s, record with `Slider` and steppers, **threshold slider with live counters ("sur 100…")**, a "Et si… ? Ce qui a pesé" SHAP card, **"Aperçu · ce que la patiente reçoit"** card, decision chips, send | Live threshold slider; preview of what the patient will see; empty state with a `Flower3D` ("arrivera ici") |
| **Fayçal** | Planète Racines: `FamilleScreen`, i.e. one `ClayCard` with 4 tappable faces, then "Envoyer au médecin", then `saveAnswers`, then `celebrate` | "Double lecture": 2 tabs (`Chip2D`): family tree (`CustomPaint`) and a "Négatoscope du jour" board; risk card with a "moyenne" marker and a threshold marker on a bar; "départ X % → Y %" waterfall. "Biopsie évitable": a doctor-vs-AI duel, security slider, avoided-biopsies counter | Score bar with **population average and threshold markers**; waterfall of contributions; "the AI's answer stays hidden until you answer" |
| **Ryma** | Pinky Promise: a separate world with its own design system (`ryma_ui.dart`: `RymaColors`, `GlassCard`, `PrimaryButton`, `StatusPill`, `SoftProgress`, `StreakRing`), the fairy Richa, a garden, friends, streaks, FR/EN/AR | `PinkyDoctorPanel` (flat, `Slider`, `PinkyExplanation`: SHAP, counterfactuals, closest cases) | Streaks and rings for follow-up over time, `SoftProgress`, i18n. **Self-contained in memory: it does not write to the store**, so don't depend on it |

Shared store API (`store.dart`, `FullaStore.instance`): `patients`, `byUid`, `current` / `currentUid`, `saveAnswers`, `saveScore`, `sendMessage`, `setAppointment`, `sendCarePlan`, `askQuestion`. Fatma's plan has its own `CarePlan` type; Fayçal reuses `answers` (the key `'Parentes au 1er degré atteintes'`).

## 3. Where Fyras's current UI stands

`equilibre_panel.dart` (doctor) and `equilibre_screen.dart` (patient) already follow the base patterns: `Aurora` + `ClayCard` + planet header like Fayçal; `Card2D` + `Button2D` + `StatusChip` + `Bar2D` like the others; save through `saveAnswers` like Fayçal.

**What they are missing compared with the team:**

1. **Patient side is plain text.** There is no `Pill3D`, no `GlossBar`, no `celebrate`, and no visual of progress. Fatma and Fayçal both have a tappable or animated centrepiece.
2. **Doctor side has no `Reveal`** staggered entry, and no **wide layout** (`widget.wide` → `Row` of 2 columns), which Fatma and Fayçal both use.
3. **Patient picker:** a `DropdownButton`, where the others use `Chip2D`s.
4. **Score bar:** no markers. Fayçal's bar shows "moyenne" and "seuil"; ours should show the 0.47 threshold.
5. **No "Aperçu · ce que la patiente reçoit" card.** Fatma's pattern fits our "never show the score" rule perfectly.
6. **No demo patient.** Fatma has `Chip2D('Exemple …')`, so the panel works with an empty store (important for a live demo).
7. **Follow-up over 3 months** is only a list. A small 2-point "avant → après" chart with the noise band (± MDC) would be our unique visual, since nobody else shows change over time against lab noise.

**Side effects to know about:**

- Saving a bilan in `answers` makes `p.answers != null`. So the patient appears in **Emna's "Cas reçus" inbox** (`caravane_inbox.dart:62`), and the appointment screen considers her questionnaire answered (`appointment_screen.dart:51`). Fayçal's family answer has the same effect, and Emna's code is guarded (`if (pr.p != null)`), so it doesn't crash; it is only a display side effect.
- Bilans also show as raw lines in the inbox's answer list (`caravane_inbox.dart:217`).

## 4. Ideas that keep Fyras unique (no overlap)

- **Mint identity**: `NsColors.ok` plus the Menthe planet; nobody else is green-first.
- **Time axis**: the 3-month control with a lab-noise band is the only longitudinal view in the app.
- **"Objectif" sliders**: the doctor drags glucose or insulin and watches the score cross the threshold. This is like Fatma's threshold slider, but on a **modifiable lever**, not on the threshold.
- **Patient side**: a "jauge d'équilibre" made of 2 `GlossBar`s (glucose, insulin) moving toward their targets, and a `celebrate` when a re-test shows a real improvement. Still no score and no "risque".
