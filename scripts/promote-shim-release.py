#!/usr/bin/env python3
"""Render a beadhive release's formula data into Formula/beadhive.rb.

The formula installs the standalone Rust `bh` from bottles that beadhive's own release
workflow repacks from its attested dist archives (beadhive scripts/brew-bottle.py; ADR A6,
A12). The release publishes the bottles, archives and checksum list on its GitHub Release and
dispatches the formula data here (`homebrew-tap` job -> bump.yml), shaped like:

    {
      "formula": "beadhive",
      "version": "0.43.0",
      "root_url": "https://github.com/beadhive/beadhive/releases/download/v0.43.0",
      "cellar": "any_skip_relocation",
      "bottles": {"arm64_sonoma": "<sha256>", "arm64_linux": "<sha256>", "x86_64_linux": "<sha256>"},
      "checksums": {"url": "<.../sha256.sum>", "sha256": "<sha256>"},
      "archives": {"<target triple>": {"url": "<.../beadhive-<target>.tar.xz>", "sha256": "<sha256>"}}
    }

Only the release fields are rewritten: the top-level `url`/`sha256` (the checksum list, from
whose URL Homebrew reads the version), each target's `shim` resource `url`/`sha256` (matched by
the target triple in the URL) and the whole `bottle do` block. Everything else in the formula is
hand-edited. Every value is checked first (release URLs must name `v<version>`), and every field
must be found exactly once, so a formula whose structure drifted fails loudly instead of
half-updating.

Usage: scripts/promote-shim-release.py <formula-data.json | -> [--formula PATH] [--allow-file-urls]
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

FORMULA = Path(__file__).resolve().parents[1] / "Formula" / "beadhive.rb"
NAME = "beadhive"
CELLARS = ("any_skip_relocation", "any")

_VERSION = re.compile(r"^\d+\.\d+\.\d+$")
_SHA256 = re.compile(r"^[0-9a-f]{64}$")
_TAG = re.compile(r"^[a-z0-9_]+$")
_TRIPLE = re.compile(r"^[a-z0-9_]+-[a-z0-9_]+-[a-z0-9_]+(?:-[a-z0-9_]+)?$")
_BOTTLE_BLOCK = re.compile(r"^  bottle do\n.*?^  end\n", re.MULTILINE | re.DOTALL)


class PromoteError(Exception):
    """The formula data or the formula cannot make a correct release formula."""


def _url(value: object, allow_file: bool) -> str:
    url = str(value)
    schemes = ("https://", "file://") if allow_file else ("https://",)
    if not url.startswith(schemes) or any(c in url for c in '"\\\n #{}'):
        raise PromoteError(f"{url!r} is not an acceptable URL ({' or '.join(schemes)})")
    return url.rstrip("/")


def check(data: dict, allow_file: bool) -> dict:
    """*data* validated: the right formula, a release version, hashes and URLs only."""
    if data.get("formula") != NAME:
        raise PromoteError(f"formula data is for {data.get('formula')!r}, not {NAME!r}")
    version = str(data.get("version"))
    if not _VERSION.match(version):
        raise PromoteError(f"{version!r} is not a release version")
    cellar = data.get("cellar")
    if cellar not in CELLARS:
        raise PromoteError(f"cellar {cellar!r} is not one of {CELLARS}")
    bottles = data.get("bottles")
    if not isinstance(bottles, dict) or not bottles:
        raise PromoteError("formula data has no bottles")
    for tag, sha in bottles.items():
        if not _TAG.match(str(tag)) or not _SHA256.match(str(sha)):
            raise PromoteError(f"bad bottle {tag!r}: {sha!r}")
    archives = data.get("archives")
    if not isinstance(archives, dict) or not archives:
        raise PromoteError("formula data has no archives")
    checked_archives = {}
    for triple, archive in archives.items():
        if not _TRIPLE.match(str(triple)) or not isinstance(archive, dict):
            raise PromoteError(f"bad archive entry {triple!r}")
        url = _url(archive.get("url"), allow_file)
        if not url.endswith(f"/{NAME}-{triple}.tar.xz"):
            raise PromoteError(f"archive URL {url} is not {NAME}-{triple}.tar.xz")
        if not _SHA256.match(str(archive.get("sha256"))):
            raise PromoteError(f"archive {triple} has no valid sha256")
        checked_archives[triple] = {"url": url, "sha256": archive["sha256"]}
    checksums = data.get("checksums")
    if not isinstance(checksums, dict):
        raise PromoteError("formula data has no checksums")
    checksums_url = _url(checksums.get("url"), allow_file)
    if not checksums_url.endswith("/sha256.sum") or not _SHA256.match(str(checksums.get("sha256"))):
        raise PromoteError(f"bad checksums entry {checksums!r}")
    root_url = _url(data.get("root_url"), allow_file)
    urls = [root_url + "/", checksums_url, *(a["url"] for a in checked_archives.values())]
    for url in urls:
        if url.startswith("https://") and f"/v{version}/" not in url:
            raise PromoteError(f"{url} is not a v{version} release URL")
    return {
        "version": version,
        "root_url": root_url,
        "cellar": cellar,
        "bottles": dict(bottles),
        "checksums": {"url": checksums_url, "sha256": checksums["sha256"]},
        "archives": checked_archives,
    }


def bottle_block(root_url: str, cellar: str, bottles: dict[str, str]) -> str:
    """The `bottle do` block, macOS tags first, as `brew bottle --merge --write` orders them."""
    order = sorted(bottles, key=lambda tag: (tag.endswith("_linux"), tag))
    width = max(len(tag) for tag in order) + 1
    lines = ["  bottle do", f'    root_url "{root_url}"']
    lines += [f'    sha256 cellar: :{cellar}, {f"{tag}:":<{width}} "{bottles[tag]}"' for tag in order]
    return "\n".join(lines + ["  end"]) + "\n"


def _replace_once(text: str, pattern: re.Pattern[str], repl: str, what: str) -> str:
    new, count = pattern.subn(lambda _: repl, text)
    if count != 1:
        raise PromoteError(f"expected exactly one {what} in the formula, found {count}")
    return new


def render(formula: str, release: dict) -> str:
    """*formula* with *release*'s fields written in."""
    out = _replace_once(
        formula,
        re.compile(r'^  url "[^"]*/sha256\.sum"\n  sha256 "[0-9a-f]*"$', re.MULTILINE),
        f'  url "{release["checksums"]["url"]}"\n  sha256 "{release["checksums"]["sha256"]}"',
        "top-level `url`/`sha256` (the checksum list)",
    )
    slots = re.findall(rf'url "[^"]*/{NAME}-([a-z0-9_-]+)\.tar\.xz"', out)
    if sorted(slots) != sorted(release["archives"]):
        raise PromoteError(
            f"the formula has url slots for {sorted(slots)}, the release archives "
            f"{sorted(release['archives'])}: edit the formula's on_* blocks first"
        )
    for triple, archive in release["archives"].items():
        pattern = re.compile(
            rf'^(?P<indent> +)url "[^"]*/{NAME}-{re.escape(triple)}\.tar\.xz"\n'
            rf'(?P=indent)sha256 "[0-9a-f]*"$',
            re.MULTILINE,
        )
        match = pattern.search(out)
        indent = match.group("indent") if match else ""
        out = _replace_once(
            out,
            pattern,
            f'{indent}url "{archive["url"]}"\n{indent}sha256 "{archive["sha256"]}"',
            f"`url`/`sha256` pair for {triple}",
        )
    block = bottle_block(release["root_url"], release["cellar"], release["bottles"])
    return _replace_once(out, _BOTTLE_BLOCK, block, "`bottle do` block")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("data", help="the release's formula data (JSON file, or - for stdin)")
    parser.add_argument("--formula", type=Path, default=FORMULA, help="the formula to rewrite")
    parser.add_argument(
        "--allow-file-urls", action="store_true", help="accept file:// URLs (local proofs only)"
    )
    args = parser.parse_args(argv)
    try:
        raw = sys.stdin.read() if args.data == "-" else Path(args.data).read_text(encoding="utf-8")
        release = check(json.loads(raw), args.allow_file_urls)
        args.formula.write_text(render(args.formula.read_text(encoding="utf-8"), release))
    except (PromoteError, OSError, json.JSONDecodeError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1
    print(f"==> {args.formula}: {NAME} {release['version']}")
    print(f"    bottles: {', '.join(sorted(release['bottles']))}")
    print(f"    archives: {', '.join(sorted(release['archives']))}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
