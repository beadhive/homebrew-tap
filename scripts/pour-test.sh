#!/usr/bin/env bash
# Pour beadhive/tap/beadhive from its bottle, prove it was poured (never built),
# and run the formula's `test do`. Used by tests.yml (main as it is) and bump.yml
# (a freshly rendered formula, before it is committed).
set -euo pipefail

brew trust beadhive/tap || true
brew install beadhive/tap/beadhive
receipt="$(brew --prefix beadhive/tap/beadhive)/INSTALL_RECEIPT.json"
if ! grep -Eq '"poured_from_bottle": *true' "${receipt}"
then
  echo "::error::beadhive was not poured from its bottle"
  exit 1
fi
brew test beadhive/tap/beadhive
