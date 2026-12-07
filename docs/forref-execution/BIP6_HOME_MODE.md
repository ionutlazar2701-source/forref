# Bip 6 · Rectangular home mode

The rectangular watch home uses Figma's [Home_Mode_Option](https://www.figma.com/design/8eNkAxIUDXKrfkN4zg5bnK/FORREF-WATCH?node-id=49-136) component in the [rectangular Home_Screen](https://www.figma.com/design/8eNkAxIUDXKrfkN4zg5bnK/FORREF-WATCH?node-id=49-140) composition. The full rows open Train, Officiate and Settings in that order. The screen has no subtitles and does not scroll. The Figma brand slot is intentionally empty. Round watch home and all three destinations are unchanged.

On the 390×450 Bip 6 the layout leaves the native status bar clear and fits two equal 96 px primary rows, two 320×1 px gradient dividers, and a 64 px Settings row. Primary labels are 32 px; Settings is 20 px in the secondary text color. The rectangular assets use a Latin and Romanian subset of Inter Medium from [Inter v4.1](https://github.com/rsms/inter/releases/tag/v4.1), with its SIL Open Font License alongside the font. The divider rasterizes the Figma gradient from `#3FC3BE` to `#2796D6` at its original 320×1 px size.

## Bip 6 preview

Install **in place** via **Zepp → Profile → Amazfit Bip 6 → Developer Mode** using the `FORREF-1.0.123-Bip6-install.png` preview QR. Its expiry is **14 December 2026 at 20:37:55 EET (Europe/Bucharest)**. Do not uninstall or clear storage. This preview uses App ID `29566` and the installed build 122 code plus just the home change (`de853e2`). It does not include the experimental watch-to-phone voice request.

The package stamp is `bip6-home-123` at functional revision `83cb751fd4d393cc3851c0a32ba41a720a561bfe` on the isolated preview source. `29566-FORREF-1.0.123-20261207183751.zab` has SHA-256 `7d71e9ca8de2c38cf7280af4ef3107841e8d39f2bc84d520df421a8332a115ec`.

**LOCAL GATE REQUIRED:** On a physical Bip 6, open FORREF and check that all three rows and both hairlines are visible below the status bar. Tap each row, including near its edge, and check its destination. Back should return to Home. Repeat with Romanian selected and check the accents. No matching phone update or pairing change is needed for this home screen.
