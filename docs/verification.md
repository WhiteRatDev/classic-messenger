# Verification report

This file records what was actually checked about the published IPA, where the evidence lives, and
what was **not** checked. Every number below comes from the run that produced the file or from an
independent download of that file.

## The build

| | |
| --- | --- |
| Workflow run | [run 49558707259](https://github.com/WhiteRatDev/classic-messenger/actions/runs/49558707259) (#23) |
| Trigger | `workflow_dispatch` with `publish_release=yes` |
| Commit | `4b69eb40b27c66b3d797b2cd5a39e2e5dae1f333` (`master`) |
| Started / finished | 2026-12-15T14:06:30Z / 2026-12-15T15:03:21Z (56 m 51 s) |
| Job | `Build, verify and upload the IPA`: success — one job; the policy tests run inside it |
| Build step | 2026-12-15T14:15:02Z → 2026-12-15T15:02:40Z (47 m 38 s, Bazel caches restored) |
| Runner | GitHub-hosted `xcode-27`: macOS 27.0.1, image `20261123.0387.2`, arm64 |
| Toolchain | Xcode 27.1 (27A9275) and Bazel 9.2.0, both pinned by `versions.json` |
| App | Telegram 13.5, build 37964, `release_arm64` |

This is the first published build that includes the liquid-glass removal (`f39ca92f`) and the
single-job, explicit-dispatch workflow. Earlier releases `build-37958` and `build-37960` predate it.

One caveat about the build number: in CI it is `git rev-list --count HEAD` + `build_number_offset`
(3731), computed on a full clone, hence 37964. A shallow local clone reports a smaller count; the
workflow is the authority.

### Why there were no builds between #6 and #23

Runs #7–#22 (2026-12-14T14:08Z → 2026-12-15T14:05Z) produced no IPA. They requested the arm64
`xcode-27` runner; the jobs stayed queued with no runner assigned and were cancelled before any step
ran. During the same period a dispatch on `ubuntu-latest` and one on `macos-26-intel` were picked up
immediately, so the workflow was not the cause — arm64 macOS runner capacity was.

While waiting, `e923f139` merged the policy tests into the build job so a run needs one arm64
assignment instead of two, and `4b69eb40` made the workflow dispatch-only. Run #23 was the first
run to be assigned an `xcode-27` runner.

## The deliverable

Release: <https://github.com/WhiteRatDev/classic-messenger/releases/tag/build-37964>

| Asset | Bytes | Notes |
| --- | --- | --- |
| `ClassicMessenger.ipa` | 89 951 895 | the client |
| `ClassicMessenger.ipa.sha256` | 87 | `shasum -a 256` format |
| `ClassicMessenger.DSYMs.zip` | 229 193 670 | debug symbols for this build |

```
6b52630744b2f2d8f842db9a8a6cbb752692c885214ef1662db893574f1b3ff0  ClassicMessenger.ipa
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
  ok  CFBundleVersion = 37964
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
Signed Time=Dec 15, 2026 at 3:01:48 PM
Info.plist entries=59
  note  the code signature is intact, but it chains to the fake self-signed identity, not to Apple
Bundled extensions:
BroadcastUploadExtension.appex
IntentsExtension.appex
NotificationContentExtension.appex
NotificationServiceExtensionv1.appex
ShareExtension.appex
WidgetExtension.appex
IPA: 86M (89951895 bytes)
SHA256: 6b52630744b2f2d8f842db9a8a6cbb752692c885214ef1662db893574f1b3ff0
dSYMs: 225M
```

The step also wrote and printed `BUILD-INFO.txt`:

```
Classic Messenger 13.5 (37964)

- Commit: 4b69eb40b27c66b3d797b2cd5a39e2e5dae1f333
- Branch: master
- Bundle identifier: ph.telegra.Telegraph
- Architecture: arm64 (device, release)
- MinimumOSVersion: 15.0
- IPA size: 89951895 bytes
- SHA256 (ClassicMessenger.ipa): 6b52630744b2f2d8f842db9a8a6cbb752692c885214ef1662db893574f1b3ff0
- Runner: macos27 20261123.0387.2 (ARM64)
- Xcode: Xcode 27.1 Build version 27A9275
- Built: 2026-12-15T15:02:46Z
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

## Policy tests

The build job's `Run the ClassicMessengerPolicy tests` step builds `submodules/ClassicMessengerPolicy`
with SwiftPM and runs its XCTest suite: **15 test methods passed** (`Build complete! (35.92 sec)`
in the log; the test invocations ran from 14:11:38Z to 14:11:39Z).

```
[1/15]  testAppNameQueryIsBlocked
[2/15]  testAppSchemeIsAllowedWhenConfigured
[3/15]  testBlockedMessagesAreUserFacing
[4/15]  testMalformedInputIsBlocked
[5/15]  testEveryWebViewLaunchKindIsBlocked
[6/15]  testLiquidGlassIsDisabled
[7/15]  testMiniAppsAreDisabled
[8/15]  testOrdinaryWebLinksAreAllowed
[9/15]  testOrdinaryDeepLinksAreAllowed
[10/15] testQueryKeyMatchingIsCaseInsensitive
[11/15] testStartAppQueryIsBlocked
[12/15] testStartAppOnANonTelegramHostIsNotTreatedAsAMiniApp
[13/15] testSystemHandOffSchemesAreAllowed
[14/15] testUnknownSchemesAreBlocked
[15/15] testTelegramProfileAndPostLinksAreAllowed
```

These pin the router's decisions: ordinary links and deep links pass; `?startapp=` / `?appname=`
on Telegram hosts, unknown schemes and malformed input fail closed; `?startapp=` on a third-party
host stays an ordinary link; every WebView launch kind is refused. `testMiniAppsAreDisabled` and
`testLiquidGlassIsDisabled` pin the two constants (`miniAppsEnabled`, `liquidGlassEnabled`) to
`false`, so neither can be switched by a debug flag, server setting or URL.

The `swift test` output also contains `Test run with 0 tests in 0 suites passed after 0.001
seconds` — that is the separate swift-testing runner finding no swift-testing tests. The XCTest
results above are the ones that matter.

## Independent verification of the published file

The Release asset was downloaded and inspected on Windows with a self-contained Python script
(`tools/inspect_ipa.py`: zip reader, `plistlib`, Mach-O header parsing, byte search) — no macOS
tools, no trust in the log:

```
IPA: C:\Users\telef\AppData\Local\Temp\cm-verify-37964\ClassicMessenger.ipa
SHA256: 6b52630744b2f2d8f842db9a8a6cbb752692c885214ef1662db893574f1b3ff0
Bytes: 89951895
Payload entries: ['Telegram.app']
CFBundleIdentifier: ph.telegra.Telegraph
CFBundleDisplayName: Classic Messenger
CFBundleShortVersionString: 13.5
CFBundleVersion: 37964
MinimumOSVersion: 15.0
Main executable architectures: {'arm64'}
Mini Apps refusal found in: ['Frameworks/TelegramUIFramework.framework/TelegramUIFramework']
Frameworks: ['MtProtoKitFramework.framework', 'PostboxFramework.framework',
            'SwiftSignalKitFramework.framework', 'TelegramCoreFramework.framework',
            'TelegramUIFramework.framework', 'WidgetRuntimeFramework.framework']
```

The `--expect-sha256 6b52630744b2f2d8f842db9a8a6cbb752692c885214ef1662db893574f1b3ff0` check exited
0. Reading the same IPA's `Payload/Telegram.app/Info.plist` with `plistlib` also found 59 keys and:

```
UIDesignRequiresCompatibility = True
MinimumOSVersion = 15.0
```

This confirms the CI's findings from outside CI: same bytes, same hash, same bundle identity, a thin
arm64 executable, the refusal string in the shipped framework, and the compatibility key the
liquid-glass removal relies on to keep iOS 26's system design out of the app. The six embedded
frameworks are the client's own; there is no `WebUI`/Mini Apps extension.

## Not tested, and why

These are the honest gaps. CI is a macOS host; none of it runs a signed-in client on a device, and
no simulator or device was available while preparing this build.

1. **Installation on the iPhone 8 Plus.** The IPA has never been installed. Installation depends on
   the jailbreak's installer (TrollStore Lite or AppSync Unified) and on the device's iOS build; a
   CI runner cannot exercise either. What is known: the archive is a well-formed `Payload/*.app`
   IPA, the executable is arm64, the deployment target is 15.0, and the signature is the fake
   self-signed one the installer must bypass.
2. **Runtime Mini Apps behaviour.** The gate is proven present in the binary and its decisions are
   unit-tested, but nobody has opened a bot with an "Open app" button, a game, an attachment-menu
   bot or a `?startapp=` deep link on a device and watched it refuse. Static presence plus unit
   tests is the strongest claim the current evidence supports.
3. **Voice and video calls.** The call code, CallKit configuration and audio-session handling are
   upstream's and were not modified, but no call was placed with this build.
4. **Push notifications and background calls.** Impossible for this IPA, not merely untested: it
   carries no Apple signing identity and no `aps-environment` entitlement, so APNs will not issue
   a token and PushKit cannot deliver a VoIP push. Foreground notifications and calls placed while
   the app runs are unaffected. A working setup needs your own Apple Developer team, an
   APNs-enabled provisioning profile, real signing in the workflow, and a server that sends to the
   resulting token.
5. **Cold-start performance on an A11.** The A11 defaults are compiled in
   (`compressedEmojiCache`, `disableBackgroundAnimation`, `disableImageContentAnalysis`,
   `disableLanguageRecognition`), but no device measurement exists. Treat the tuning as a
   configured default, not a measured win.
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
  --expect-sha256 6b52630744b2f2d8f842db9a8a6cbb752692c885214ef1662db893574f1b3ff0
```

It exits non-zero unless the archive holds exactly one `Payload/*.app`, its executable is a thin
arm64 binary, and the Mini Apps refusal string is present in the bundle, so it works as a check and
not just as a report. The commands above for this build produce the output quoted in
*Independent verification of the published file*.

A new build produces a new build number and a new hash. Compare a download with the
`ClassicMessenger.ipa.sha256` and `BUILD-INFO.txt` of **its own** run, never with this report.
