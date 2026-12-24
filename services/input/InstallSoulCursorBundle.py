"""Install verified precompiled SC10J cursor payloads, without renderer tools."""
import hashlib
import os
import stat
from pathlib import Path
import tempfile
import zipfile

BUNDLE = Path(__file__).resolve().parents[2] / "assets/prism/soul-cursor-bundle.zip"
# Verified CI artifact 16612035677 rasters, with transparent cursor-canvas padding.
HASHES = {
    "24-animated": "9bcf2d783ce059bc89def853af8024a12f62cd635b9db2eb456bfe4c462c6a98",
    "24-static": "09c721f4d3c426d7d1d4d68090595517cfa0cb3eedbe056472a3d3588bcdb2cb",
    "32-animated": "b90f974e04afd9ff71386b32af07e02b67fcd6cbf6bbae7e1a3549b014eeb2f2",
    "32-static": "beb8a2fa05936a4f25d6ad83543967af6b73a2bd99828edcc6edd12cd40829be",
    "48-animated": "b91365203b7f3d33c4845bcedf660d603bd0e4517c5d52d050d8105d5bb266cf",
    "48-static": "01d6c439538403ada98a4c71e490aa7bc789aced0089302c196f204da689f680",
    "64-animated": "34922cfa28e88fa37bb2b1e8428d2990c2a6adbcc7fc067279bb4cdca46816f3",
    "64-static": "3ee54fa23a1bbe29cad1ae5e7bb2a37db8ad34dd7127386c4782772622977e82",
    "96-animated": "c77b7e13b7f587d5be3fd68cb6f048b22be8f73d480b2a724c337ed548bab227",
    "96-static": "2e5b8ae9b506f05101997f2d0fde1e746deb66385de5604f4235aba2063d2bdd",
}

def payload(size, animated, bundle=None):
    key = f"{size}-{'animated' if animated else 'static'}"
    if key not in HASHES:
        raise ValueError("INVALID_CURSOR_VARIANT")
    archive = BUNDLE if bundle is None else Path(bundle)
    if not archive.is_file():
        raise ValueError("PREBUILT_CURSOR_BUNDLE_MISSING")
    # Exact format upper bound for this pinned variant, including all
    # square ARGB sizes, Xcursor header, TOC and per-image headers.
    frames_per_scale = 78 if animated else 1
    max_bytes = 16 + frames_per_scale * sum(48 + 4 * extent ** 2
                                            for extent in (size, size * 2, size * 3))
    with zipfile.ZipFile(archive) as source:
        filename = key + ".xcursor"
        matches = [item for item in source.infolist() if item.filename == filename]
        if len(matches) != 1 or not 0 < matches[0].file_size <= max_bytes:
            raise ValueError("INVALID_CURSOR_BUNDLE_ENTRY")
        data = source.read(matches[0])
    if hashlib.sha256(data).hexdigest() != HASHES[key]:
        raise ValueError("CURSOR_PAYLOAD_HASH_MISMATCH")
    return data

ALIASES = ("default", "arrow", "top_left_arrow", "left-arrow")

# Original SC8I role art, separate from the accepted SC10J idle pointer.
# Runtime role assignment: clickable uses the aiming strokes, grabbable
# uses the hollow ring. Standard aliases and original source stay intact.
ROLE_ART_ASSIGNMENT = {"pointer": "grab", "grab": "pointer"}
ROLE_BUNDLE = BUNDLE.with_name("soul-cursor-roles.zip")
ROLE_BUNDLE_SHA256 = "3888b67017a0ea4bb9c6841181b0fbdb2b7509ebf809fc63349b49e8fc4c7132"
ROLE_SIZES = (24, 32, 48, 64, 72, 96, 128, 144, 192, 288)
ROLE_ALIASES = {'1529c7a4d1f2306d9d5e4f3e3b18e0c0': (),
 'crosshair': ('cross', 'tcross'),
 'e-resize': ('right_side',),
 'ew-resize': ('028006030e0e7ebffc7f7070c0600140',
               'col-resize',
               'h_double_arrow',
               'sb_h_double_arrow',
               'size_hor'),
 'grab': ('9141b49c8149039304290b508d208c40', 'openhand'),
 'grabbing': ('05e88622050804100c20044008402080', 'closedhand'),
 'move': ('all-scroll', 'fleur', 'size_all'),
 'n-resize': ('top_side',),
 'nesw-resize': ('bottom_left_corner', 'size_bdiag', 'top_right_corner'),
 'not-allowed': ('crossed_circle', 'forbidden', 'no-drop'),
 'ns-resize': ('00008160000006810000408080010102',
               'row-resize',
               'sb_v_double_arrow',
               'size_ver',
               'v_double_arrow'),
 'nwse-resize': ('bottom_right_corner', 'size_fdiag', 'top_left_corner'),
 'pointer': ('9d800788f1b08800ae810202380a0822',
             'e29285e634086352946a0e7090d73106',
             'hand',
             'hand1',
             'hand2'),
 's-resize': ('bottom_side',),
 'text': ('ibeam', 'xterm'),
 'vertical-text': (),
 'w-resize': ('left_side',),
 'wait': ('left_ptr_watch', 'progress', 'watch')}

