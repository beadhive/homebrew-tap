# beadhive/homebrew-tap

## How do I install these formulae?

```sh
brew install beadhive/tap/beadhive
```

Or `brew tap beadhive/tap` and then `brew install beadhive`.

Or, in a `brew bundle` `Brewfile`:

```ruby
tap "beadhive/tap"
brew "beadhive"
```

For the desktop app cask, see "Installing beadhive-app" below.

## What `beadhive` installs

The standalone `bh`: beadhive's prebuilt Rust front door, poured from a bottle. It installs its
Python payload on first run with brew's `uv` (a dependency of the formula, 0.12.1 or later),
into `~/.beadhive/payload/<version>` (`$BH_HOME/payload/<version>` when `BH_HOME` is set), so the
first `bh` of each version needs network access to PyPI once. `bh-mcp`, `bh-host-daemon`,
`beadlog` and `beadhive-frame-bridge` are links to the same binary.

Bottles: `arm64_sonoma` (poured on macOS 14 and every later release), `arm64_linux` and
`x86_64_linux`. Intel Macs are not supported (the payload cannot install there). On an Apple
Silicon Mac older than Sonoma, `brew install` installs the same prebuilt binary from the release
archive; nothing is ever compiled.

## Releasing a new version

Automatic. beadhive's release workflow (`release.yml` in beadhive/beadhive) builds the `bh` dist
archives, repacks them into bottles (`scripts/brew-bottle.py` there), attests all of them,
publishes them on the beadhive GitHub Release `v<version>` together with the archives and the
checksum list, and only then dispatches `beadhive-release` here with the formula data. `bump.yml`
renders it into `Formula/beadhive.rb` (`scripts/promote-shim-release.py`: the checksum list's
`url`, each platform's `shim` resource and the `bottle do` block), pours the rendered formula from
its bottle and runs `brew test` on Apple Silicon macOS and x86_64 Linux, and only if both pass
commits `beadhive <version>` straight to `main` as the beadhive-automation app (a GitHub-signed
commit, refused if `main` moved during the run). This tap takes no pull requests. Nothing is built
or bottled in this repo, and `tests.yml` pours `main` again on every push.

If a release's dispatch is missed, run `bump.yml` by hand with that release's formula data (the
`shim-bottles` artifact of its beadhive release run, kept 7 days):

```sh
gh workflow run bump.yml --repo beadhive/homebrew-tap -f formula_data="$(cat formula-data.json)"
```

By hand, from the formula data a release produced (the JSON `brew-bottle.py manifest` writes):

```sh
just promote formula-data.json
```

This renders the formula, pours the release's bottle, and runs `brew test` + `brew audit`. It
does not commit or push — review the diff yourself, then commit and push.

The former from-source virtualenv formula (and its `resource` blocks, `just bottle` and
`scripts/promote-pypi-version.py`) is retired: bottles come from the release.

## Promoting a new beadhive-app version

beadhive-app releases are cut manually, from a Mac (`just release <version>` in
`beadhive-app`), which builds the universal DMG and uploads it as a release asset on *this*
repo (beadhive-app is private, so its own release assets would 404 unauthenticated downloads;
this repo must stay public for the same reason). Once that's landed, promote it to this
tap's cask:

```sh
just promote-cask 0.2.0
```

This verifies the release asset is really there (not just "the tag was pushed"), downloads it
to compute a real `sha256`, updates `Casks/beadhive-app.rb`'s `version`/`sha256`, reinstalls
locally, and runs `brew audit --cask`. It does not commit or push — review the diff yourself,
then:

```sh
git add Casks/beadhive-app.rb && git commit -m "beadhive-app 0.2.0" && git push
```

## Installing beadhive-app

```sh
brew install --cask beadhive/tap/beadhive-app
xattr -dr com.apple.quarantine /Applications/Beadhive.app
```

beadhive-app ships ad-hoc signed, not notarized (`bh-infra-5n0.5`: stay unsigned for now, it's
pre-alpha). A cask-installed copy is quarantined, so the first launch gets Gatekeeper's harsher
"Beadhive is damaged and can't be opened" dialog — which doesn't name its actual cause — rather
than the milder "developer cannot be verified" dialog a locally built copy would show. The
`xattr` step above strips that quarantine flag so the app launches.

There is no cask-level or `brew`-level opt-out for this: `HOMEBREW_CASK_OPTS='--no-quarantine'`
used to work but Homebrew deprecated and then removed that flag (`Homebrew/brew#20755`), so
setting it is now a silent no-op and the cask will still be quarantined. `brew upgrade --cask`
re-quarantines every time too, so re-run the `xattr` command after every upgrade, not just the
first install.

## Documentation

`brew help`, `man brew`, or [Homebrew's documentation](https://docs.brew.sh).
