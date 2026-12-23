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
  url "https://github.com/beadhive/beadhive/releases/download/v0.54.10/sha256.sum"
  sha256 "c5eae9722a0d860326d4dbbb7c560ed4f0faebc1adf909f08f8badc39ef35b3d"
  license "MIT"

  bottle do
    root_url "https://github.com/beadhive/beadhive/releases/download/v0.54.10"
    sha256 cellar: :any_skip_relocation, arm64_sonoma: "e062c916bf8b18e9e888a35a8bb37e32d57d18037a58f055691150543b6b989c"
    sha256 cellar: :any_skip_relocation, arm64_linux:  "0fc9d282d35fbfc039c8eaf17dbef62c3709a6a64fa858179b848861b0ffee6d"
    sha256 cellar: :any_skip_relocation, x86_64_linux: "5969eeae2bdf2bd0245df1a0e2c4c57f6178e755ee2d650f1e8d183c53c205e3"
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
      url "https://github.com/beadhive/beadhive/releases/download/v0.54.10/beadhive-aarch64-apple-darwin.tar.xz"
      sha256 "ee6bf5e4502f62320db395d255b987711f661b0f8a6f3c686d4070e670a0a102"
    end
  end

  on_linux do
    on_arm do
      resource "shim" do
        url "https://github.com/beadhive/beadhive/releases/download/v0.54.10/beadhive-aarch64-unknown-linux-gnu.tar.xz"
        sha256 "ea9dab8acca91d8b00c6ec8a3deeaaa45d0e9b699b458c76649d4d4aae070f10"
      end
    end
    on_intel do
      resource "shim" do
        url "https://github.com/beadhive/beadhive/releases/download/v0.54.10/beadhive-x86_64-unknown-linux-gnu.tar.xz"
        sha256 "bb02b2c3e57b58573ae637b456b92e5d4be171147c6479d9b6f88fe6cf677abc"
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
