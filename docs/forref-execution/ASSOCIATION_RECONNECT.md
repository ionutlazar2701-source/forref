# Keep the pairing; reconnect for sync

The phone–Watch **association** is a verified local record on each device. The live Zepp RPC and FMobile's debug loopback listener are temporary. Closing an app, losing Bluetooth, or rebooting a device does not call for a new comparison code if both association records survived and still match.

- FMobile restores its listener on launch and resume. If the port is temporarily busy, it tries once more without opening Settings. The listener binding is not proof of Watch reachability.
- **Match Docs → List Phone Offers** and a selected download open or reuse the Zepp link. On a timeout or transport failure they retry the same scoped request once. A failed RPC socket may be replaced; an already healthy link is reused while the phone becomes reachable. **Verify Connection** is optional and uses the same bounded recovery.
- A retry may not cross an app visit or an association change. Wrong, revoked, missing or unreadable associations never become authorized through a transport retry. Only a new explicit pairing can create a new relationship.
- A match offer is temporary. If FMobile restarts while the offer was pending, select the match again on the phone. This reuses the already issued bytes and the same assigned Watch; it is not pairing. Received copies stay available offline.

Android and Zepp must be available to serve requests. The current debug transport cannot keep responding after either app has been force-stopped, during a device reboot, or when Bluetooth is unavailable. Reopen FMobile and Zepp after a reboot or force-stop; then sync from the Watch without another comparison. There is no background polling, automatic re-pairing, or new requirement for phone or network during a match.

## Physical acceptance — LOCAL GATE REQUIRED

Only test with the in-place validation builds, after the [scratch filesystem check](SIMPLE_DATA_EXCHANGE.md#physical-validation). Preserve App ID `29566`, Android app ID and signer, both installation IDs, and all data. Do not clear storage or uninstall.

| Build | In-place package |
|---|---|
| Bip 6 `1.0.115` (115), `association-reconnect-115` | [ZAB](https://cursor.com/agents/bc-1b409ef7-db6d-4734-859e-a7789d3a4ae8/artifacts?path=%2Fopt%2Fcursor%2Fartifacts%2F29566-FORREF-1.0.115-20261206144758.zab), SHA-256 `a442c690eca2624b13df7aa242722182053101c8acd69fb5ca8db2e75943dee9`. Scan the [QR](https://cursor.com/agents/bc-1b409ef7-db6d-4734-859e-a7789d3a4ae8/artifacts?path=%2Fopt%2Fcursor%2Fartifacts%2FFORREF-1.0.115-Bip6-install.png) in Zepp Developer Mode. It expires on **13 December 2026 at 16:48:01 EET (Europe/Bucharest)**. To regenerate, run `npx --yes @zeppos/zeus-cli@1.10.3 preview -t "Amazfit Bip 6"` from `apps/forref_watch_zepp` at `a6eb3ac7f052bf38253fdbf3596cc12175e791a4`. |
| Android debug `0.0.1` (115), `com.refapp.referee_phone` | [APK archive](https://cursor.com/agents/bc-1b409ef7-db6d-4734-859e-a7789d3a4ae8/artifacts?path=%2Fopt%2Fcursor%2Fartifacts%2FFMobile-Reconnect-0.0.1-115-debug.apk.gz), SHA-256 `80369130af1bd2ad6e6899378c4186ee4d9caf339742415b01788a94da74f90b`. Unpacked APK SHA-256 `ec9022b203cb74ede023de546e7d43e276f5f3395389dcf0d52f539115a7d189`. The signer SHA-256 `b7ffa1edbcf73c2ab6d159da519bf61c63a4ca09d5374547681a82b557166158` matches the previous validation package. [Compare the signer on the installed APK](SIMPLE_DATA_EXCHANGE.md#physical-validation) before using `adb install -r`; unpack the archive with `gzip -dk`. |

1. Pair once, then offer a disposable match. Download it on Bip 6 and record its ID, byte count and hash from the diagnostics.
2. Separately close and reopen FMobile, close and reopen the Zepp app, close and reopen FWatch, restart the Watch, and restart Android. For each case, with both phone apps available, discover and fetch from **Match Docs** without **Connect**, **Pair Phone**, or **Verify Connection**. Re-offer the same match if FMobile restarted.
3. Interrupt Bluetooth while fetching; restore it. If the bounded retry has already finished, tap the sync action again. The same association and original bytes must be accepted. With the phone still force-stopped, expect a connection-unavailable message, not automatic revocation.
4. Confirm one local copy, no new comparison code during normal recovery, and a distinct result for explicit offline unpair: after reconnect the retired association must still be refused. Report the first failure, including whether the applications were open and whether the devices had finished rebooting.

The software test uses an actual Flutter loopback listener and the Zepp JavaScript Side Service packet adapter with simulated RPC. It closes the phone listener, reopens it on the same port, starts a fresh Watch test process, drops the first successful fetch reply, and verifies that the retry keeps exact issued bytes with no duplicate. This is not Bluetooth or firmware certification.
