"""Install verified precompiled SC10J cursor payloads, without renderer tools."""
import hashlib
import os
import stat
from pathlib import Path
import tempfile
import zipfile

BUNDLE = Path(__file__).resolve().parents[2] / "assets/prism/soul-cursor-bundle.zip"
# Exact payload digests from verified CI artifact 16612035677.
HASHES = {
    "24-animated": "edf8f78761711220aeeacb2b15ce18470e3c3db9f13abbcc8ada855ac563c8bb",
    "24-static": "26aee63301126351dbca1aabdefe922b6930c1cf0f29c4ddbf8fb8d85df242df",
    "32-animated": "11d1da14d4a429da40476556523ec3acaa61ceab368ec8a337a2b3c3b3856a2c",
    "32-static": "5f8df9e38ef68c16185aa06279211182cdea4646bd0a1bcc58a6e8ef948ea607",
    "48-animated": "42b0b34c03e33cec2cc6b84abcf80ec3ae6b4e3a5f35a0f47d89d11c03528431",
    "48-static": "91cf72f8703c9d5c9adfdf9cb2210d76447b56d002be9490f805a8dcf4125e5b",
    "64-animated": "b96b80a8e4dee3108b6d05a6df06f76fefe42ff40893d6017df7e29ac8b9d3a6",
    "64-static": "d574b7e039b7f36e9fd08967d6a731178844e38bf79e146703ff5bf8c881d4f8",
    "96-animated": "0d380a636f40bdd5426d0ece9981eaf9d8d321a74312ec920e6a931430ca12b0",
    "96-static": "e700445dc04cee7c05b4ff5e858db8d9de2708d9d7a9d3a1ec456a2311c19eaf",
}

def payload(size, animated, bundle=None):
    key = f"{size}-{'animated' if animated else 'static'}"
    if key not in HASHES:
        raise ValueError("INVALID_CURSOR_VARIANT")
    archive = BUNDLE if bundle is None else Path(bundle)
    if not archive.is_file():
        raise ValueError("PREBUILT_CURSOR_BUNDLE_MISSING")
    with zipfile.ZipFile(archive) as source:
        filename = key + ".xcursor"
        matches = [item for item in source.infolist() if item.filename == filename]
        if len(matches) != 1 or not 0 < matches[0].file_size <= 32 * 1024 * 1024:
            raise ValueError("INVALID_CURSOR_BUNDLE_ENTRY")
        data = source.read(matches[0])
    if hashlib.sha256(data).hexdigest() != HASHES[key]:
        raise ValueError("CURSOR_PAYLOAD_HASH_MISMATCH")
    return data

ALIASES = ("default", "arrow", "top_left_arrow", "left-arrow")


def theme_index(fallback):
    return ("[Icon Theme]\nName=Post Apollo Soul\n"
            "Comment=SC10J 75 percent\nInherits=" + fallback + "\n").encode("utf-8")


def package_name(fallback, size, animated):
    key = f"{size}-{'animated' if animated else 'static'}"
    if key not in HASHES:
        raise ValueError("INVALID_CURSOR_VARIANT")
    # Include both package format and pinned artwork content. A different
    # fallback or asset revision must never silently reuse an old theme.
    identity = b"SC10J-package-v1\0" + theme_index(fallback) + b"\0" + key.encode() + b"\0" + HASHES[key].encode()
    return "PostApollo-Soul-v1-" + hashlib.sha256(identity).hexdigest()[:48]


def checked_stat(path, kind):
    info = path.lstat()
    if not kind(info.st_mode) or info.st_uid != os.getuid() or info.st_mode & 0o022:
        raise ValueError("UNSAFE_EXISTING_CURSOR_PACKAGE")
    return info


def verified_bytes(path, expected_size):
    fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_CLOEXEC | os.O_NONBLOCK)
    with os.fdopen(fd, "rb") as stream:
        info = os.fstat(stream.fileno())
        if (not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid()
                or info.st_mode & 0o022 or info.st_nlink != 1
                or info.st_size != expected_size):
            raise ValueError("UNSAFE_EXISTING_CURSOR_PACKAGE")
        return stream.read(expected_size + 1)


def verify_existing(output, fallback, data):
    # Never overwrite or repair an existing directory automatically.
    checked_stat(output, stat.S_ISDIR)
    cursors = output / "cursors"
    checked_stat(cursors, stat.S_ISDIR)
    if {p.name for p in output.iterdir()} != {"cursors", "index.theme"}:
        raise ValueError("EXISTING_CURSOR_PACKAGE_MISMATCH")
    if {p.name for p in cursors.iterdir()} != {"left_ptr", *ALIASES}:
        raise ValueError("EXISTING_CURSOR_PACKAGE_MISMATCH")
    index = theme_index(fallback)
    if verified_bytes(output / "index.theme", len(index)) != index:
        raise ValueError("EXISTING_CURSOR_PACKAGE_MISMATCH")
    if verified_bytes(cursors / "left_ptr", len(data)) != data:
        raise ValueError("EXISTING_CURSOR_PACKAGE_MISMATCH")
    for alias in ALIASES:
        link = cursors / alias
        info = link.lstat()
        if not stat.S_ISLNK(info.st_mode) or info.st_uid != os.getuid() or os.readlink(link) != "left_ptr":
            raise ValueError("EXISTING_CURSOR_PACKAGE_MISMATCH")


def install(output, fallback, size, animated, builder, bundle=None, reuse=False):
    if size not in builder.SIZES or not builder.SAFE_THEME.fullmatch(fallback) or fallback.startswith("PostApollo-Soul"):
        raise ValueError("INVALID_THEME_PARAMETERS")
    output = Path(output).absolute()
    data = payload(size, animated, bundle)
    if output.exists() or output.is_symlink():
        if not reuse:
            raise ValueError("OUTPUT_EXISTS")
        verify_existing(output, fallback, data)
        return
    with tempfile.TemporaryDirectory(prefix=".soul-install-", dir=output.parent) as tmp:
        theme = Path(tmp) / "theme"
        cursors = theme / "cursors"
        cursors.mkdir(parents=True)
        target = cursors / "left_ptr"
        target.write_bytes(data)
        expected = []
        for nominal in (size, size * 2, size * 3):
            w, h, x, y = builder.geometry(nominal)
            expected.extend([(nominal, w, h, x, y, builder.DELAY_MS if animated else 0)]
                            * (builder.POSES if animated else 1))
        builder.validate_cursor(target, expected)
        for alias in ALIASES:
            (cursors / alias).symlink_to("left_ptr")
        (theme / "index.theme").write_bytes(theme_index(fallback))
        builder.publish_new_directory(theme, output)
