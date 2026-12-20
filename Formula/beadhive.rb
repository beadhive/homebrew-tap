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
  url "https://github.com/beadhive/beadhive/releases/download/v0.53.2/sha256.sum"
  sha256 "7d81ef524d4c40ef2cefc141a42014ce61e2d2329edb7b5b7f331a7bb23f3c0c"
  license "MIT"

  bottle do
    root_url "https://github.com/beadhive/beadhive/releases/download/v0.53.2"
    sha256 cellar: :any_skip_relocation, arm64_sonoma: "bcba8b23f8baf4d50a8325c3bbf27e37a177fa2b9d5a5844025273bbd0db32a3"
    sha256 cellar: :any_skip_relocation, arm64_linux:  "da26c20c1e4f7bc0b722e95d13a7cfe387eab3045838bbb0e7bcf4ace0c1df43"
    sha256 cellar: :any_skip_relocation, x86_64_linux: "64ac31665f49e4c499a56d8bb4e6e7bc75a59c14d0344a23cf8b13bef36458ed"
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
      url "https://github.com/beadhive/beadhive/releases/download/v0.53.2/beadhive-aarch64-apple-darwin.tar.xz"
      sha256 "889a1d76a43c68f3b149ed48c53733fef790bfa23331ebb599cb6d5efe1d0e09"
    end
  end

  on_linux do
    on_arm do
      resource "shim" do
        url "https://github.com/beadhive/beadhive/releases/download/v0.53.2/beadhive-aarch64-unknown-linux-gnu.tar.xz"
        sha256 "83fef0e22f4c5a942b47dced49d6e792be811dee4a6cce7ded6624bd79d78de2"
      end
    end
    on_intel do
      resource "shim" do
        url "https://github.com/beadhive/beadhive/releases/download/v0.53.2/beadhive-x86_64-unknown-linux-gnu.tar.xz"
        sha256 "82b81b6d7d272a8272ac83be71cad091ff15e604d84febac2e75696c64f2518b"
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
