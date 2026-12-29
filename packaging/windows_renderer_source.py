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
                if _excluded_projectm_entry(name):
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


def _excluded_projectm_entry(name):
    folded = name.casefold().split("/")
    return (folded[0] in {"tests", "presets", "textures"}
            or any(part == "milkdrop-original" or part.startswith("presets-milkdrop-")
                   for part in folded)
            or PurePosixPath(name.casefold()).suffix in MEDIA_SUFFIXES)


def create_projectm_source_archive(repo, revision, output):
    """Collect only tracked, bounded source for review; never fetch or publish.

    The exact source revision and complete dependency/rebuild inputs must be
    validated separately. Reject symlinks and Git submodules from this archive;
    the pinned evaluator is collected and verified as its own archive.
    """
    import hashlib
    import re
    import subprocess

    repo, output = Path(repo), Path(output)
    if (not repo.is_dir() or repo.is_symlink()
            or not re.fullmatch(r"[a-f0-9]{40}", revision)
            or output.exists() or output.is_symlink()):
        raise ValueError("Invalid source archive inputs")
    def git(*args):
        return subprocess.check_output(
            ["git", "--no-replace-objects", "-C", str(repo), *args])
    if git("rev-parse", "HEAD").decode().strip() != revision:
        raise ValueError("Wrong ProjectM source revision")
    tree = git("ls-tree", "-r", "-z", revision)
    paths, omitted = [], []
    for record in tree.split(b"\0"):
        if not record:
            continue
        metadata, raw_name = record.split(b"\t", 1)
        mode, kind, _object = metadata.decode("ascii").split()
        name = raw_name.decode("utf-8", errors="strict")
        if _excluded_projectm_entry(name):
            omitted.append(name)
            continue
        if mode == "160000" and kind == "commit" and name == "vendor/projectm-eval":
            omitted.append(name)
            continue
        if mode not in ("100644", "100755") or kind != "blob":
            raise ValueError("Unexpected nonregular tracked source: " + name)
        if (any(part in ("", ".", "..") for part in name.split("/"))
                or any(ord(c) < 32 or ord(c) == 127 for c in name)
                or "\\" in name or ":" in name):
            raise ValueError("Unsafe tracked source pathname")
        paths.append(name)
    if (not paths or len(paths) > MAX_PROJECTM_FILES
            or len({p.casefold() for p in paths}) != len(paths)):
        raise ValueError("Invalid source file inventory")
    # Git archive only reads the pinned tree, not the working copy or cache.
    # Explicit top-level pathspec exclusions avoid an unbounded full tar and
    # do not read files intentionally excluded from review.
    excludes = [":(exclude,literal)" + name for name in omitted]
    if sum(len(x.encode()) for x in excludes) > 100_000:
        raise ValueError("Excluded source inventory too large")
    try:
        subprocess.run(["git", "--no-replace-objects", "-C", str(repo),
                        "archive", "--format=tar", "--output=" + str(output.resolve()),
                        revision, "--", ".", *excludes], check=True)
        result = audit_projectm_source_archive(output)
        with tarfile.open(output, "r:") as archive:
            actual = {i.name for i in archive if i.isfile()}
        if actual != set(paths):
            raise ValueError("ProjectM archive does not match admitted tracked files")
        digest = hashlib.sha256()
        with output.open("rb") as stream:
            for chunk in iter(lambda: stream.read(1024 * 1024), b""):
                digest.update(chunk)
        return {**result, "revision":revision, "sha256":digest.hexdigest(),
                "files":len(paths), "omitted":len(omitted),
                "distribution_authorized":False}
    except Exception:
        if output.is_file() and not output.is_symlink():
            output.unlink()
        raise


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


