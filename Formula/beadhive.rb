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
  url "https://github.com/beadhive/beadhive/releases/download/v0.50.0/sha256.sum"
  sha256 "4a238b059d00fcab0bcbe08c7fc2c6aac0df6a303e1a90f67258470a2ad4286c"
  license "MIT"

  bottle do
    root_url "https://github.com/beadhive/beadhive/releases/download/v0.50.0"
    sha256 cellar: :any_skip_relocation, arm64_sonoma: "6990c3ed55ab1f79c183b2f993b82b4b06c67520429a3b1a5864c762cffc2a09"
    sha256 cellar: :any_skip_relocation, arm64_linux:  "e00075698309885dc00ce1589ccfff8ae2a5265abdd95c3e29e3b29d7c13c9c7"
    sha256 cellar: :any_skip_relocation, x86_64_linux: "8b145f5e264b48bd03c9cb427f462d783f21b4f03fafb0be53f3e2d07cd242ba"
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
      url "https://github.com/beadhive/beadhive/releases/download/v0.50.0/beadhive-aarch64-apple-darwin.tar.xz"
      sha256 "84b6c7465300e9174f2feeec2fd25c6b2d4f815942d437ceb9dbe2895c3691a4"
    end
  end

  on_linux do
    on_arm do
      resource "shim" do
        url "https://github.com/beadhive/beadhive/releases/download/v0.50.0/beadhive-aarch64-unknown-linux-gnu.tar.xz"
        sha256 "4769d825c91e63ba9f7b0b5d0ddec3c8b264246fc3c1353886fcbf508400e314"
      end
    end
    on_intel do
      resource "shim" do
        url "https://github.com/beadhive/beadhive/releases/download/v0.50.0/beadhive-x86_64-unknown-linux-gnu.tar.xz"
        sha256 "83852c02133d9f5c860827a24be8dd1b61c8c35b36fa344c4e8682edfd0526ec"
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
