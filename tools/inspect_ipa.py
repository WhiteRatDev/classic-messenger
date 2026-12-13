#!/usr/bin/env python3
"""Inspect a Classic Messenger .ipa without macOS tools.

Usage: python3 tools/inspect_ipa.py ClassicMessenger.ipa [--expect-sha256 HASH]

Reads the zip directly, prints the SHA256 and size, the Info.plist identity, the architectures of
the main executable, the deployment target, which file in the bundle carries the Mini Apps refusal,
and the embedded frameworks. Exits non-zero if the archive is not an arm64 iOS app bundle or if the
refusal string is missing, so it can be used as a check rather than a report.
"""
import argparse
import hashlib
import os
import plistlib
import struct
import sys
import zipfile

CPU_NAMES = {
    0x0100000C: "arm64",
    0x01000007: "x86_64",
    12: "arm",
    7: "i386",
}


def macho_architectures(data):
    """Return the set of CPU names in a thin or fat Mach-O file."""
    magic = struct.unpack(">I", data[:4])[0]
    if magic in (0xCAFEBABE, 0xCAFEBABF):
        count = struct.unpack(">I", data[4:8])[0]
        found = set()
        offset = 8
        for _ in range(count):
            cputype = struct.unpack(">i", data[offset:offset + 4])[0]
            found.add(CPU_NAMES.get(cputype, hex(cputype)))
            offset += 20
        return found
    if magic in (0xFEEDFACF, 0xFEEDFACE, 0xCFFAEDFE, 0xCEFAEDFE):
        cputype = struct.unpack("<i", data[4:8])[0]
        return {CPU_NAMES.get(cputype, hex(cputype))}
    return {"<not a Mach-O>"}


def main():
    parser = argparse.ArgumentParser(description="Inspect a Classic Messenger .ipa.")
    parser.add_argument("ipa")
    parser.add_argument("--expect-sha256", help="fail unless the file has this SHA256")
    arguments = parser.parse_args()

    digest = hashlib.sha256()
    with open(arguments.ipa, "rb") as file:
        for block in iter(lambda: file.read(1 << 20), b""):
            digest.update(block)
    sha256 = digest.hexdigest()

    print("IPA:", arguments.ipa)
    print("SHA256:", sha256)
    print("Bytes:", os.path.getsize(arguments.ipa))
    if arguments.expect_sha256 and arguments.expect_sha256.lower() != sha256:
        print("::error::SHA256 does not match", arguments.expect_sha256)
        return 1

    with zipfile.ZipFile(arguments.ipa) as archive:
        names = archive.namelist()
        apps = sorted({name.split("/")[1] for name in names
                       if name.startswith("Payload/") and len(name.split("/")) > 1})
        print("Payload entries:", apps)
        if len(apps) != 1:
            print("::error::expected exactly one Payload/*.app")
            return 1
        app = "Payload/" + apps[0]
        info = plistlib.loads(archive.read(app + "/Info.plist"))

        for key in ("CFBundleIdentifier", "CFBundleDisplayName",
                    "CFBundleShortVersionString", "CFBundleVersion", "MinimumOSVersion"):
            print("{}: {}".format(key, info.get(key)))

        executable = info["CFBundleExecutable"]
        architectures = macho_architectures(archive.read(app + "/" + executable))
        print("Main executable architectures:", architectures)
        if architectures != {"arm64"}:
            print("::error::the main executable is not a thin arm64 binary")
            return 1

        needle = b"Mini Apps are disabled"
        hits = []
        for name in names:
            if not name.startswith(app + "/") or name.endswith("/"):
                continue
            if needle in archive.read(name):
                hits.append(name[len(app) + 1:])
        print("Mini Apps refusal found in:", hits if hits else "NOWHERE")
        if not hits:
            print("::error::the Mini Apps refusal string is missing from the bundle")
            return 1

        frameworks = sorted({name.split("/")[3] for name in names
                             if name.startswith(app + "/Frameworks/") and len(name.split("/")) > 3})
        print("Frameworks:", frameworks)

    return 0


if __name__ == "__main__":
    sys.exit(main())
