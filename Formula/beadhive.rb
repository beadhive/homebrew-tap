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
  url "https://github.com/beadhive/beadhive/releases/download/v0.53.0/sha256.sum"
  sha256 "200316245e2fe0eae3703101ef07771739b76c0b4cb7fcb57575ae1bde4ed28a"
  license "MIT"

  bottle do
    root_url "https://github.com/beadhive/beadhive/releases/download/v0.53.0"
    sha256 cellar: :any_skip_relocation, arm64_sonoma: "b02fe9409c4bc8324208e38c326b9eb21c12ffac950044bf375fc8dbdfd0f288"
    sha256 cellar: :any_skip_relocation, arm64_linux:  "96a04ff38bee6f36cdcac9a3b18c7a3a0952e12b5caf1db2c87df175d0ef89cc"
    sha256 cellar: :any_skip_relocation, x86_64_linux: "e9a336ba3cf55713e8afbe9aad62456ce7f3eb5742c2380f4d805fb2b9913868"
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
      url "https://github.com/beadhive/beadhive/releases/download/v0.53.0/beadhive-aarch64-apple-darwin.tar.xz"
      sha256 "4d76a8dfb3c8ef4e33b4f56198534a2bbbbd81af2a66fec35cf150deaed81b61"
    end
  end

  on_linux do
    on_arm do
      resource "shim" do
        url "https://github.com/beadhive/beadhive/releases/download/v0.53.0/beadhive-aarch64-unknown-linux-gnu.tar.xz"
        sha256 "6964893a9e23d5fbb71f0424b75d7955204aea6db4a8d380a2b4b420ff9bbfcc"
      end
    end
    on_intel do
      resource "shim" do
        url "https://github.com/beadhive/beadhive/releases/download/v0.53.0/beadhive-x86_64-unknown-linux-gnu.tar.xz"
        sha256 "13bc144738c5575e517815bbe584b0264c395c91fbc312e6b9f727ab64e141a0"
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
