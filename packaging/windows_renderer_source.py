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
