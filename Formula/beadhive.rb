# The standalone `bh` (beadhive/beadhive ADR A6 and A12; bh-3tjsnq): a prebuilt Rust front door,
# poured from a bottle the release repacks from its own attested dist archive. It installs its
# Python payload on first run with brew's uv, into ~/.beadhive/payload/<version>.
#
# scripts/promote-shim-release.py writes the release fields from the release's formula data
# (the `homebrew-tap` dispatch in beadhive's release.yml): the checksum list's `url`/`sha256`,
# each target's archive `url`/`sha256`, and the `bottle do` block. Everything else is edited
# here by hand.
class Beadhive < Formula
  desc "CLI for managing beads issue tracking across many repositories"
  homepage "https://github.com/beadhive/beadhive"
  # The release's checksum list: a platform-independent `url` (Homebrew allows a per-platform
  # one only as a resource). The binary is the `shim` resource below.
  url "https://github.com/beadhive/beadhive/releases/download/v0.54.18/sha256.sum"
  sha256 "6d2d3a43dd8ec97ea8e17c6083be88683937b8cd8b7705f028c81c42c27fc3bb"
  license "MIT"

  bottle do
    root_url "https://github.com/beadhive/beadhive/releases/download/v0.54.18"
    sha256 cellar: :any_skip_relocation, arm64_sonoma: "771ce9d0707f837a818b7183eea4c7c2ae1d93c9e359827e87061d1a220706e9"
    sha256 cellar: :any_skip_relocation, arm64_linux:  "324497d7f2c691e0b63bfccbb2b09be82ca981455d9215bab79736c37d70c413"
    sha256 cellar: :any_skip_relocation, x86_64_linux: "1adb05647b0e5a6e72c24395086c7d804671afc8a6d83786c6074a473b2ca93c"
  end

  # The standalone shim installs its payload with a uv at or above 0.12.1 (ADR A12, point 4).
  depends_on "uv"

  # The dist archive each bottle was repacked from. A bottle is poured wherever one applies; the
  # archive is only the fallback (a macOS older than the bottle's tag) and installs the same
  # prebuilt binary, so nothing is ever compiled.
  on_macos do
    # Apple Silicon only: the payload cannot install on Intel macOS (no `cryptography` wheels;
    # beadhive ADR A2, bh-wtk4pb).
    depends_on arch: :arm64

    resource "shim" do
      url "https://github.com/beadhive/beadhive/releases/download/v0.54.18/beadhive-aarch64-apple-darwin.tar.xz"
      sha256 "e6cdcc677de556db1bc964fb5dd767cd5b16b85d00cbe283f00b1dca4023d50f"
    end
  end

  on_linux do
    on_arm do
      resource "shim" do
        url "https://github.com/beadhive/beadhive/releases/download/v0.54.18/beadhive-aarch64-unknown-linux-gnu.tar.xz"
        sha256 "a9d5fce968543eefa469ade2a43e8ae3169d0fffcac94c13b44374122fd35398"
      end
    end
    on_intel do
      resource "shim" do
        url "https://github.com/beadhive/beadhive/releases/download/v0.54.18/beadhive-x86_64-unknown-linux-gnu.tar.xz"
        sha256 "e8784bcadcf6cfdf6fde85e65e04326fbc64af2e48db401c08b1496cbc1b41fe"
      end
    end
  end

  # The shim's other entry points: one binary, and the name it is invoked as picks the payload
  # module it runs (beadhive crates/beadhive/src/lib.rs `ENTRIES`).
  ENTRY_LINKS = %w[bh-mcp bh-host-daemon beadlog beadhive-frame-bridge].freeze

  def install
    resource("shim").stage do
      bin.install "bh"
      prefix.install_metafiles
    end
    ENTRY_LINKS.each { |name| bin.install_symlink "bh" => name }
  end

  def caveats
    <<~EOS
      The first run of each version installs its Python payload with brew's uv, into
      ~/.beadhive/payload/#{version} ($BH_HOME/payload/#{version} when BH_HOME is set).
      That needs network access to PyPI once per version.
    EOS
  end

  test do
    ENV["HOME"] = testpath
    ENV["BH_HOME"] = testpath/".beadhive"
    assert_equal version.to_s, shell_output("#{bin}/bh --version").strip
    ENTRY_LINKS.each { |name| assert_equal (bin/"bh").realpath, (bin/name).realpath }
  end
end
