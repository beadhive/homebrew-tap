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
  url "https://github.com/beadhive/beadhive/releases/download/v0.51.0/sha256.sum"
  sha256 "27eb55fbebbc42d9020303d20b0a751d0806d2fbf571fff0bf2126e379a92dcb"
  license "MIT"

  bottle do
    root_url "https://github.com/beadhive/beadhive/releases/download/v0.51.0"
    sha256 cellar: :any_skip_relocation, arm64_sonoma: "68f0ec25e09a114ff5455cc39dcd0d1d8acd89b84ef23d94276da63a6c552e34"
    sha256 cellar: :any_skip_relocation, arm64_linux:  "842a222fe3d4080591bf8dc762bb5fc956c3fc81ee2f51c90ff2f3dbde6be6e5"
    sha256 cellar: :any_skip_relocation, x86_64_linux: "deee4e0cffc91fbdc2e50d53ea7fa7c455f73f4fe582fdeb24eb4cc24c4156af"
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
      url "https://github.com/beadhive/beadhive/releases/download/v0.51.0/beadhive-aarch64-apple-darwin.tar.xz"
      sha256 "bf4af87308307278788770d514d54ecb822167c51021adeb87b6a830b5bd0a36"
    end
  end

  on_linux do
    on_arm do
      resource "shim" do
        url "https://github.com/beadhive/beadhive/releases/download/v0.51.0/beadhive-aarch64-unknown-linux-gnu.tar.xz"
        sha256 "54ceaa77bfd2f65c1a39281d5eaf01c2d7ec47f1bf8934e746430dedf92b2028"
      end
    end
    on_intel do
      resource "shim" do
        url "https://github.com/beadhive/beadhive/releases/download/v0.51.0/beadhive-x86_64-unknown-linux-gnu.tar.xz"
        sha256 "723634cef9eebd033b91131c5a5aa923d4dc71667e139a30b222d4132749a36f"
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
