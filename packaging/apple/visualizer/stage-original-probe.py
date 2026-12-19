"""Bounded, no-publish hosted fixture for the exact Apple CGL Original probe."""
import hashlib
from pathlib import Path
from tempfile import TemporaryDirectory
import unicodedata
from urllib.request import Request, HTTPRedirectHandler, build_opener
from zipfile import ZipFile, ZIP_DEFLATED, ZIP_STORED
import io
import stat
import sys


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


SOURCES = (
    ("presets-milkdrop-original", "e03b83e3338d8f1ed6cbcf908c719f249ef24288",
     "4479bbd10e4f4a005d636f7b0ed26004042541a62a925ca97e12ff13765b688d",
     "Milkdrop-Original", 1422296, 552, 128 * 1024, {".milk"}),
    ("presets-milkdrop-texture-pack", "6368812f27bc747b517218fbf89d21d59afce4d9",
     "38e93612f79a313830480d7458d8eb065d2b67992211a5dd0c92ef87b8607f6a",
     "textures", 3490286, 67, 4 * 1024 * 1024,
     {".bmp", ".dds", ".jpg", ".jpeg", ".png", ".tga", ".webp"}),
)


def extract(root, source):
    repo, pin, digest, folder, size, count, max_entry, extensions = source
    url = f"https://codeload.github.com/projectM-visualizer/{repo}/zip/{pin}"
    request = Request(url, headers={"Accept-Encoding": "identity"})
    with build_opener(NoRedirect()).open(request, timeout=30) as response:
        if response.status != 200 or response.geturl() != url:
            raise ValueError("Unexpected Original archive response")
        data = response.read(size + 1)
    if len(data) != size or hashlib.sha256(data).hexdigest() != digest:
        raise ValueError("Original archive did not match exact bytes and SHA-256")
    prefix = f"{repo}-{pin}/{folder}/"
    directory = root / folder
    directory.mkdir(mode=0o700)
    keys, total = set(), 0
    with ZipFile(io.BytesIO(data)) as archive:
        for item in archive.infolist():
            if not item.filename.startswith(prefix) or item.filename == prefix:
                continue
            name = item.filename[len(prefix):]
            key = unicodedata.normalize("NFC", name).casefold()
            mode = stat.S_IFMT(item.external_attr >> 16)
            if (
                not name or len(name.encode()) > 255 or any(c in name for c in "/\\:")
                or any(unicodedata.category(c) == "Cc" for c in name)
                or key in keys or mode not in {0, stat.S_IFREG}
                or item.compress_type not in {ZIP_STORED, ZIP_DEFLATED}
                or not 0 < item.file_size <= max_entry
                or Path(name).suffix.lower() not in extensions
            ):
                raise ValueError(f"Invalid Original archive entry: {name!r}")
            total += item.file_size
            if len(keys) >= count or total > 16 * 1024 * 1024:
                raise ValueError("Too many Original archive bytes or entries")
            with archive.open(item) as entry:
                content = entry.read(item.file_size + 1)
            if len(content) != item.file_size:
                raise ValueError("Original archive entry byte count mismatch")
            with (directory / name).open("xb") as out:
                out.write(content)
            keys.add(key)
    if len(keys) != count:
        raise ValueError("Incomplete Original fixture")
    print(f"{folder}: {count} exact pinned entries, {total} bytes; no case-normalized aliases")


if __name__ == "__main__":
    output = Path(sys.argv[1]).absolute()
    if output.exists() or not output.name.startswith(".milkdrop-"):
        raise ValueError("Expect an unused private .milkdrop- fixture path")
    with TemporaryDirectory(prefix=".original-stage-", dir=output.parent) as temp:
        root = Path(temp) / output.name
        root.mkdir(mode=0o700)
        for source in SOURCES:
            extract(root, source)
        root.rename(output)
