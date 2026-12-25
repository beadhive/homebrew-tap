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
  url "https://github.com/beadhive/beadhive/releases/download/v0.54.12/sha256.sum"
  sha256 "e08711edccbcd1e516a0415baa96b0a08839c8adf89d13d3e894499abb23d45f"
  license "MIT"

  bottle do
    root_url "https://github.com/beadhive/beadhive/releases/download/v0.54.12"
    sha256 cellar: :any_skip_relocation, arm64_sonoma: "600e7a0de1b09aae591613dae4186fe921190d7138d41fcc91fabd66100b2424"
    sha256 cellar: :any_skip_relocation, arm64_linux:  "22823fd43d48ba11f63e0634220421a859b0c2e9b6c70b782501c51896ea34b1"
    sha256 cellar: :any_skip_relocation, x86_64_linux: "c2fb77e3c9b63fbc270c2db18fc8b148249b526d173deee3ef526debda1acfee"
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
      url "https://github.com/beadhive/beadhive/releases/download/v0.54.12/beadhive-aarch64-apple-darwin.tar.xz"
      sha256 "58b4ded27a64bd6444468deead22b5b3ada349fdce721e2a3e80214118106643"
    end
  end

  on_linux do
    on_arm do
      resource "shim" do
        url "https://github.com/beadhive/beadhive/releases/download/v0.54.12/beadhive-aarch64-unknown-linux-gnu.tar.xz"
        sha256 "122b6e61d7af88bf7c0b3f6c54b65756e3f61481f1a00a949083c2504876033f"
      end
    end
    on_intel do
      resource "shim" do
        url "https://github.com/beadhive/beadhive/releases/download/v0.54.12/beadhive-x86_64-unknown-linux-gnu.tar.xz"
        sha256 "86f02ef203046eef23fab2c791d6aa03367c78cdd9d5722c5d3cf8e9ee7fe631"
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