def verify_codegen_resolution(root, snapshots):
    """Bind the exact wheelhouse to captured runner pip-inspect graphs.

    Supply sanitized, runner-captured JSON from the bootstrap interpreter and
    the actual codegen virtual environment, not a locally guessed requirement
    list. This only checks source inputs; a fresh offline install, pip check,
    and the actual native build remain required. Multiple versions of one
    package need separately pinned wheelhouses and are rejected here.
    """
    import hashlib
    import json
    import re
    from email.parser import BytesParser
    from zipfile import ZipFile

    root = Path(root)
    receipt = verify_codegen_wheelhouse(root)
    if not isinstance(snapshots, dict) or set(snapshots) != {"bootstrap", "codegen"}:
        raise ValueError("Need both exact runner dependency graphs")
    lock = json.loads((root / "wheel-lock.json").read_bytes())
    locked = {row["name"]: row for row in lock["wheels"]}
    expected_requirements = {}
    for name, row in locked.items():
        with ZipFile(root / row["file"]) as wheel:
            record = [i for i in wheel.infolist()
                      if re.fullmatch(r"[^/]+\.dist-info/METADATA", i.filename)]
            headers = BytesParser().parsebytes(wheel.read(record[0]), headersonly=True)
            expected_requirements[name] = sorted(headers.get_all("Requires-Dist", []))
    selected = {}
    observed = set()
    for label, snapshot in sorted(snapshots.items()):
        if (not isinstance(snapshot, dict) or snapshot.get("version") != "1"
                or not isinstance(snapshot.get("installed"), list)
                or not 1 <= len(snapshot["installed"]) <= 128):
            raise ValueError("Invalid runner pip-inspect graph")
        env = snapshot.get("environment")
        if (not isinstance(env, dict) or env.get("platform_system") != "Windows"
                or str(env.get("platform_machine", "")).lower() not in {"amd64", "x86_64"}
                or not re.fullmatch(r"3\.\d+\.\d+", str(env.get("python_full_version", "")))):
            raise ValueError("Expected actual Windows x64 codegen interpreter")
        rows = []
        seen = set()
        for item in snapshot["installed"]:
            if not isinstance(item, dict) or "direct_url" in item:
                raise ValueError("Unpinned direct or editable requirement")
            metadata = item.get("metadata")
            if not isinstance(metadata, dict):
                raise ValueError("Missing installed package metadata")
            if not isinstance(metadata.get("name"), str) or not isinstance(metadata.get("version"), str):
                raise ValueError("Invalid installed package identity")
            name = re.sub(r"[-_.]+", "-", metadata["name"].lower())
            requirements = metadata.get("requires_dist", [])
            if (not isinstance(requirements, list) or len(requirements) > 256
                    or not all(isinstance(x, str) and 0 < len(x) <= 4096 for x in requirements)):
                raise ValueError("Invalid installed requirement metadata")
            if (name in seen or name not in locked
                    or metadata["version"] != locked[name]["version"]
                    or sorted(requirements) != expected_requirements[name]):
                raise ValueError("Installed graph differs from exact locked wheel: " + name)
            seen.add(name)
            observed.add(name)
            rows.append({"name":name, "version":metadata["version"],
                         "requires_dist":sorted(requirements)})
        if "pip" not in seen or (label == "bootstrap" and "virtualenv" not in seen) or (
                label == "codegen" and "ply" not in seen):
            raise ValueError("Required codegen environment component missing")
        # Only preserve bounded identity/requirement fields. Never publish
        # pip-inspect paths, installer URLs or arbitrary runner metadata.
        selected[label] = {"python":env["python_full_version"],
                           "packages":sorted(rows,key=lambda row:row["name"])}
    if observed != set(locked):
        raise ValueError("Wheelhouse contains packages absent from captured graphs")
    stable = json.dumps(selected,sort_keys=True,separators=(",",":")).encode()
    return {**receipt,"resolution_sha256":hashlib.sha256(stable).hexdigest(),
            "contexts":selected,"offline_rebuild_verified":False,
            "distribution_authorized":False}
