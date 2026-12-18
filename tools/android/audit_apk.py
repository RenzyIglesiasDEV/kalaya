"""Inspect a Godot APK's settings, textures, architecture, and 16 KiB alignment.

Usage: python tools/android/audit_apk.py path/to/Kalaya.apk --output audit.json
Uses Python's standard library and does not modify the APK.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import zipfile


def project_settings(data):
    if data[:4] != b"ECFG":
        raise ValueError("Unrecognized Godot project.binary header")
    count = struct.unpack_from("<I", data, 4)[0]
    offset = 8
    result = {}
    for _ in range(count):
        length = struct.unpack_from("<I", data, offset)[0]
        offset += 4
        name = data[offset:offset + length].decode("utf-8")
        offset += length
        length = struct.unpack_from("<I", data, offset)[0]
        offset += 4
        value = data[offset:offset + length]
        offset += length
        if not name.startswith(("rendering/", "display/", "application/")):
            continue
        kind = struct.unpack_from("<I", value)[0] & 0xFFFF
        if kind == 1:
            result[name] = bool(struct.unpack_from("<I", value, 4)[0])
        elif kind == 2:
            result[name] = struct.unpack_from("<q" if len(value) >= 12 else "<i", value, 4)[0]
        elif kind == 4:
            size = struct.unpack_from("<I", value, 4)[0]
            result[name] = value[8:8 + size].decode("utf-8").rstrip("\0")
    return result


def native_library(archive, entry, apk):
    with archive.open(entry) as stream:
        header = stream.read(64)
        if header[:4] != b"\x7fELF" or header[5] != 1:
            raise ValueError(f"Unsupported native library: {entry.filename}")
        if header[4] == 2:
            phoff = struct.unpack_from("<Q", header, 32)[0]
            phsize, phnum = struct.unpack_from("<HH", header, 54)
            pattern, indices = "<IIQQQQQQ", (2, 3, 7)
        else:
            phoff = struct.unpack_from("<I", header, 28)[0]
            phsize, phnum = struct.unpack_from("<HH", header, 42)
            pattern, indices = "<IIIIIIII", (1, 2, 7)
        stream.seek(phoff)
        table = stream.read(phsize * phnum)
    segments = []
    for index in range(phnum):
        fields = struct.unpack_from(pattern, table, index * phsize)
        if fields[0] == 1:
            file_offset, address, alignment = (fields[i] for i in indices)
            segments.append({"alignment": alignment, "offset": file_offset, "virtual_address": address})
    with apk.open("rb") as stream:
        stream.seek(entry.header_offset + 26)
        name_size, extra_size = struct.unpack("<HH", stream.read(4))
    zip_offset = entry.header_offset + 30 + name_size + extra_size
    return {
        "path": entry.filename,
        "bytes": entry.file_size,
        "zip_compressed": entry.compress_type != zipfile.ZIP_STORED,
        "elf_16k_aligned": bool(segments) and all(
            s["alignment"] >= 16384 and s["offset"] % 16384 == s["virtual_address"] % 16384
            for s in segments),
        "zip_16k_alignment_ok": entry.compress_type != zipfile.ZIP_STORED or zip_offset % 16384 == 0,
        "load_segments": segments,
    }


def audit(apk):
    with apk.open("rb") as stream:
        digest = hashlib.file_digest(stream, "sha256").hexdigest()
    with zipfile.ZipFile(apk) as archive:
        entries = archive.infolist()
        textures = []
        for entry in entries:
            if not entry.filename.endswith(".ctex"):
                continue
            with archive.open(entry) as stream:
                header = stream.read(52)
            if header[:4] == b"GST2" and len(header) >= 52:
                width, height = struct.unpack_from("<II", header, 8)
                textures.append({"path": entry.filename, "width": width, "height": height,
                                 "packaged_bytes": entry.file_size,
                                 "image_format": struct.unpack_from("<I", header, 48)[0]})
        caches = [e for e in entries if "/shader_cache/" in e.filename]
        return {
            "apk": str(apk.resolve()), "sha256": digest, "apk_bytes": apk.stat().st_size,
            "uncompressed_entry_bytes": sum(e.file_size for e in entries),
            "settings": project_settings(archive.read("assets/project.binary")),
            "native_libraries": [native_library(archive, e, apk) for e in entries if e.filename.endswith(".so")],
            "texture_count": len(textures),
            "packaged_texture_bytes": sum(t["packaged_bytes"] for t in textures),
            "textures_4096_or_larger": [t for t in textures if max(t["width"], t["height"]) >= 4096],
            "largest_texture_entries": sorted(textures, key=lambda t: t["packaged_bytes"], reverse=True)[:20],
            "desktop_compressed_texture_entries": [e.filename for e in entries if ".s3tc.ctex" in e.filename],
            "shader_cache_entries": len(caches), "shader_cache_bytes": sum(e.file_size for e in caches),
        }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk", type=Path)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    report = audit(args.apk)
    content = json.dumps(report, indent=2)
    if args.output:
        args.output.write_text(content + "\n", encoding="utf-8")
        print(f"Audit saved to {args.output}")
    else:
        print(content)
