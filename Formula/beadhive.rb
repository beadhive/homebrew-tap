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
  url "https://github.com/beadhive/beadhive/releases/download/v0.45.2/sha256.sum"
  sha256 "423102dfe685e6dc87fd0c11d414da7bb27b4e1b167797ba1b6b0b84acd7646a"
  license "MIT"

  bottle do
    root_url "https://github.com/beadhive/beadhive/releases/download/v0.45.2"
    sha256 cellar: :any_skip_relocation, arm64_sonoma: "f5a5b4cd21356a0978687e8b7047704df20faf4b3d1aab4fa54f6845caefc445"
    sha256 cellar: :any_skip_relocation, arm64_linux:  "6efc79ee64030f21c6639bc7fbd8c1986a7173feae810ac07bf00815f1689906"
    sha256 cellar: :any_skip_relocation, x86_64_linux: "3bfe9da4b5b118eef6a47933b6314bb0360b90783d0ecb481fb752a1299c8627"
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
      url "https://github.com/beadhive/beadhive/releases/download/v0.45.2/beadhive-aarch64-apple-darwin.tar.xz"
      sha256 "2f41ebad50ea473d4c0e29419d2f45857d3a6f2509ede321c0494bc5f63e0982"
    end
  end

  on_linux do
    on_arm do
      resource "shim" do
        url "https://github.com/beadhive/beadhive/releases/download/v0.45.2/beadhive-aarch64-unknown-linux-gnu.tar.xz"
        sha256 "61067ecf7bc2b85e5fc5fcbdc9008687cb3724f66c2498ba9317ffca25f4568d"
      end
    end
    on_intel do
      resource "shim" do
        url "https://github.com/beadhive/beadhive/releases/download/v0.45.2/beadhive-x86_64-unknown-linux-gnu.tar.xz"
        sha256 "66a0cd6be4b37db09c8c162b1b4d50c5b8b4b82d1fd82ca9adeef68ba2766daf"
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
