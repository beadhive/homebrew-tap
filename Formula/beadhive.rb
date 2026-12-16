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
  url "https://github.com/beadhive/beadhive/releases/download/v0.49.7/sha256.sum"
  sha256 "fcb54be0a62e3defa67db24da96d9053511a73626a63cc14ea478039b1f6af92"
  license "MIT"

  bottle do
    root_url "https://github.com/beadhive/beadhive/releases/download/v0.49.7"
    sha256 cellar: :any_skip_relocation, arm64_sonoma: "1d30ef2cd78034ac1eb05ff08060cf7adff1d1d96a27f78931a2b0f4bdfc7f20"
    sha256 cellar: :any_skip_relocation, arm64_linux:  "5fad41fab43583f1c285b8ae4951ecf8fabd53e23eb125590d2e751556c9a405"
    sha256 cellar: :any_skip_relocation, x86_64_linux: "0cafd4f63398a4f7079f77e2d887d9307d037bf8f0f7c47ca935b9a5442cf243"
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
      url "https://github.com/beadhive/beadhive/releases/download/v0.49.7/beadhive-aarch64-apple-darwin.tar.xz"
      sha256 "b22cb306596b5ceb8626b3ab192f3d492d00a4d8a4dc3af31659314a726fdc40"
    end
  end

  on_linux do
    on_arm do
      resource "shim" do
        url "https://github.com/beadhive/beadhive/releases/download/v0.49.7/beadhive-aarch64-unknown-linux-gnu.tar.xz"
        sha256 "8b31f55b50af8b8899e2e5c9571fd1f8f89903f8296214d7375f800bcb64c7e5"
      end
    end
    on_intel do
      resource "shim" do
        url "https://github.com/beadhive/beadhive/releases/download/v0.49.7/beadhive-x86_64-unknown-linux-gnu.tar.xz"
        sha256 "a9bfbb20573fd0e106604539785c9f6cb1c72be7bd29182f4c31e422cd33f4b9"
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
