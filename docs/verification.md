# Verification report

This file records what was actually checked about the published IPA, where the evidence lives, and
what was **not** checked. Every number below comes from the run that produced the file or from an
independent download of that file.

## The build

| | |
| --- | --- |
| Workflow run | [run 49102363489](https://github.com/WhiteRatDev/classic-messenger/actions/runs/49102363489) |
| Trigger | `workflow_dispatch` with `publish_release=yes` |
| Commit | `0c27215b35626a17b0dcf3c2d237b917a4d07a94` (`master`) |
| Started / finished | 2026-12-13T11:11:41Z / 2026-12-13T14:24:03Z (3 h 12 m) |
| Jobs | `Mini Apps and URL policy tests`: success; `Build, verify and upload the IPA`: success |
| Build step | 2026-12-13T11:18:25Z → 2026-12-13T14:19:34Z (3 h 1 m, cold Bazel cache) |
| Runner | GitHub-hosted `xcode-27`: macOS 27.0.1, image `20261123.0387.2`, arm64 |
| Toolchain | Xcode 27.1 (27A9275), Swift 6.4, Bazel 9.2.0 (both pinned by `versions.json`) |
| App | Telegram 13.5, build 37958, `release_arm64` |

One caveat about the build number: in CI it is `git rev-list --count HEAD` + `build_number_offset`
(3731), computed on a full clone, hence 37958. A shallow local clone reports a smaller count; the
workflow is the authority.

## The deliverable

Release: <https://github.com/WhiteRatDev/classic-messenger/releases/tag/build-37958>

| Asset | Bytes | Notes |
| --- | --- | --- |
| `ClassicMessenger.ipa` | 89 951 755 | the client |
| `ClassicMessenger.ipa.sha256` | 87 | `shasum -a 256` format |
| `ClassicMessenger.DSYMs.zip` | 229 204 489 | debug symbols for this build |

```
89e12b689dae05caccc87adbb7edd8190d97a2b565dc6638b3c00091a882d744  ClassicMessenger.ipa
```

This hash was produced twice: by the workflow (`shasum -a 256`) and again after downloading the
published asset on a Windows machine (`certutil -hashfile … SHA256`). Both matched, and matched the
contents of `ClassicMessenger.ipa.sha256`.

The run itself wrote its files as `Telegram.ipa` / `Telegram.DSYMs.zip`, because they are Make.py's
output names. The assets were renamed through the API after the run, and the workflow was changed in
`2e566c46` to rename them itself, so the next run publishes these names directly. Renaming an
asset changes neither its bytes nor its hash; the hash above was re-checked after the rename.

## What the workflow checked on the built IPA

The `Verify the IPA` step unpacks `build/verify/Payload/*.app` and reads the real bundle. Its output
for this build:

```
App bundle: build/verify/Payload/Telegram.app
Info.plist:
  ok  CFBundleIdentifier = ph.telegra.Telegraph
  ok  CFBundleDisplayName = Classic Messenger
  ok  CFBundleShortVersionString = 13.5
  ok  CFBundleVersion = 37958
Architecture:
  Non-fat file: build/verify/Payload/Telegram.app/Telegram is architecture: arm64
Deployment target:
  MinimumOSVersion = 15.0
  ok  installable on the target iOS 16.7.15
Mini Apps policy:
  ok  Frameworks/TelegramUIFramework.framework/TelegramUIFramework contains the Mini Apps refusal
  ok  the Mini Apps refusal is compiled into the shipped bundle
Signature:
  note  the code signature is intact, but it chains to the fake self-signed identity, not to Apple
Bundled extensions:
IPA: 86M (89951755 bytes)
SHA256: 89e12b689dae05caccc87adbb7edd8190d97a2b565dc6638b3c00091a882d744
dSYMs: 219M
```

What each line establishes, and its limit:

- **Bundle identity.** The IPA contains exactly the advertised app, not a stale artifact from
  another target, with this project's display name and the version CI computed.
- **arm64 only.** `Non-fat file … is architecture: arm64`: a device build, with no simulator
  slice. Both `lipo` checks must pass; the step also fails if `x86_64` is present anywhere.
- **Deployment target.** `MinimumOSVersion = 15.0`, i.e. the app installs on iOS 16.7.15. This is
  the whole check: iOS installability is the loader's decision, not something a macOS host can
  simulate.
- **Mini Apps gate.** The refusal string of `ClassicMessengerPolicy` is found by a byte search in
  `Frameworks/TelegramUIFramework.framework/TelegramUIFramework`. The first build failed this
  check because it searched only the main executable; the string is linked into an embedded
  dynamic framework. The check now walks the whole bundle and reports which file contains it. It
  proves the gate was compiled in — not that every code path reaches it (see *Not tested*).
- **Signature.** `codesign --verify --strict` passes, so the signature blob is intact and the
  binary was not modified after signing; `codesign -dvv` shows a self-signed identity, not an
  Apple one. This is the expected state of a build made with `build-system/fake-codesigning`.

## Policy tests

Job `Mini Apps and URL policy tests` builds `submodules/ClassicMessengerPolicy` with SwiftPM and
runs its XCTest suite: 14 test methods passed (`Build complete! (35.13 sec)`).

```
[ 1/14] testBlockedMessagesAreUserFacing
[ 2/14] testAppNameQueryIsBlocked
[ 3/14] testAppSchemeIsAllowedWhenConfigured
[ 4/14] testMalformedInputIsBlocked
[ 5/14] testEveryWebViewLaunchKindIsBlocked
[ 6/14] testMiniAppsAreDisabled
[ 7/14] testOrdinaryWebLinksAreAllowed
[ 8/14] testOrdinaryDeepLinksAreAllowed
[ 9/14] testQueryKeyMatchingIsCaseInsensitive
[10/14] testSystemHandOffSchemesAreAllowed
[11/14] testStartAppOnANonTelegramHostIsNotTreatedAsAMiniApp
[12/14] testStartAppQueryIsBlocked
[13/14] testUnknownSchemesAreBlocked
[14/14] testTelegramProfileAndPostLinksAreAllowed
```

These pin the router's decisions: ordinary links and deep links pass; `?startapp=` / `?appname=`
on Telegram hosts, unknown schemes and malformed input fail closed; `?startapp=` on a third-party
host stays an ordinary link; every WebView launch kind is refused and the switch is a constant.

The `swift test` output also contains `Test run with 0 tests in 0 suites passed after 0.001
seconds` — that is the separate swift-testing runner finding no swift-testing tests. The XCTest
results above are the ones that matter.

## Independent verification of the published file

The Release asset was downloaded and inspected on Windows with a self-contained Python script (zip
reader, `plistlib`, Mach-O header parsing, byte search) — no macOS tools, no trust in the log:

```
SHA256: 89e12b689dae05caccc87adbb7edd8190d97a2b565dc6638b3c00091a882d744
Bytes: 89951755
Payload entries: ['Telegram.app']
CFBundleIdentifier: ph.telegra.Telegraph
CFBundleDisplayName: Classic Messenger
CFBundleShortVersionString: 13.5
CFBundleVersion: 37958
MinimumOSVersion: 15.0
Main executable architectures: {'arm64'}
Mini Apps refusal found in: ['Frameworks/TelegramUIFramework.framework/TelegramUIFramework']
Frameworks: ['MtProtoKitFramework.framework', 'PostboxFramework.framework',
             'SwiftSignalKitFramework.framework', 'TelegramCoreFramework.framework',
             'TelegramUIFramework.framework', 'WidgetRuntimeFramework.framework']
```

This confirms the CI's findings from outside CI: same bytes, same hash, same bundle identity, a thin
arm64 executable, and the refusal string in the shipped framework. The six embedded frameworks are
the client's own; there is no `WebUI`/Mini Apps extension.

## Not tested, and why

These are the honest gaps. CI is a macOS host; none of it runs a signed-in client on a device.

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

## Reproducing the checks

Rebuild (from the Actions tab):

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
  --expect-sha256 89e12b689dae05caccc87adbb7edd8190d97a2b565dc6638b3c00091a882d744
```

It exits non-zero unless the archive holds exactly one `Payload/*.app`, its executable is a thin
arm64 binary, and the Mini Apps refusal string is present in the bundle, so it works as a check and
not just as a report. The commands above for this build produce the output quoted in
*Independent verification of the published file*.

A new build produces a new build number and a new hash. Compare a download with the
`ClassicMessenger.ipa.sha256` and `BUILD-INFO.txt` of **its own** run, never with this report.
