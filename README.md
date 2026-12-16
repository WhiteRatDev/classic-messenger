# Classic Messenger

An iOS client built from [Telegram's own source][upstream], brought back to the **Telegram 12**
interface, with **Mini Apps removed at the architectural level**, tuned for the **iPhone 8 Plus**
(A11, 3 GB RAM) on **iOS 16.7.15** and packaged as an installable IPA by a GitHub Actions workflow
you can re-run yourself.

This is not an official Telegram app and is not affiliated with Telegram. It is an independent
build of the open-source client, renamed and re-iconed as Telegram's own [API terms][api-terms]
require, for people who want the older interface on a device Apple no longer updates.

| | |
| --- | --- |
| Upstream | [`TelegramMessenger/Telegram-iOS`][upstream], `master` @ `4334a025` |
| App version | 13.5 (upstream), interface restored to Telegram 12 |
| Bundle identifier | `ph.telegra.Telegraph` (kept so containers stay compatible) |
| Display name | Classic Messenger |
| Architecture | arm64, release, device (`release_arm64`) |
| Minimum iOS | reads `MinimumOSVersion` from the built app; installs on 16.7.15 |
| Signing | fake self-signed identity, no Apple signing or APNs, see [Install](#install) |
| Build | [`.github/workflows/build.yml`](.github/workflows/build.yml) on `xcode-27` |
| Verified build | [`build-37964`](https://github.com/WhiteRatDev/classic-messenger/releases/tag/build-37964), evidence in [docs/verification.md](docs/verification.md) |

## What works

- **Chats, groups, channels, secret chats, folders** — the upstream client, unmodified.
- **Voice and video calls** — 1:1 calls, group calls and the CallKit UI are all present and
  untouched; the audio session handling is upstream's.
- **Bot chats, commands, inline queries, payments** — ordinary bot conversations work.
- **Instant View**, media, stickers, reactions, stories — upstream behaviour.
- **The Telegram 12 chat list and Settings tab** — forced in code (`SharedAccountContext`), so
  neither a server killswitch nor a remembered value can switch them to the 13.x redesigns.
- **No liquid glass** — every glass surface (message input panel, navigation bars, context menus,
  the send button, reaction and badge plates, the recording blob, the call status bar) is drawn as
  a flat, opaque Telegram 12 surface, and `UIDesignRequiresCompatibility` keeps iOS 26's own design
  out of the app. See [Liquid glass is removed](#liquid-glass-is-removed).
- **Always-on Power Saving** — Telegram's own Power Saving profile is locked on for the A11: no
  video/GIF autoplay, no looping stickers or emoji, no translucency/blur effects, no background
  work extension and no background autodownload. See
  [Performance on the iPhone 8 Plus](#performance-on-the-iphone-8-plus).
- **A single, fail-closed URL router** — see [Mini Apps](#mini-apps-are-disabled).

## What is limited or unavailable, and why

| Area | State | Why |
| --- | --- | --- |
| Push notifications | **Not delivered** | An unsigned build cannot carry the `aps-environment` entitlement, so APNs never accepts the token. In-app and foreground behaviour is unaffected. |
| Background/closed-app calls | **Not delivered** | Same reason: VoIP pushes (PushKit) need an APNs-enabled signed build. Calls work while the app runs (including in the background under a jailbreak), but a call cannot wake a killed app. |
| Mini Apps, bots' web apps, games | **Disabled** | Deliberate, at every WebView boundary. See below. |
| Attachment-menu bots | **Disabled** | They are Mini Apps. The menu shows an explanation instead of opening one. |
| Bot profile shortcuts that launch a web app | **Disabled** | Same gate, before the app's URL is even fetched. |
| Profile screen | Upstream routing | Telegram 13's Profile v2 follows the server killswitch; this build does not force the old profile. |
| Everything else in 13.5 | Upstream | MTProto, TLS, crypto and security fixes are all the current ones. Nothing was rolled back. |

## Mini Apps are disabled

The switch lives in one module, `submodules/ClassicMessengerPolicy`:

```swift
public static let miniAppsEnabled = false
```

It is a `let`, not a setting: no debug flag, server configuration or URL can turn it back on. The
policy is enforced at every point that can produce a `WebAppController` or hand a URL to one:

| Boundary | File | Behaviour |
| --- | --- | --- |
| The only `WebAppController` factory | `submodules/WebUI/Sources/WebAppController.swift` → `standaloneWebAppController` | Returns an explanation alert instead of a controller |
| Attachment-menu bots | `submodules/TelegramUI/Sources/ChatControllerOpenAttachmentMenu.swift` | Refused before the controller is built |
| In-chat web-app buttons, bot "Open" buttons | `ChatControllerOpenWebApp.swift` → `openWebAppImpl` | Refused before the app's URL is requested |
| Bot apps (`t.me/<bot>/<app>`, `?startapp=`) | `ChatControllerOpenWebApp.swift` → `presentBotApp` | Refused before resolving the app |
| Games | `ChatController.swift` | The game message and its share flow stay; playing is refused |
| The URL router | `submodules/TelegramUI/Sources/OpenUrl.swift` → `openCheckedExternalUrl` | Blocks Mini App launch markers and unknown schemes before Safari or the resolver sees them |

The router allows `http`, `https`, `tg`, `tel`, `mailto` and `calshow`, plus the app's own scheme.
It blocks `startapp`/`appname` markers on Telegram links (`tg://…`, `t.me`, `telegram.me`,
`telegram.dog`) and any other scheme. A stranger's page with `?startapp=` is still an ordinary web
link, because only Telegram's resolver understands that marker.

Mini Apps are *not* merely hidden from menus: a Mini App that is launched by a stale cache entry, a
notification, a deep link or a message button still ends at a factory that refuses it.

## Liquid glass is removed

The upstream client renders its chrome with Apple's liquid glass: `UIGlassEffect` on iOS 26 and
later, and a custom backdrop-blur "glass" on older versions. This build refuses both, so the
interface is the flat Telegram 12 one on every supported iOS, including 16.7.15.

The switch is the same kind of constant as the Mini Apps one:

```swift
public static let liquidGlassEnabled = false
```

`GlassBackgroundView` — the component every glass surface is built from — reads it and draws a
plain opaque fill instead: the theme panel colour for panels, the color itself for tinted glass,
and nothing for glass that is meant to be clear over media. Its glass shadows, rims, sheen and
shape-merging are not created; the send button takes its solid path; the recording blob is the
previous plain `VoiceBlobView`; the call status bar's liquid crests are drawn flat. The pre-rendered
glass images used per message in chats without bubbles (`StaticGlassBackground`) are replaced by
flat fills too. The app's `Info.plist` also carries `UIDesignRequiresCompatibility`, which keeps
iOS 26 from applying its system-wide design to any control this build does not draw itself.

The sources are unchanged in behaviour: the change is in rendering, not in MTProto, TLS, crypto or
security fixes.

## Build

Nothing is built locally. The workflow builds the app on a GitHub-hosted macOS arm64 runner
(`xcode-27`: macOS 27, Xcode 27.1, Bazel 9.x installed, free for public repositories).

```text
Actions → Build Classic Messenger IPA → Run workflow
```

Inputs:

| Input | Meaning |
| --- | --- |
| `publish_release` | `yes` (default) publishes a GitHub Release tagged `build-<n>` with the IPA, its SHA256 and the dSYMs. `no` only uploads the workflow artifact. |
| `build_number` | Override the build number. Empty means `git rev-list --count HEAD` + `build_number_offset`, exactly as upstream. |

A build is always an explicit action: this fork does not run the pipeline on every push, so a
commit cannot consume an hour of runner time (or publish a Release) by accident.

What the run does, in order:

1. Checks out the repository and every submodule, and fails loudly if one did not resolve.
2. Runs the policy XCTest suite with SwiftPM (`submodules/ClassicMessengerPolicy`, 16 tests):
   ordinary links and deep links must pass, Mini App launch markers and unknown schemes must be
   blocked, every WebView launch kind must be refused, the Mini Apps and liquid-glass switches
   must stay off, and A11 power saving must stay on. Seconds, not minutes.
3. Copies the tree to `/Users/Shared/classic-messenger` — a path that does not change between
   runs, so compiled-in source paths and Bazel action keys are stable.
4. Writes the build configuration from `build-system/appstore-configuration.json`, replacing the
   API credentials with the `TELEGRAM_API_ID` / `TELEGRAM_API_HASH` repository secrets when they
   are set. Neither value is ever printed.
5. Builds `release_arm64` with the upstream `Make.py` pipeline and the committed fake codesigning
   material, then `Make.py` runs its own ICU and JavaScriptCore import checks on the IPA.
6. Unpacks the IPA and checks what it actually contains: bundle id `ph.telegra.Telegraph`, display
   name `Classic Messenger`, the version and build number, arm64-only, a deployment target at or
   below iOS 16.7, and the Mini Apps refusal string compiled into the shipped bundle (the main
   executable or an embedded dynamic framework). Anything else fails the run, but the IPA is
   uploaded first so the failure can be inspected.
7. Uploads the IPA, its SHA256, the dSYM archive and a `BUILD-INFO.txt` provenance file, and
   optionally creates the Release.

APNs and signing are honestly absent: the build uses `build-system/fake-codesigning`, the same
material upstream's own CI uses. See [Install](#install).

### Adding your own API credentials

The repository falls back to the credentials committed in
`build-system/appstore-configuration.json` (upstream's `api_id 8`). They work, but a login with
another application's `api_id` may be rate-limited or flagged. To use your own, create the secrets
`TELEGRAM_API_ID` and `TELEGRAM_API_HASH` in
`Settings → Secrets and variables → Actions`; the workflow picks them up with no other change.

## Install

The IPA is **not signed with an Apple identity**: it carries the fake self-signed signature from
`build-system/fake-codesigning`, which proves the code was not altered after signing but grants
no Apple trust and no working APNs. It installs only on a jailbroken device.

Target: iPhone 8 Plus, iOS 16.7.15, Dopamine 3.x (rootless).

1. Download `ClassicMessenger.ipa` from the Release (or the run's artifacts).
2. Verify it: `shasum -a 256 ClassicMessenger.ipa` must equal the `SHA256` in the Release notes and
   in `BUILD-INFO.txt`.
3. Install it with one of:
   - **TrollStore Lite**, if your jailbreak and iOS version are supported by its current build;
     TrollStore proper does not support iOS 16.7.x.
   - **AppSync Unified** plus Filza or `ipainstaller` on a rootless jailbreak.
4. Launch it. The first screen is the phone-number login, as in any Telegram client.

Before installing, note:

- The bundle identifier is the official `ph.telegra.Telegraph`. iOS treats it as the same app, so
  **uninstall the App Store Telegram first**; otherwise the install replaces or upgrades it. The
  data container may be reused, which can keep your existing session and settings.
- Push notifications and background calls will not work (see the table above). Do not expect them
  to start working after a reboot.
- A future App Store Telegram update cannot be installed over this build; uninstall it first.

## Verification

Every claim in this README about the built IPA comes from the run that produced it:
[docs/verification.md](docs/verification.md) records the run, the SHA256, the checks and their
output, and the limits of what was and was not tested. To check a downloaded file yourself, without
macOS tools:

```sh
python3 tools/inspect_ipa.py ClassicMessenger.ipa --expect-sha256 <SHA256 from its Release>
```

## Updating

```bash
git remote add upstream https://github.com/TelegramMessenger/Telegram-iOS.git   # once
git fetch upstream
git merge upstream/master          # or: git rebase upstream/master
```

The fork's changes are deliberately small and localised (below), so conflicts stay rare. After
resolving them, bump `versions.json` if upstream did (Xcode, Bazel, app version), push, and let the
workflow rebuild. The runner label must be able to provide the Xcode in `versions.json`; the
workflow says so explicitly if it cannot.

### What the fork changes

| Path | Change |
| --- | --- |
| `submodules/ClassicMessengerPolicy/` | New module: the URL policy, the Mini Apps, liquid-glass and A11 power-saving switches, and its XCTest suite (Bazel + SwiftPM) |
| `submodules/WebUI/Sources/WebAppController.swift` | The WebView factory refuses |
| `submodules/TelegramUI/Sources/ChatControllerOpenWebApp.swift` | `openWebAppImpl` and `presentBotApp` refuse |
| `submodules/TelegramUI/Sources/ChatController.swift` | Playing a game refuses |
| `submodules/TelegramUI/Sources/ChatControllerOpenAttachmentMenu.swift` | Attachment-menu Mini Apps refuse |
| `submodules/TelegramUI/Sources/OpenUrl.swift` | The router gate |
| `submodules/TelegramUI/Sources/SharedAccountContext.swift` | Forces the Telegram 12 chat list and Settings tab; skips the premium import that would re-enable looping emoji |
| `submodules/TelegramUIPreferences/Sources/MediaAutoDownloadSettings.swift` | Locks Telegram's Power Saving profile to "Always" (`EnergyUsageSettings.alwaysPowerSavingDefault`) in both the defaults and the decoder |
| `submodules/TelegramUIPreferences/Sources/ExperimentalUISettings.swift` | A11 defaults on: compressed emoji cache, no image-content analysis, no language recognition |
| `submodules/TelegramUI/Components/GlassBackgroundComponent/` | The central glass renderer draws a flat opaque fill; glass shadows, sheen, rims and shape merging are off |
| `submodules/TelegramUI/Components/StaticGlassBackground/` | The per-message pre-rendered glass images are replaced by flat fills |
| `submodules/TelegramUI/Components/ButtonComponent/`, `.../Chat/ChatTextInputActionButtonsNode/`, `.../ChatTextInputMediaRecordingButton/` | No glass button sheen, no glass send button, no glass recording blob |
| `submodules/TelegramCallsUI/` | Call status-bar crests drawn flat; glass-shape prewarming skipped |
| `Telegram/BUILD`, `Telegram/Telegram-iOS/Telegram.icon`, `Telegram/Telegram-iOS/Info.plist` | Display name, icon, and `UIDesignRequiresCompatibility` against the iOS 26 design |
| `build-system/Make/BuildConfiguration.py` | Moves the copied fake profiles' `ExpirationDate` forward; rules_apple rejects an expired profile, and the committed test profiles expired in 2026 |
| `tools/inspect_ipa.py`, `docs/verification.md` | A platform-independent check of a downloaded IPA, and the evidence for the published one |
| `.github/workflows/build.yml` | The build, verification and release pipeline |

Everything else is upstream.

## Performance on the iPhone 8 Plus

The client is upstream's; the A11 tuning is:

- **Telegram Power Saving locked to "Always"** — `ClassicMessengerPolicy.a11PowerSavingEnabled` is
  `true`, and `EnergyUsageSettings` returns the power-saving profile (`activationThreshold: 96`,
  all seven switches off, see `alwaysPowerSavingDefault`) from both its defaults and its decoder.
  Old stored settings, the server, the premium import or the Power Saving switches cannot turn heavy
  work back on; the screen shows "Always" with its switches disabled. This turns off video and GIF
  autoplay, looping stickers and emoji (including animated avatars and emoji in chat lists and
  message text), full translucency/blur and dust effects, background work extension and
  autodownload while in the background.
- `compressedEmojiCache` on — emoji render from a compressed cache instead of being decoded per
  size (a Debug Settings toggle).
- `disableImageContentAnalysis`, `disableLanguageRecognition` on — no per-photo CPU passes (Debug
  Settings toggles). `disableBackgroundAnimation` is also left on in the defaults, but upstream
  does not read that field anywhere in this version; it does not claim to disable any chat-list
  background animation.
- No extra background work was added: no watchdog, no polling, no analytics hooks.

## Licence and attribution

The client sources come from [Telegram-iOS][upstream] and keep their notices and licence (GNU GPL
v2 for the client code); this fork publishes its changes under the same terms. Third-party
components keep their own licences in `submodules/` and `third-party/`.

"Telegram" is a trademark of Telegram FZ-LLC. This build is unofficial; the name and icon were
changed as the [API terms][api-terms] require. No Telegram logo or paper plane is used.

[upstream]: https://github.com/TelegramMessenger/Telegram-iOS
[api-terms]: https://core.telegram.org/api/obtaining_api_id
