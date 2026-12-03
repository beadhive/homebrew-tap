# beadhive/homebrew-tap — task runner.

# List all available recipes.
default:
    @just --list

# Homebrew's actual tap clone (~/Library/Taps/beadhive/homebrew-tap) is a
# separate `git clone` of this repo's origin/main — NOT this checkout. Edit
# Formula/beadhive.rb here and `brew install`/`test`/`audit`/`bottle` will
# silently run against the stale origin copy instead. Force it to be a
# symlink back to this checkout so local verification is ever testing what
# we're about to commit. Safe to blow away and relink: it's just a cache.
_link-tap:
    #!/usr/bin/env bash
    set -euo pipefail
    REPO_DIR="{{justfile_directory()}}"
    TAP_DIR="$(brew --repository beadhive/tap 2>/dev/null || echo "$(brew --repository)/Library/Taps/beadhive/homebrew-tap")"
    if [ -L "$TAP_DIR" ] && [ "$(readlink "$TAP_DIR")" = "$REPO_DIR" ]; then
        exit 0
    fi
    echo "==> Linking Homebrew tap ($TAP_DIR) -> $REPO_DIR"
    rm -rf "$TAP_DIR"
    mkdir -p "$(dirname "$TAP_DIR")"
    ln -s "$REPO_DIR" "$TAP_DIR"

# Promote a beadhive release to Formula/beadhive.rb by hand (the release's
# `homebrew-tap` dispatch does this automatically through bump.yml). `data` is
# the release's formula data: the JSON beadhive's scripts/brew-bottle.py
# `manifest` writes, naming the version, the bottles' root_url and sha256s,
# and each target's archive. Renders the formula, then pours the release's
# bottle and runs `brew test`. Does NOT commit or push — review the diff first.
#
# The bottles are built by beadhive's release from its own attested dist
# archives; nothing is bottled or built from source here.
# Usage: just promote formula-data.json
promote data: _link-tap
    python3 scripts/promote-shim-release.py {{data}}
    @echo "==> Pouring the release's bottle + testing locally..."
    -brew uninstall --force beadhive/tap/beadhive
    brew install --force-bottle beadhive/tap/beadhive
    brew test beadhive/tap/beadhive
    brew audit --formula beadhive/tap/beadhive
    @echo "==> All checks passed. Review the diff (git diff Formula/beadhive.rb), then commit + push."

# Promote a `just release`-cut beadhive-app version to this tap's cask. Run
# this AFTER cutting the release in beadhive-app (`just release <version>`,
# which uploads the DMG HERE since beadhive-app is private and 404s
# unauthenticated downloads) -- it verifies the release asset is really
# there, computes its sha256, updates Casks/beadhive-app.rb, then reinstalls
# + audits locally. Does NOT commit or push -- review the diff yourself
# first.
#
# version is optional -- omit it to auto-detect the latest beadhive-app-*
# release on this repo. Usage: just promote-cask / just promote-cask 0.1.0
promote-cask version="": _link-tap
    python3 scripts/promote-cask-version.py {{version}}
    @echo "==> Reinstalling + auditing locally..."
    -brew uninstall --cask --force beadhive/tap/beadhive-app
    brew install --cask beadhive/tap/beadhive-app
    brew audit --cask beadhive/tap/beadhive-app
    @echo "==> All checks passed. Review the diff (git diff Casks/beadhive-app.rb), then commit + push."

# Lint GitHub workflows (actionlint, if installed) and the formula
# (`brew style` + `brew audit --strict`). Does not require the tap to be
# built/installed first.
lint: _link-tap
    #!/usr/bin/env bash
    set -euo pipefail
    if command -v actionlint >/dev/null 2>&1; then
        echo "==> actionlint"
        # -ignore: matrix-object-into-container (tests.yml:20) is a known
        # false positive (rhysd/actionlint#77) — same idiom homebrew-core's
        # own tests.yml uses to give only the Linux job --privileged.
        actionlint -ignore 'object, array, and null values should not be evaluated in template'
    else
        echo "==> actionlint not installed, skipping (brew install actionlint)"
    fi
    echo "==> brew style"
    brew style beadhive/tap/beadhive
    echo "==> brew audit --strict"
    brew audit --formula --strict beadhive/tap/beadhive
