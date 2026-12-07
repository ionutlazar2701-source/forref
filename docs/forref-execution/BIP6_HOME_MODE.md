# Bip 6 · Rectangular home mode

The rectangular watch home uses Figma's [Home_Mode_Option](https://www.figma.com/design/8eNkAxIUDXKrfkN4zg5bnK/FORREF-WATCH?node-id=49-136) component in the [rectangular Home_Screen](https://www.figma.com/design/8eNkAxIUDXKrfkN4zg5bnK/FORREF-WATCH?node-id=49-140) composition. The full rows open Train, Officiate and Settings in that order. The screen has no subtitles and does not scroll. The Figma brand slot is intentionally empty. Round watch home and all three destinations are unchanged.

On the 390×450 Bip 6 the layout leaves the native status bar clear and fits two equal 96 px primary rows, two 320×2 px gradient dividers, and a 64 px Settings row. Primary labels are 32 px; Settings is 20 px in the secondary text color. Romanian labels are **Antrenează**, **Arbitrează**, and **Setări**. The font is a Latin and Romanian subset of [Inter v4.1](https://github.com/rsms/inter/releases/tag/v4.1) Medium, with its SIL Open Font License alongside it.

Each label belongs to its native button; no text widget covers the touch area. The button gives pressed feedback. The two dividers use native fills from Figma's `#3FC3BE` to `#2796D6`, avoiding the scaled image used in preview 123. This does not change touchscreen sensitivity, sporting controls, or round Home.

## Bip 6 preview 124

Install **in place** via **Zepp → Profile → Amazfit Bip 6 → Developer Mode** using `FORREF-1.0.124-Bip6-install.png`. It expires **14 December 2026 at 21:00:03 EET (Europe/Bucharest)**. Do not uninstall or clear storage. App ID `29566`; this updates the prior UI-only preview and does not include the experimental watch-to-phone voice request.

The package stamp is `bip6-home-124` at functional revision `6df6ee68cbc01b114af812498663cc24c20b98fc` on the isolated preview source. `29566-FORREF-1.0.124-20261207185959.zab` has SHA-256 `0406dfe5bbdfadb9e629ad667d304a57775b527cc960849e632bced813568a47`.

**LOCAL GATE REQUIRED:** On a physical Bip 6, check that both dividers appear. Single-tap the middle of Officiate and Settings and then near the edges, returning Home between taps. Check that the right screen opens on the first tap. Repeat with Romanian selected and check the accents. No phone app update or pairing change is needed for Home.
