#!/usr/bin/env python3
"""Decode TicketRush audio assets shipped as base64 text.

The .ogg binaries travel in the repo as .ogg.b64 (split into
.ogg.b64.partNN when large) because the contribution channel only
accepts text files. Run this BEFORE opening the project in Godot:

    python3 tools/decode_audio.py

It rebuilds every assets/audio/*.ogg and verifies size + SHA-256
against the manifest below. Use --check to only verify existing
.ogg files without writing anything.
"""
import base64
import hashlib
import os
import sys

MANIFEST = {
    "music_menu.ogg": {
        "sha256": "35a0b2c75ef5ce3c06f4c90f6a463c990d2c1067d03dc8d9ee5124a9861582de",
        "size": 1602505
    },
    "music_station.ogg": {
        "sha256": "51739d13e598885d3c99772194e19ef56f7661d7583ce9cc19db9c39d97abf39",
        "size": 1389235
    },
    "sfx_board.ogg": {
        "sha256": "33b17a9a9a2397c62b285c52c33a907fdffb476909c99e42dde603f6a7a8b12c",
        "size": 14169
    },
    "sfx_boss.ogg": {
        "sha256": "b35d7bea586f6412be312753a50b708e9505ce86c42e5549117c18f8da00a4e6",
        "size": 8707
    },
    "sfx_click.ogg": {
        "sha256": "adcd1f4adc35f1b41bc1b5bbefeff7aa44f2f3f0d96d3199b544140c7c1e761c",
        "size": 4275
    },
    "sfx_coin.ogg": {
        "sha256": "be97ec4893a02d6eccfb678daa76c83e34cb2583b834ec2593d2641def739fa4",
        "size": 6317
    },
    "sfx_levelup.ogg": {
        "sha256": "91870588924e0e498c6eb8d4f4ccf8595c9e7dc51fb553797b551062e642ce7c",
        "size": 19137
    },
    "sfx_unlock.ogg": {
        "sha256": "24ff224fe2c09c6aed1b41249825382dc74cf324b887ff279d8494912ce2beee",
        "size": 14975
    }
}

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
AUDIO_DIR = os.path.join(ROOT, "assets", "audio")


def read_b64(name):
    single = os.path.join(AUDIO_DIR, name + ".b64")
    if os.path.isfile(single):
        with open(single, "r", encoding="ascii") as fh:
            return fh.read()
    parts = []
    index = 1
    while True:
        part = os.path.join(AUDIO_DIR, "%s.b64.part%02d" % (name, index))
        if not os.path.isfile(part):
            break
        with open(part, "r", encoding="ascii") as fh:
            parts.append(fh.read())
        index += 1
    if not parts:
        return None
    return "".join(parts)


def main(argv):
    check_only = "--check" in argv
    failures = 0
    for name in sorted(MANIFEST):
        expected = MANIFEST[name]
        target = os.path.join(AUDIO_DIR, name)
        if check_only:
            if not os.path.isfile(target):
                print("MISSING  %s (run without --check to decode)" % name)
                failures += 1
                continue
            with open(target, "rb") as fh:
                data = fh.read()
        else:
            encoded = read_b64(name)
            if encoded is None:
                print("MISSING  %s.b64[.partNN] not found" % name)
                failures += 1
                continue
            try:
                data = base64.b64decode("".join(encoded.split()), validate=True)
            except Exception as exc:
                print("INVALID  %s: %s" % (name, exc))
                failures += 1
                continue
        digest = hashlib.sha256(data).hexdigest()
        if len(data) != expected["size"] or digest != expected["sha256"]:
            print("MISMATCH %s (size %d, sha256 %s)" % (name, len(data), digest))
            failures += 1
            continue
        if not check_only:
            tmp = target + ".tmp"
            with open(tmp, "wb") as fh:
                fh.write(data)
            os.replace(tmp, target)
        print("OK       %s (%d bytes)" % (name, len(data)))
    if failures:
        print("%d file(s) failed." % failures)
        return 1
    print("All %d audio files verified." % len(MANIFEST))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
