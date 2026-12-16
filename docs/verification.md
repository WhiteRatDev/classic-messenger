# Verification report

This file records what was actually checked about the published IPA, where the evidence lives, and
what was **not** checked. Every number below comes from the run that produced the file or from an
independent download of that file.

## The build

| | |
| --- | --- |
| Workflow run | [run 49844310739](https://github.com/WhiteRatDev/classic-messenger/actions/runs/49844310739) (#29) |
| Trigger | `workflow_dispatch` with `publish_release=yes` |
| Commit | `9d84ab0f364a3b220aad4064d7097f8082f51493` (`master`) |
| Started / finished | 2026-12-16T16:18:49Z / 2026-12-16T17:18:30Z (59 m 41 s) |
| Job | `Build, verify and upload the IPA`: success — one job; the policy tests run inside it |
| Build step | 2026-12-16T16:27:58Z → 2026-12-16T17:16:54Z (48 m 56 s, Bazel caches restored) |
| Runner | GitHub-hosted `xcode-27`: macOS 27.0.1, image `20261123.0387.2`, arm64 |
| Toolchain | Xcode 27.1 (27A9275) and Bazel 9.2.0, both pinned by `versions.json` |
| App | Telegram 13.5, build 37966, `release_arm64` |

This is the first published build that includes the always-on Power Saving lock for the A11
(`9d84ab0f`). It also includes the liquid-glass removal (`f39ca92f`) and the single-job,
explicit-dispatch workflow. Earlier releases `build-37958` and `build-37960` predate the glass
removal, and `build-37964` predates the Power Saving lock.

One caveat about the build number: in CI it is `git rev-list --count HEAD` + `build_number_offset`
(3731), computed on a full clone, hence 37966 (two commits after `4b69eb40`, which produced 37964:
the documentation commit `fa563161` and the Power Saving commit `9d84ab0f`). A shallow local clone
reports a smaller count; the workflow is the authority.

### Why there were no builds between #6 and #23, and between #23 and #29

Runs #7–#22 (2026-12-14T14:08Z → 2026-12-15T14:05Z) produced no IPA. They requested the arm64
`xcode-27` runner; the jobs stayed queued with no runner assigned and were cancelled before any step
ran. During the same period a dispatch on `ubuntu-latest` and one on `macos-26-intel` were picked up
immediately, so the workflow was not the cause — arm64 macOS runner capacity was.

While waiting, `e923f139` merged the policy tests into the build job so a run needs one arm64
assignment instead of two, and `4b69eb40` made the workflow dispatch-only. Run #23 was the first
run to be assigned an `xcode-27` runner.

The same capacity problem recurred after #23: runs #24–#28, dispatched for `9d84ab0f`, all queued
for 15 minutes and were cancelled with no runner assigned. Run #29 was assigned an `xcode-27`
runner at 2026-12-16T16:19:25Z and succeeded.

## The deliverable

Release: <https://github.com/WhiteRatDev/classic-messenger/releases/tag/build-37966>

| Asset | Bytes | Notes |
| --- | --- | --- |
| `ClassicMessenger.ipa` | 89 952 025 | the client |
| `ClassicMessenger.ipa.sha256` | 87 | `shasum -a 256` format |
| `ClassicMessenger.DSYMs.zip` | 229 190 367 | debug symbols for this build |

```
a50e2310da47d8c2dee39692453ff0b8710457734808ab328eaef5f979dc1234  ClassicMessenger.ipa
```

This hash was produced twice: by the workflow (`shasum -a 256` in the Verify step) and again after
downloading the published asset on a Windows machine (`Get-FileHash -Algorithm SHA256`). Both
matched, and matched the contents of `ClassicMessenger.ipa.sha256`.

The Verify step renames `Telegram.ipa` / `Telegram.DSYMs.zip` to the `ClassicMessenger.*` names
before checking and uploading them, so this run published those names directly.

## What the workflow checked on the built IPA

The `Verify the IPA` step unpacks `build/verify/Payload/*.app` and reads the real bundle. Its output
for this build (timestamps omitted):

```
App bundle: build/verify/Payload/Telegram.app
Info.plist:
  ok  CFBundleIdentifier = ph.telegra.Telegraph
  ok  CFBundleDisplayName = Classic Messenger
  ok  CFBundleShortVersionString = 13.5
  ok  CFBundleVersion = 37966
Architecture:
  Non-fat file: build/verify/Payload/Telegram.app/Telegram is architecture: arm64
Deployment target:
  MinimumOSVersion = 15.0
  ok  installable on the target iOS 16.7.15
Mini Apps policy:
  ok  Frameworks/TelegramUIFramework.framework/TelegramUIFramework contains the Mini Apps refusal
  ok  the Mini Apps refusal is compiled into the shipped bundle
Signature:
Executable=/Users/Shared/classic-messenger/build/verify/Payload/Telegram.app/Telegram
Identifier=ph.telegra.Telegraph
Format=app bundle with Mach-O thin (arm64)
CodeDirectory v=20400 size=1389 flags=0x0(none) hashes=33+7 location=embedded
Signature size=1818
Authority=Apple Distribution: Telegram FZ-LLC (C67CF9S4VU)
Signed Time=Dec 16, 2026 at 5:16:41 PM
Info.plist entries=59
  note  the code signature is intact, but it chains to the fake self-signed identity, not to Apple
Bundled extensions:
BroadcastUploadExtension.appex
IntentsExtension.appex
NotificationContentExtension.appex
NotificationServiceExtensionv1.appex
ShareExtension.appex
WidgetExtension.appex
IPA: 86M (89952025 bytes)
SHA256: a50e2310da47d8c2dee39692453ff0b8710457734808ab328eaef5f979dc1234
dSYMs: 224M
```

The step also wrote and printed `BUILD-INFO.txt`:

```
Classic Messenger 13.5 (37966)

- Commit: 9d84ab0f364a3b220aad4064d7097f8082f51493
- Branch: master
- Bundle identifier: ph.telegra.Telegraph
- Architecture: arm64 (device, release)
- MinimumOSVersion: 15.0
- IPA size: 89952025 bytes
- SHA256 (ClassicMessenger.ipa): a50e2310da47d8c2dee39692453ff0b8710457734808ab328eaef5f979dc1234
- Runner: macos27 20261123.0387.2 (ARM64)
- Xcode: Xcode 27.1 Build version 27A9275
- Built: 2026-12-16T17:17:42Z
```

What each line establishes, and its limit:

- **Bundle identity.** The IPA contains exactly the advertised app, not a stale artifact from
  another target, with this project's display name and the version CI computed.
- **arm64 only.** `Non-fat file … is architecture: arm64`: a device build, with no simulator
  slice. Both `lipo` checks must pass; the step also fails if `x86_64` is present anywhere.
- **Deployment target.** `MinimumOSVersion = 15.0`, i.e. the app declares support for iOS 16.7.15.
  This is the whole check: iOS installability is the loader's decision, not something a macOS host
  can simulate.
- **Mini Apps gate.** The refusal string of `ClassicMessengerPolicy` is found by a byte search in
  `Frameworks/TelegramUIFramework.framework/TelegramUIFramework`. The refusal string is linked into
  an embedded dynamic framework, not the main executable, so the check walks the whole bundle. It
  proves the gate was compiled in — not that every code path reaches it (see *Not tested*).
- **Signature.** `codesign --verify --strict` passes, so the signature blob is intact and the
  binary was not modified after signing. The `Authority=Apple Distribution: Telegram FZ-LLC
  (C67CF9S4VU)` line is the subject of the committed fake certificate from
  `build-system/fake-codesigning`, not an Apple-trusted identity; `codesign` itself reports the chain
  as the fake self-signed one. This is the expected state of an unsigned build.

The Verify step does not contain a runtime check for the Power Saving lock: the lock is compiled
into `TelegramUIPreferences` and `TelegramUIFramework` sources that are built by Bazel, and its
constant is pinned by a unit test (below). Whether the built app behaves as intended on a device is
listed under *Not tested*.

## Policy tests

The build job's `Run the ClassicMessengerPolicy tests` step builds `submodules/ClassicMessengerPolicy`
with SwiftPM and runs its XCTest suite: **16 test methods passed** (`Build complete! (43.73 sec)`
in the log; the test invocations ran from 16:24:27Z to 16:24:28Z).

```
[1/16]  testAppSchemeIsAllowedWhenConfigured
[2/16]  testAppNameQueryIsBlocked
[3/16]  testA11PowerSavingIsEnabled
[4/16]  testBlockedMessagesAreUserFacing
[5/16]  testLiquidGlassIsDisabled
[6/16]  testEveryWebViewLaunchKindIsBlocked
[7/16]  testOrdinaryDeepLinksAreAllowed
[8/16]  testMalformedInputIsBlocked
[9/16]  testMiniAppsAreDisabled
[10/16] testStartAppOnANonTelegramHostIsNotTreatedAsAMiniApp
[11/16] testQueryKeyMatchingIsCaseInsensitive
[12/16] testOrdinaryWebLinksAreAllowed
[13/16] testStartAppQueryIsBlocked
[14/16] testTelegramProfileAndPostLinksAreAllowed
[15/16] testSystemHandOffSchemesAreAllowed
[16/16] testUnknownSchemesAreBlocked
```

These pin the router's decisions: ordinary links and deep links pass; `?startapp=` / `?appname=`
on Telegram hosts, unknown schemes and malformed input fail closed; `?startapp=` on a third-party
host stays an ordinary link; every WebView launch kind is refused. `testMiniAppsAreDisabled` and
`testLiquidGlassIsDisabled` pin the two constants (`miniAppsEnabled`, `liquidGlassEnabled`) to
`false`, so neither can be switched by a debug flag, server setting or URL.
`testA11PowerSavingIsEnabled` pins `a11PowerSavingEnabled` to `true`, the constant that makes
`EnergyUsageSettings.default` and `EnergyUsageSettings.init(from:)` return
`alwaysPowerSavingDefault` (Power Saving "Always", all seven heavy-work flags off).

The `swift test` output also contains `Test run with 0 tests in 0 suites passed after 0.001
seconds` — that is the separate swift-testing runner finding no swift-testing tests. The XCTest
results above are the ones that matter.

## Independent verification of the published file

The Release asset was downloaded and inspected on Windows with a self-contained Python script
(`tools/inspect_ipa.py`: zip reader, `plistlib`, Mach-O header parsing, byte search) — no macOS
tools, no trust in the log:

```
IPA: C:\Users\telef\AppData\Local\Temp\opencode\ClassicMessenger-37966.ipa
SHA256: a50e2310da47d8c2dee39692453ff0b8710457734808ab328eaef5f979dc1234
Bytes: 89952025
Payload entries: ['Telegram.app']
CFBundleIdentifier: ph.telegra.Telegraph
CFBundleDisplayName: Classic Messenger
CFBundleShortVersionString: 13.5
CFBundleVersion: 37966
MinimumOSVersion: 15.0
Main executable architectures: {'arm64'}
Mini Apps refusal found in: ['Frameworks/TelegramUIFramework.framework/TelegramUIFramework']
Frameworks: ['MtProtoKitFramework.framework', 'PostboxFramework.framework',
            'SwiftSignalKitFramework.framework', 'TelegramCoreFramework.framework',
            'TelegramUIFramework.framework', 'WidgetRuntimeFramework.framework']
```

The `--expect-sha256 a50e2310da47d8c2dee39692453ff0b8710457734808ab328eaef5f979dc1234` check exited
0. Reading the same IPA's `Payload/Telegram.app/Info.plist` with `plistlib` also found 59 keys and:

```
UIDesignRequiresCompatibility = True
MinimumOSVersion = 15.0
CFBundleVersion = 37966
```

This confirms the CI's findings from outside CI: same bytes, same hash, same bundle identity, a thin
arm64 executable, the refusal string in the shipped framework, and the compatibility key the
liquid-glass removal relies on to keep iOS 26's system design out of the app. The six embedded
frameworks are the client's own; there is no `WebUI`/Mini Apps extension.

## Not tested, and why

These are the honest gaps. CI is a macOS host; none of it runs a signed-in client on a device, and
no simulator or device was available while preparing this build.

1. **Installation on the iPhone 8 Plus.** The IPA has never been installed by CI. Installation
   depends on the jailbreak's installer (TrollStore Lite or AppSync Unified) and on the device's
   iOS build; a CI runner cannot exercise either. What is known: the archive is a well-formed
   `Payload/*.app` IPA, the executable is arm64, the deployment target is 15.0, and the signature is
   the fake self-signed one the installer must bypass.
2. **Runtime Mini Apps behaviour.** The gate is proven present in the binary and its decisions are
   unit-tested, but nobody has opened a bot with an "Open app" button, a game, an attachment-menu
   bot or a `?startapp=` deep link on a device with this build and watched it refuse. Static
   presence plus unit tests is the strongest claim the current evidence supports.
3. **Voice and video calls.** The call code, CallKit configuration and audio-session handling are
   upstream's and were not modified, but no call was placed with this build.
4. **Push notifications and background calls.** Impossible for this IPA, not merely untested: it
   carries no Apple signing identity and no `aps-environment` entitlement, so APNs will not issue
   a token and PushKit cannot deliver a VoIP push. Foreground notifications and calls placed while
   the app runs are unaffected. A working setup needs your own Apple Developer team, an
   APNs-enabled provisioning profile, real signing in the workflow, and a server that sends to the
   resulting token.
5. **Cold-start performance, overheating and the A11 defaults on a device.** The defaults are
   compiled in (`compressedEmojiCache`, `disableImageContentAnalysis`, `disableLanguageRecognition`,
   and always-on Power Saving via `a11PowerSavingEnabled`), but no device measurement exists. The
   Power Saving lock forces `alwaysPowerSavingDefault` on every decode and default; whether that
   reduces heat on the iPhone 8 Plus, what the Power Saving screen shows at runtime, and whether
   any remaining Telegram code path still causes heat are all unverified. `disableBackgroundAnimation`
   is left on in the defaults, but upstream does not read that field anywhere in this version, so it
   is not counted as an optimisation. Treat the tuning as configured defaults, not measured wins.
6. **The rendered Telegram 12 look and liquid-glass removal.** No screenshot or recorded frame from
   a device or simulator was evaluated. The unit test pins `liquidGlassEnabled = false`, the
   shipped `Info.plist` contains `UIDesignRequiresCompatibility = True`, and the code paths for
   `GlassBackgroundView`, the send button, recording blob, call status bar and pre-rendered glass
   were changed to flat fills — but whether every screen actually renders as flat Telegram 12 on
   iOS 16.7.15, and whether any untouched path still shows a glass effect or animation defect, is
   unverified until someone runs this build and looks at it.

## Reproducing the checks

Rebuild (from the Actions tab; builds are explicit dispatches only):

```text
Actions → Build Classic Messenger IPA → Run workflow → publish_release = yes
```

Re-check a downloaded IPA without macOS:

```sh
shasum -a 256 ClassicMessenger.ipa     # must equal the hash above for this build
unzip -l ClassicMessenger.ipa | head   # Payload/Telegram.app/…
```

or, on any OS with Python 3, run the inspection used above:

```sh
python3 tools/inspect_ipa.py ClassicMessenger.ipa \
  --expect-sha256 a50e2310da47d8c2dee39692453ff0b8710457734808ab328eaef5f979dc1234
```

It exits non-zero unless the archive holds exactly one `Payload/*.app`, its executable is a thin
arm64 binary, and the Mini Apps refusal string is present in the bundle, so it works as a check and
not just as a report. The commands above for this build produce the output quoted in
*Independent verification of the published file*.

A new build produces a new build number and a new hash. Compare a download with the
`ClassicMessenger.ipa.sha256` and `BUILD-INFO.txt` of **its own** run, never with this report.
