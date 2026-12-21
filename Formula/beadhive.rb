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
  url "https://github.com/beadhive/beadhive/releases/download/v0.54.2/sha256.sum"
  sha256 "ee5d1f663d0ce79198535a1c8ef755d13656cc0d391e755a8399a1f5352fb667"
  license "MIT"

  bottle do
    root_url "https://github.com/beadhive/beadhive/releases/download/v0.54.2"
    sha256 cellar: :any_skip_relocation, arm64_sonoma: "13fc8eab3cd2cda354aaca5098030868b4acac88e8663f6e92b4d94046dd91b4"
    sha256 cellar: :any_skip_relocation, arm64_linux:  "2eea997fae4bb2c10ea649ee0ab17a0bd9463390698e8d476a041f404fc1405c"
    sha256 cellar: :any_skip_relocation, x86_64_linux: "4c495815a7833936cff7974ca4469dad4634a48f9143ccf5d3d993276477e344"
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
      url "https://github.com/beadhive/beadhive/releases/download/v0.54.2/beadhive-aarch64-apple-darwin.tar.xz"
      sha256 "21644e0c8aaaee75decc86fa4c1aae7991224d11b2f4442159fce016c1ced803"
    end
  end

  on_linux do
    on_arm do
      resource "shim" do
        url "https://github.com/beadhive/beadhive/releases/download/v0.54.2/beadhive-aarch64-unknown-linux-gnu.tar.xz"
        sha256 "56355f84c2d10618ef255822d2e7890a8fe66ef6fe767a03f5dfc35443d68d9a"
      end
    end
    on_intel do
      resource "shim" do
        url "https://github.com/beadhive/beadhive/releases/download/v0.54.2/beadhive-x86_64-unknown-linux-gnu.tar.xz"
        sha256 "0f3aacb7cd8c400a76c6aec2cbb581d192d084c3816fa0a358676e6dd2d8188d"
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
