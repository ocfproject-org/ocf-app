# SPDX-License-Identifier: Apache-2.0
"""Source-only checks for future Windows renderer corresponding-source delivery.

This is deliberately not an activation or distribution authorization. The
held native proof and the existing regular release path do not call it.
"""
from pathlib import Path, PurePosixPath
import tarfile

MAX_PROJECTM_TAR = 512 * 1024**2
MAX_PROJECTM_FILES = 100_000
MEDIA_SUFFIXES = frozenset({
    ".milk", ".zip", ".mp3", ".flac", ".wav", ".ogg", ".oga", ".m4a", ".aac",
    ".opus", ".aiff", ".aif", ".mid", ".midi", ".mp4", ".webm", ".mov",
})


def audit_projectm_source_archive(path):
    """Require a bounded, safe Git source tar excluding upstream test presets.

    The caller must separately verify the exact source revision, file
    manifest/digest, dependency archives and the adopted distribution review.
    """
    path = Path(path)
    if (not path.is_file() or path.is_symlink()
            or not 0 < path.stat().st_size <= MAX_PROJECTM_TAR):
        raise ValueError("Invalid ProjectM source archive")
    names = set()
    count = total = 0
    try:
        with tarfile.open(path, "r:") as archive:
            for info in archive:
                count += 1
                if count > MAX_PROJECTM_FILES:
                    raise ValueError("Too many ProjectM source entries")
                name = info.name
                parts = name.split("/")
                if (not name or any(part in ("", ".", "..") for part in parts)
                        or any(ord(char) < 32 or ord(char) == 127 for char in name)
                        or "\\" in name or ":" in name):
                    raise ValueError("Unsafe ProjectM source entry")
                lowered = name.casefold()
                if lowered in names:
                    raise ValueError("Duplicate ProjectM source entry")
                names.add(lowered)
                folded = [part.casefold() for part in parts]
                if (folded[0] == "tests" or folded[:2] == ["presets", "tests"]
                        or any(part == "milkdrop-original" or part.startswith("presets-milkdrop-")
                               for part in folded)
                        or PurePosixPath(lowered).suffix in MEDIA_SUFFIXES):
                    raise ValueError("Unexpected preset, test or media source entry")
                if not (info.isfile() or info.isdir()):
                    raise ValueError("Nonregular ProjectM source entry")
                if info.isdir() and info.size != 0:
                    raise ValueError("Invalid directory size")
                if not 0 <= info.size <= MAX_PROJECTM_TAR:
                    raise ValueError("Invalid ProjectM source entry size")
                total += info.size
                if total > MAX_PROJECTM_TAR:
                    raise ValueError("ProjectM source size limit exceeded")
                if info.isfile():
                    stream = archive.extractfile(info)
                    if stream is None:
                        raise ValueError("Unreadable ProjectM source entry")
                    with stream:
                        remaining = info.size
                        while remaining:
                            chunk = stream.read(min(remaining, 1024 * 1024))
                            if not chunk:
                                raise ValueError("Truncated ProjectM source entry")
                            remaining -= len(chunk)
    except (tarfile.TarError, OSError, EOFError) as error:
        raise ValueError("Invalid ProjectM source tar") from error
    if count == 0 or total == 0:
        raise ValueError("Empty ProjectM source archive")
    return {"entries": count, "file_bytes": total}


def verify_codegen_wheelhouse(root):
    """Validate a captured, offline wheel inventory without executing a wheel.

    The producer must separately capture the actual resolved dependency graph
    on the reviewed held runner. An inventory alone is not proof of that run.
    """
    import hashlib
    import json
    import re
    from zipfile import BadZipFile, ZipFile

    root = Path(root)
    lock = root / "wheel-lock.json"
    if (not root.is_dir() or root.is_symlink() or not lock.is_file()
            or lock.is_symlink() or not 0 < lock.stat().st_size <= 128 * 1024):
        raise ValueError("Missing bounded codegen wheel lock")
    def unique(pairs):
        result = {}
        for k, v in pairs:
            if k in result:
                raise ValueError("Duplicate wheel lock key")
            result[k] = v
        return result
    data = json.loads(lock.read_bytes(), object_pairs_hook=unique)
    if (not isinstance(data, dict) or set(data) != {"schema", "wheels"}
            or data["schema"] != 1 or not isinstance(data["wheels"], list)
            or not 1 <= len(data["wheels"]) <= 128):
        raise ValueError("Invalid codegen wheel lock")
    files, names = set(), set()
    total = 0
    for row in data["wheels"]:
        if (not isinstance(row, dict) or set(row) != {"name","version","file","sha256"}
                or not all(isinstance(v, str) for v in row.values())):
            raise ValueError("Invalid wheel lock entry")
        name, version, filename, expected = (row[k] for k in ("name","version","file","sha256"))
        if (not re.fullmatch(r"[a-z0-9]+(?:-[a-z0-9]+)*", name)
                or not re.fullmatch(r"[0-9][A-Za-z0-9.+!_-]{0,95}", version)
                or not re.fullmatch(r"[A-Za-z0-9_.+!-]{1,200}\.whl", filename)
                or not re.fullmatch(r"[a-f0-9]{64}", expected)
                or name in names or filename.casefold() in files):
            raise ValueError("Unpinned or duplicate codegen wheel")
        names.add(name)
        files.add(filename.casefold())
        wheel = root / filename
        if not wheel.is_file() or wheel.is_symlink() or not 0 < wheel.stat().st_size <= 64*1024**2:
            raise ValueError("Missing bounded wheel: " + filename)
        total += wheel.stat().st_size
        if total > 256*1024**2:
            raise ValueError("Codegen wheelhouse size limit")
        with wheel.open("rb") as stream:
            actual = hashlib.sha256()
            for part in iter(lambda: stream.read(1024*1024), b""):
                actual.update(part)
        if actual.hexdigest() != expected:
            raise ValueError("Codegen wheel digest differs: " + filename)
        try:
            with ZipFile(wheel) as archive:
                metadata = [item for item in archive.infolist()
                            if re.fullmatch(r"[^/]+\.dist-info/METADATA", item.filename)]
                if len(metadata) != 1 or not 0 < metadata[0].file_size <= 128*1024:
                    raise ValueError("Missing bounded wheel metadata")
                from email.parser import BytesParser
                headers = BytesParser().parsebytes(archive.read(metadata[0]), headersonly=True)
                canonical = re.sub(r"[-_.]+", "-", headers.get("Name","").lower())
                if canonical != name or headers.get("Version") != version:
                    raise ValueError("Wheel metadata identity differs")
        except (BadZipFile,OSError) as exc:
            raise ValueError("Invalid codegen wheel archive") from exc
    if not {"pip","virtualenv","ply"} <= names:
        raise ValueError("Required codegen wheels missing")
    actual_files = list(root.iterdir())
    if (any(not p.is_file() or p.is_symlink() for p in actual_files)
            or len(actual_files) != len(files)+1
            or {p.name.casefold() for p in actual_files} != files|{"wheel-lock.json"}):
        raise ValueError("Unexpected unlocked wheelhouse member")
    return {"wheels":len(files),"sha256":hashlib.sha256(lock.read_bytes()).hexdigest()}
