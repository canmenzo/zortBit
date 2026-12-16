# Pulse as a native app (Capacitor)

`mobile/` is a thin [Capacitor](https://capacitorjs.com) shell: an Android and iOS app that opens **your** Pulse server
in a native WebView. Pulse is self-hosted, so one build works for every server: on first launch the app asks for the
server's address and remembers it. The web app inside is the deployed site, so a deploy reaches the app at once; only
a change in `mobile/` needs a new build.

```mermaid
flowchart TD
  L[Launch] --> S{Server saved?}
  S -- no --> P[Bundled picker: enter https:// address]
  P --> C{Server answers?}
  C -- no --> P
  C -- yes --> V[Save, restart the WebView on that server]
  S -- yes --> V
  V --> W[Pulse, as deployed]
  W -- network error or 5xx --> E[Bundled error page: Try again, Change server]
  E --> V
  E --> P
  H[Long-press icon: Change server] --> P
```

## What is in it

| Piece | Where | Notes |
|---|---|---|
| Config | `mobile/capacitor.config.json` | App id, name, background, `errorPath`. No `server.url`: the server is chosen at runtime. |
| Picker | `mobile/www/index.html` | Bundled. Normalises the address to an `https://` origin and checks that it answers (any HTTP status counts, so a sign-in redirect from an access proxy passes). |
| Error page | `mobile/www/error.html` | Bundled and self-contained. Shown when the server can't be reached or answers 5xx; Pulse's own 404s stay visible. Asks whether Tailscale is connected with its DNS on for a `*.ts.net` server (those names resolve only through Tailscale DNS), and tries again when the app comes back to the foreground. |
| Android runtime | `mobile/android/app/src/main/java/.../MainActivity.java`, `ServerStore.java`, `PulseServerPlugin.java`, `ShellWebViewClient.java` | The app's origin stays the bundled `https://localhost`; the saved server is loaded as a plain page that `ShellWebViewClient` lets into the WebView. System Back walks the server's history. |
| iOS runtime | `mobile/ios/App/App/PulseShell.swift`, `SceneDelegate.swift`, `WidgetBridge.swift` | Sets the saved server through `instanceDescriptor()`, and answers plugin calls only from the bundled `capacitor://localhost` pages. `ShellNavigation` wraps Capacitor's navigation delegate: a main-frame 5xx loads the error page (Capacitor has no response check on iOS), and a cancelled load doesn't. `WidgetBridge` hands the widgets their cookies and opens widget taps ([Widgets](#widgets-ios)). |
| iOS widgets | `mobile/ios/App/ZortBitWidgets/` (extension target), `mobile/ios/App/WidgetUI`, `mobile/ios/App/WidgetData` | The `ZortBitWidgets` WidgetKit extension (`dev.menzo.zortbit.widgets`), embedded in the app. Its one file is glue; the two local packages hold the views and the data layer. |
| `PulseServer` plugin | both | `get()`, `set({ url })`, `pick()`. `set` and `pick` restart the WebView. Callable from the bundled pages only. |
| Change server | Android `res/xml/shortcuts.xml`, iOS `UIApplicationShortcutItems` | Long-press the app icon. |
| Icons and launch screens | `mobile/scripts/gen-assets.py` → `mobile/assets/` → `pnpm assets` | Same mark and colours as the PWA icons. |
| CI | `.github/workflows/mobile.yml`, `.github/workflows/ios.yml` | `mobile.yml` (upstream's) builds the APK and signs and publishes it when the secrets are set. `ios.yml` (this fork's) runs the widget package tests and builds the unsigned IPA ([This fork](#this-fork-zortbit)). |

Navigation stays on the server (same scheme, host and port) and on `*.cloudflareaccess.com` (Cloudflare Access
sign-in). Any other host opens in the system browser. Behind a different sign-in proxy (Authelia, Authentik, …), add
its host to `AUTH_HOST_SUFFIX` in `ServerStore.java` and `authHosts` in `PulseShell.swift`.

Neither the server nor its sign-in proxy can reach native code: Capacitor's plugins (including `CapacitorHttp`, which
skips CORS) answer only the bundled picker and error page. On Android the bridge is injected only into the app's own
`https://localhost` origin, and the app refuses to open a server on a WebView too old for origin-scoped messaging; on
iOS a message handler drops calls from any other origin.

## Build for Android

Needs Node 24, pnpm, JDK 21 and the Android SDK (platform 36, via Android Studio or `sdkmanager`).

```sh
cd mobile
pnpm install
pnpm apk:debug            # android/app/build/outputs/apk/debug/app-debug.apk
pnpm android              # or open the project in Android Studio
```

### Sign a release

Make a key once, and keep it (and its passwords) safe and out of the repo. Every update must be signed with the same
key, or users have to uninstall first.

```sh
keytool -genkeypair -v -keystore ~/pulse-release.jks -alias pulse -keyalg RSA -keysize 4096 -validity 10000
```

Point the build at it in `mobile/android/keystore.properties` (gitignored):

```properties
storeFile=/Users/you/pulse-release.jks
storePassword=…
keyAlias=pulse
keyPassword=…
```

Then `pnpm apk` builds `android/app/build/outputs/apk/release/app-release.apk`. Copy it to the phone and open it
(allow installs from that source). Uninstall a PWABuilder APK of the same site first, or you will have two icons.

### CI and releases

Set these repository secrets and `.github/workflows/mobile.yml` signs the APK on `main` and on manual runs, and
attaches it to a GitHub release for a `mobile-v*` tag (`git tag mobile-v0.1.0 && git push origin mobile-v0.1.0`).
Pull requests build an unsigned release as a check.

| Secret | Value |
|---|---|
| `PULSE_KEYSTORE_BASE64` | `base64 -i pulse-release.jks` |
| `PULSE_KEYSTORE_PASSWORD`, `PULSE_KEY_ALIAS`, `PULSE_KEY_PASSWORD` | As above |

The version code is the workflow run number, so each CI build installs over the last.

## Build for iOS

Needs a Mac with Xcode, and an Apple Developer account to install on a phone for longer than a week or to use
TestFlight.

```sh
cd mobile
pnpm install
pnpm exec cap sync ios
pnpm ios                  # opens Xcode
```

In Xcode, pick your team under Signing & Capabilities (change the bundle id if `dev.menzo.zortbit` is taken for
your team), then run on a device, or Product › Archive for TestFlight.

## This fork (zortBit)

This is canmenzo/zortBit. The app is named **zortBit** with the bundle id and Android `applicationId`
`dev.menzo.zortbit`; the Android Java package stays `io.github.adityaongit.pulse` so upstream merges stay clean.
The version lives only in `mobile/package.json`; the build script passes it to Xcode.

### Unsigned IPA

On a Mac with Xcode, Node and pnpm, from any directory:

```sh
mobile/scripts/build-ipa.sh
```

It refuses a dirty git tree, runs `pnpm install --frozen-lockfile` and `cap sync ios`, and builds Release for
`iphoneos` with code signing off. The build number is the commit count (`BUILD_NUMBER`, else 1, in a copy without
`.git`). It writes `.scratch/dist/zortBit-ios-v<version>-unsigned.ipa` at the repo root and prints the bundle id,
version and SHA-256. Derived data goes to `.scratch/dd`. It fails unless the app carries
`PlugIns/ZortBitWidgets.appex` with the app's bundle id plus `.widgets` and the same version and build number.

The IPA carries no signature and no entitlements, so any Apple ID can re-sign it: sideload it with a re-signing tool
(Sideloadly, AltStore, …) and a free Apple ID. A free Apple ID's signature lasts 7 days; re-sign and reinstall
before it runs out.

### Signed APK

With JDK 21 (`JAVA_HOME`), the Android SDK (`ANDROID_HOME`, platform 36) and a signing key from
[Sign a release](#sign-a-release) (`keystore.properties` or the `PULSE_KEYSTORE_FILE`, `PULSE_KEYSTORE_PASSWORD`,
`PULSE_KEY_ALIAS` and `PULSE_KEY_PASSWORD` variables):

```sh
mobile/scripts/build-apk.sh
```

It mirrors the IPA script (clean tree, same version and build number), runs `cap sync android` and
`./gradlew testDebugUnitTest assembleRelease`, writes `.scratch/dist/zortBit-android-v<version>.apk` and prints the
signing certificate and SHA-256. Keep using the same key, or Android refuses the update until the app is uninstalled.

Releases are tagged `zortbit-v<version>` (`zortbit-v0.2.0`). `.github/workflows/ios.yml` runs on GitHub's macOS
runners: on pushes to `main` that touch the iOS app it runs the `WidgetData` and `WidgetUI` package tests on the
newest iPhone simulator and uploads the IPA as an artifact. On a `zortbit-v*` tag it also checks that the tag
matches `mobile/package.json` and publishes the IPA on a release whose notes carry the two `Required Notice:` lines
from `LICENSE`. Without Actions, build the IPA on the Mac and run `gh release create zortbit-v<version>` by hand.

### Connect Google on iPhone

Connect Google opens in Safari, which has its own Pulse session. Sign in to the server in Safari once and connect
Google there; the server keeps the connection, so the app uses it from then on.

### Widgets (iOS)

Home Screen and Lock Screen widgets show today's scores without opening the app. They read one route,
`GET /api/widget/summary` (`src/app/api/widget/summary/route.ts`), which returns a `WidgetSummary` for the signed-in
user's day, built in `src/server/queries/widget.ts` from the same helpers as Home. So a widget never disagrees
with Home. `src/server/queries/widget.example.json` is the canonical payload, and
`mobile/ios/App/WidgetUI/Tests/WidgetModelTests/Fixtures/summary.json` must stay byte for byte the same.

| Kind | Families | Opens |
|---|---|---|
| `recovery` | small, medium, Lock circular | `/recovery` |
| `strain` | small, Lock circular | `/strain` |
| `energy` | small, medium, Lock circular | `/` |
| `sleep` | small | `/sleep` |
| `stress` | small | `/health/stress` |
| `planner` | small, medium, Lock rectangular, Lock inline | `/sleep` |
| `today` | medium, large, Lock rectangular, Lock inline | each ring its screen, the rest `/` |
| `pulseAge` | Lock rectangular | `/health/healthspan` |

Taps open the app through `zortbit://open?path=<path>`. `DeepLink.path(from:)` accepts only the paths in the table.

**Credentials.** The extension is a separate process with no WebView, so the app hands it the WebView's cookies for
the saved server's host (the Cloudflare Access token and the Pulse session) through the App Group container, in
`widget-link.json`. The extension replays them on an ephemeral `URLSession`, only to that host (a secure cookie only
over HTTPS), and never follows a redirect. No server code, token table or Cloudflare change is involved. Changing the
server clears the link, so cookies never go to another host. Signing out, or the Access session lapsing after 30
days, turns the widgets to "Oturum açılmamış" until the app is opened and signed in again.

**App Group.** iloader rewrites the group id per team (`group.dev.menzo.zortbit.<TEAM>`), so `AppGroup.id` reads it
from the signing profile at runtime and falls back to `group.dev.menzo.zortbit` without one. If a widget stays signed
out on the phone while the app is signed in, this lookup is the first thing to check.

**Refresh.** Every kind shares one cached snapshot (`widget-snapshot.json`): a fetch under 10 minutes old answers
without a request, so eight widgets cost one request. Widgets reload every 30 minutes, every 15 after a failed
request or while last night's sleep is awaited between 05:00 and 11:00, and hourly between 00:00 and 05:00. The
server syncs every 15 minutes, so faster polling would only spend WidgetKit's budget. Data turns stale two hours
after the fetch or at the next local midnight. Opening the app refreshes every widget at once.

**States.** A widget never shows a made-up number. A missing value is "--" and the layout stays put.

| State | What the widget shows |
|---|---|
| Value missing | "--", and the metric's reason ("Dün gecenin uykusu bekleniyor", "Kalibrasyon: 3 gece kaldı", ...) |
| Provisional value | The value, with "GEÇİCİ" beside the label (Home Screen only) |
| Stale | Last values faded, "Son veri 07:12" |
| Server unreachable | Last values faded, "Sunucuya ulaşılamadı" |
| Signed out | All "--", "Oturum açılmamış · Bağlanmak için dokun" |
| Google disconnected | Values as sent, "Google bağlantısı koptu" |

Lock Screen widgets have no status line: they show "--" and keep their shape.

**Code.** Two local Swift packages hold almost all of it, so `xcodebuild test` reaches it without the app:

- `mobile/ios/App/WidgetUI` has two products. `WidgetModel` holds the payload types, `WidgetSnapshot`, `DeepLink`
  and sample summaries. `WidgetUI` holds every view behind `WidgetRootView(kind:snapshot:)`; all widget copy is in
  `Sources/WidgetUI/Copy.swift` (English, like the app).
- `mobile/ios/App/WidgetData` loads, classifies and caches the summary, and plans the timeline.
- `mobile/ios/App/ZortBitWidgets/ZortBitWidgets.swift` is the extension target's only file: one `StaticConfiguration`
  per kind, each rendering `WidgetRootView` from `SummaryLoader` and `TimelinePlan`.
- `mobile/ios/App/App/WidgetBridge.swift` is the app side. It copies the cookies when the app becomes active or goes
  to the background and after a server page loads, refreshes every widget when they changed or the app came to the
  front, clears the link on a server change, and opens `zortbit://open` taps (cold start and while running) through
  `SceneDelegate`.

To add a widget: add the case to `WidgetKind`, its families in `WidgetKind+Info.swift`, a view in `WidgetUI`
routed from `WidgetBody`, and its strings in `Copy.swift`. Link only through `Dest`; a test checks every
destination against `DeepLink.paths`. Then run the package tests on any iOS 17 or later simulator (`SIM` is its name). They render every kind in every
state into PNGs:

```sh
cd mobile/ios/App/WidgetUI
TEST_RUNNER_SNAPSHOT_DIR=$PWD/.build/snapshots xcodebuild test -scheme WidgetUI-Package \
  -destination "platform=iOS Simulator,name=$SIM"
```

The PNGs are `ImageRenderer` approximations. WidgetKit's tinting and vibrancy show only on a device.

The widget packages need iOS 17, the floor for WidgetKit's `containerBackground`.

**No Live Activity.** A live Strain or heart rate card would need APNs, which a free signing team lacks; a WebView
shell has no background runtime to update it; and the server has no workout in progress to show, since workouts
arrive finished through Google Health. A card frozen at its starting numbers would break the no made-up numbers rule.

## Rebrand it for your fork

1. **App id and name.** `appId` and `appName` in `mobile/capacitor.config.json`; on Android also `namespace` and
   `applicationId` in `android/app/build.gradle`, the Java package folder, `package_name` in `strings.xml` and the
   shortcut's `targetPackage` and action; on iOS the bundle id in Xcode and the shortcut type in `Info.plist` and
   `PulseShell.swift`.
2. **Icons and launch screens.** Change the mark in `mobile/scripts/gen-assets.py` and run `pnpm assets`.

## What the app does differently from the PWA

| | Android app | iOS app | PWA |
|---|---|---|---|
| Any Pulse server from one install | Yes | Yes | Yes (it is the site) |
| Push notifications | No: Web Push doesn't run in a WebView | No | Yes |
| Connect Google | Opens in the browser, which must be signed in to Pulse | Same | In place |
| Offline copy of the last pages | Yes (Pulse's service worker runs in the WebView) | No (WKWebView runs service workers only for app-bound domains) | Yes |
| Long-press shortcuts | Change server | Change server | Check in, Recovery, Sleep |
| Back | System back walks the page's history; on the first page the app goes to the background | Edge swipe walks the page's history; the header's Back works too | As the browser |

## Decisions and dead ends

- **A shell, not a Trusted Web Activity.** A TWA (PWABuilder, [pwa.md](pwa.md#android-apk-with-pwabuilder)) is
  verified against one site's `assetlinks.json`, so each self-hoster has to build and sign their own APK. The shell
  loads any server, and its own pages (picker, error page) work before any server is set.
- **The server is chosen at runtime, not baked in,** and restarting the WebView switches it. Android does not use
  `server.url` at all: that would make the server the app's origin and hand it the native bridge. iOS sets it in
  `instanceDescriptor()`, with a trailing slash because Capacitor matches app URLs by prefix
  (`https://pulse.example.com` would also match `https://pulse.example.com.evil.test`), and filters the bridge's
  messages by origin.
- **The server is untrusted.** A mistyped or hostile address must not get native plugins, so only bundled pages do.
- **No prefilled server.** The app is for any Pulse, so the picker starts empty.
- **HTTPS only.** Android blocks cleartext by default, and a session cookie over plain HTTP would be readable on the
  network. For a LAN dev server use a tunnel ([pwa.md](pwa.md#test-it)).
- **Not yet:** native push (FCM/APNs on the server, beside Web Push) and an in-app Connect Google (a one-time handoff
  token so the browser doesn't need its own Pulse session, and a deep link back to the app).
