# Bip 6 · Rectangular home mode

The rectangular watch home uses Figma's [Home_Mode_Option](https://www.figma.com/design/8eNkAxIUDXKrfkN4zg5bnK/FORREF-WATCH?node-id=49-136) component in the [rectangular Home_Screen](https://www.figma.com/design/8eNkAxIUDXKrfkN4zg5bnK/FORREF-WATCH?node-id=49-140) composition. The full rows open Train, Officiate and Settings in that order. The screen has no subtitles and does not scroll. The Figma brand slot is intentionally empty. Round watch home and all three destinations are unchanged.

On the 390×450 Bip 6 the layout leaves the native status bar clear and fits two equal 96 px primary rows, two 320×2 px gradient dividers, and a 64 px Settings row. Primary labels are 32 px; Settings is 20 px in the secondary text color. Romanian labels are **Antrenează**, **Arbitrează**, and **Setări**. The font is a Latin and Romanian subset of [Inter v4.1](https://github.com/rsms/inter/releases/tag/v4.1) Medium, with its SIL Open Font License alongside it.

Each label belongs to its native button; no text widget covers the touch area. The button gives pressed feedback. The two dividers use native fills from Figma's `#3FC3BE` to `#2796D6`, avoiding the scaled image used in preview 123. This does not change touchscreen sensitivity, sporting controls, or round Home.

The launcher icon is the official FORREF mark from the design library. Square watches, including Bip 6, use the 124×124 file because that is the Bip 6 launcher size, so the packager keeps it instead of scaling another image. Round watches use the 248×248 file.

## Bip 6 preview 131

A training session records heart rate, accepted distance, and top speed, and stores the accepted GPS path for the phone. The path is not drawn. Install in place over preview 130 with `FORREF-1.0.131-Bip6-install.png`. Package `29566-FORREF-1.0.131-20261208095440.zab`, 1,150,214 bytes, SHA-256 `69790123b3e8763cf0851f56ac4eaf1f9a56838dafb3ccc922f334c87ada9769`. It expires **15 December 2026 at 11:55 EET (Europe/Bucharest)**. Do not uninstall or clear storage. The phone history of these measurements needs a debug rebuild. The path rules are in [TRAINING_TRACK.md](TRAINING_TRACK.md).

## Bip 6 preview 130

Matches, training plans, received matches, sanctions, card recipients, reasons, and first-half events scroll. Previous and Next are gone. Back stays at the bottom of those lists. Install in place over preview 129 with `FORREF-1.0.130-Bip6-install.png`. Package `29566-FORREF-1.0.130-20261208092444.zab`, 1,141,263 bytes, SHA-256 `55360def84c9f6794ff66d6d5d4f77fdc87650c4bd00f30ab10a22d4c02e85e4`. It expires **15 December 2026 at 11:25 EET (Europe/Bucharest)**. Do not uninstall or clear storage.

## Bip 6 preview 129

Synchronize now waits for the phone to confirm that exact training session. The watch then deletes the finished session and keeps the plan. Install in place over preview 128 with `FORREF-1.0.129-Bip6-install.png`. It expires **15 December 2026 at 11:01 EET (Europe/Bucharest)**. Do not uninstall or clear storage. The package and checks are in [TRAINING_SESSION.md](TRAINING_SESSION.md).

## Bip 6 preview 128

The training summary no longer returns to itself when Back is tapped. Synchronize is on that screen. Install in place over preview 127 with `FORREF-1.0.128-Bip6-install.png`. It expires **15 December 2026 at 10:44 EET (Europe/Bucharest)**. Do not uninstall or clear storage. The package and checks are in [TRAINING_SESSION.md](TRAINING_SESSION.md).

## Bip 6 preview 127

Train now runs a stored plan on the watch. The install, the software evidence, and the physical checks are in [TRAINING_SESSION.md](TRAINING_SESSION.md). Install in place with `FORREF-1.0.127-Bip6-install.png`. It expires **15 December 2026 at 09:57:32 EET (Europe/Bucharest)**. The phone side of the same session is a debug APK because the existing watch link runs only in a debug build.

## Bip 6 preview 126

Officiate and Settings draw before they read match files. Officiate shows **MATCHES LIST** and **LOADING MATCHES**, then fills the verified rows from one catalogue read. Opening the list again in the same session draws those remembered rows first and reads again after the screen is up. Settings shows its menu with **ACTIVATION TEST READING**, then replaces that line from the gate file. Train is unchanged. The matches page still carries the match reader, so its package is larger than Train; the catalogue read is no longer in front of the first paint. Opening a match still checks that match's own files.

Install **in place** via **Zepp → Profile → Amazfit Bip 6 → Developer Mode** using `FORREF-1.0.126-Bip6-install.png`. It expires **15 December 2026 at 00:38:35 EET (Europe/Bucharest)**. Do not uninstall or clear storage. App ID `29566`; this updates the prior UI-only preview and does not include the experimental watch-to-phone voice request.

The package stamp is `bip6-list-126` at functional revision `a56c283cd765b368db38402c6b308e2f2c2a2003` on the isolated preview source. `29566-FORREF-1.0.126-20261207223830.zab` has SHA-256 `07f9b8fb41ee3e2653877bcaea0cc8d1948d64aa29faa93da6f47b5815b856cf`.

**LOCAL GATE REQUIRED:** On a physical Bip 6, from Home, tap Train, then Officiate, then Settings, returning Home between taps. Train stays immediate. Officiate shows MATCHES LIST at once and then the stored matches. Settings shows its menu at once and then the stored activation line. Open one listed match and confirm it is the real match. No phone app update is needed.

## Bip 6 preview 125

Install **in place** via **Zepp → Profile → Amazfit Bip 6 → Developer Mode** using `FORREF-1.0.125-Bip6-install.png`. It expires **14 December 2026 at 21:32:40 EET (Europe/Bucharest)**. Do not uninstall or clear storage. App ID `29566`; this updates the prior UI-only preview and does not include the experimental watch-to-phone voice request.

The package stamp is `bip6-icon-125` at functional revision `b583ad98d68bed0b1b70ff6aea18a979f1efc4ee` on the isolated preview source. `29566-FORREF-1.0.125-20261207193236.zab` has SHA-256 `deff85df5b7acd4ae3c770bdea7c5d326d7143fe4e60f11fb959a00ca926083f`.

**LOCAL GATE REQUIRED:** On a physical Bip 6, open the app list and confirm the FORREF icon is the navy circle with the white and turquoise mark. No phone app update is needed.

## Bip 6 preview 124

Install **in place** via **Zepp → Profile → Amazfit Bip 6 → Developer Mode** using `FORREF-1.0.124-Bip6-install.png`. It expires **14 December 2026 at 21:00:03 EET (Europe/Bucharest)**. Do not uninstall or clear storage. App ID `29566`; this updates the prior UI-only preview and does not include the experimental watch-to-phone voice request.

The package stamp is `bip6-home-124` at functional revision `6df6ee68cbc01b114af812498663cc24c20b98fc` on the isolated preview source. `29566-FORREF-1.0.124-20261207185959.zab` has SHA-256 `0406dfe5bbdfadb9e629ad667d304a57775b527cc960849e632bced813568a47`.

**LOCAL GATE REQUIRED:** On a physical Bip 6, check that both dividers appear. Single-tap the middle of Officiate and Settings and then near the edges, returning Home between taps. Check that the right screen opens on the first tap. Repeat with Romanian selected and check the accents. No phone app update or pairing change is needed for Home.