def role_payloads(builder):
    archive = ROLE_BUNDLE
    if not archive.is_file() or archive.stat().st_size > 8 * 1024 * 1024:
        raise ValueError("CURSOR_ROLE_BUNDLE_MISSING_OR_OVERSIZED")
    raw = archive.read_bytes()
    if hashlib.sha256(raw).hexdigest() != ROLE_BUNDLE_SHA256:
        raise ValueError("CURSOR_ROLE_BUNDLE_HASH_MISMATCH")
    expected = [(size, size, size, size//2, size//2, 0) for size in ROLE_SIZES]
    exact_size = 16 + sum(48 + 4*size*size for size in ROLE_SIZES)
    data = {}
    import io
    with zipfile.ZipFile(io.BytesIO(raw)) as source:
        if sorted(source.namelist()) != sorted(name + ".xcursor" for name in ROLE_ALIASES):
            raise ValueError("INVALID_CURSOR_ROLE_BUNDLE")
        for name in ROLE_ALIASES:
            entry = source.getinfo(name + ".xcursor")
            if entry.file_size != exact_size:
                raise ValueError("INVALID_CURSOR_ROLE_FRAME_SIZE")
            data[name] = source.read(entry)
            builder.validate_cursor_bytes(data[name], expected)
    return {name: data[ROLE_ART_ASSIGNMENT.get(name, name)] for name in data}



def theme_index(fallback):
    return ("[Icon Theme]\nName=Post Apollo Soul\n"
            "Comment=SC10J 75 percent with SC8I click and grab role assignment\nInherits=" + fallback + "\n").encode("utf-8")


def package_name(fallback, size, animated):
    key = f"{size}-{'animated' if animated else 'static'}"
    if key not in HASHES:
        raise ValueError("INVALID_CURSOR_VARIANT")
    # Include both package format and pinned artwork content. A different
    # fallback or asset revision must never silently reuse an old theme.
    assignment = ";".join(f"{name}={art}" for name, art in sorted(ROLE_ART_ASSIGNMENT.items())).encode("ascii")
    identity = (b"SC10J-SC8I-package-v3\0" + theme_index(fallback) + b"\0"
                + key.encode() + b"\0" + HASHES[key].encode() + b"\0"
                + ROLE_BUNDLE_SHA256.encode() + b"\0" + assignment)
    return "PostApollo-Soul-v3-" + hashlib.sha256(identity).hexdigest()[:48]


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


def verify_existing(output, fallback, data, roles):
    # Never overwrite or repair an existing directory automatically.
    checked_stat(output, stat.S_ISDIR)
    cursors = output / "cursors"
    checked_stat(cursors, stat.S_ISDIR)
    if {p.name for p in output.iterdir()} != {"cursors", "index.theme"}:
        raise ValueError("EXISTING_CURSOR_PACKAGE_MISMATCH")
    if {p.name for p in cursors.iterdir()} != {"left_ptr", *ALIASES, *roles, *(alias for values in ROLE_ALIASES.values() for alias in values)}:
        raise ValueError("EXISTING_CURSOR_PACKAGE_MISMATCH")
    index = theme_index(fallback)
    if verified_bytes(output / "index.theme", len(index)) != index:
        raise ValueError("EXISTING_CURSOR_PACKAGE_MISMATCH")
    if verified_bytes(cursors / "left_ptr", len(data)) != data:
        raise ValueError("EXISTING_CURSOR_PACKAGE_MISMATCH")
    for name, raw in roles.items():
        if verified_bytes(cursors / name, len(raw)) != raw:
            raise ValueError("EXISTING_CURSOR_PACKAGE_MISMATCH")
        for alias in ROLE_ALIASES[name]:
            link = cursors / alias
            info = link.lstat()
            if not stat.S_ISLNK(info.st_mode) or info.st_uid != os.getuid() or os.readlink(link) != name:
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
    roles = role_payloads(builder)
    if output.exists() or output.is_symlink():
        if not reuse:
            raise ValueError("OUTPUT_EXISTS")
        verify_existing(output, fallback, data, roles)
        return
    with tempfile.TemporaryDirectory(prefix=".soul-install-", dir=output.parent) as tmp:
        theme = Path(tmp) / "theme"
        cursors = theme / "cursors"
        cursors.mkdir(parents=True)
        target = cursors / "left_ptr"
        target.write_bytes(data)
        expected = [(nominal, nominal, height, xhot, yhot, delay)
                    for nominal, _, height, xhot, yhot, delay
                    in builder.expected_rasters(size, animated)]
        builder.validate_cursor(target, expected)
        for alias in ALIASES:
            (cursors / alias).symlink_to("left_ptr")
        for name, raw in roles.items():
            (cursors / name).write_bytes(raw)
            for alias in ROLE_ALIASES[name]:
                (cursors / alias).symlink_to(name)
        (theme / "index.theme").write_bytes(theme_index(fallback))
        builder.publish_new_directory(theme, output)
