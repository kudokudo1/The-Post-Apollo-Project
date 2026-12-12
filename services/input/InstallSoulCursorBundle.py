"""Install verified precompiled SC10J cursor payloads, without renderer tools."""
import hashlib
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

def install(output, fallback, size, animated, builder, bundle=None):
    if size not in builder.SIZES or not builder.SAFE_THEME.fullmatch(fallback) or fallback.startswith("PostApollo-Soul"):
        raise ValueError("INVALID_THEME_PARAMETERS")
    output = Path(output).absolute()
    if output.exists() or output.is_symlink():
        raise ValueError("OUTPUT_EXISTS")
    data = payload(size, animated, bundle)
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
        for alias in ("default", "arrow", "top_left_arrow", "left-arrow"):
            (cursors / alias).symlink_to("left_ptr")
        (theme / "index.theme").write_text(
            "[Icon Theme]\nName=Post Apollo Soul\nComment=SC10J 75 percent\nInherits=" + fallback + "\n",
            encoding="utf-8")
        builder.publish_new_directory(theme, output)
