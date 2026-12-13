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
  url "https://github.com/beadhive/beadhive/releases/download/v0.47.0/sha256.sum"
  sha256 "da8a1abc6c2b3820695ff7f827e17cd7dec0182d095caf42fe3ef576e7e707f2"
  license "MIT"

  bottle do
    root_url "https://github.com/beadhive/beadhive/releases/download/v0.47.0"
    sha256 cellar: :any_skip_relocation, arm64_sonoma: "6d8303b403e6faf1d7d4b8f0ced19c87936b478f27d47385c34f87e84dc9c67f"
    sha256 cellar: :any_skip_relocation, arm64_linux:  "931e2103fd07e8ea7bcafb6f95070bb5ddc517583874c4aa5015a93d6625c0fd"
    sha256 cellar: :any_skip_relocation, x86_64_linux: "e684cb6e97a2a8e5a080d39d6c7ebc28864ffdd885bb8b34fabc211c308a6ab2"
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
      url "https://github.com/beadhive/beadhive/releases/download/v0.47.0/beadhive-aarch64-apple-darwin.tar.xz"
      sha256 "727b9840db558ca158bf50a6fa2f102eced7ec75c7fe59b39d31e67e2048b475"
    end
  end

  on_linux do
    on_arm do
      resource "shim" do
        url "https://github.com/beadhive/beadhive/releases/download/v0.47.0/beadhive-aarch64-unknown-linux-gnu.tar.xz"
        sha256 "df1389217a7f7048fd7d88d9702f39585012cf275541231ff520b1d6da04d9d5"
      end
    end
    on_intel do
      resource "shim" do
        url "https://github.com/beadhive/beadhive/releases/download/v0.47.0/beadhive-x86_64-unknown-linux-gnu.tar.xz"
        sha256 "e7c700cb58c07531935467a904f546f81f7d162559f297cdd706500f95ba007e"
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

  # POST-INSTALL CHANNEL — the sentence below is one of THREE verbatim copies, and this is
  # the only one outside the beadhive repo (beadhive bead bh-0olv9.10). The others are
  # `bh`'s own setup-gate hint (src/beadhive/cli.py, _enforce_setup_gate) and README.md's
  # "First run" section, which pyproject's `readme = "README.md"` also makes the PyPI long
  # description. The canonical string is `beadhive.setup_guide.POST_INSTALL_POINTER`, whose
  # comment records all three. No test in this repo or that one can guard this copy, so:
  # if you reword it, reword it there too.
  #
  # `brew install` is exactly the route that never sees INSTALL.md, so without this the user
  # is left with `bh` on PATH, no ~/.beadhive, and every verb they try next refused by the
  # setup gate.
  def caveats
    <<~EOS
      Run `bh setup guide` to finish setup — a guided, probe-first walk from a bare
      install to a configured workspace.

      Homebrew installs `bh` alone. The four tools it drives (bd, dolt, gh,
      git-workspace) are not installed or version-matched — `bh setup check`
      reports where you stand.
    EOS
  end

  test do
    ENV["HOME"] = testpath
    ENV["BH_HOME"] = testpath/".beadhive"
    assert_equal version.to_s, shell_output("#{bin}/bh --version").strip
    ENTRY_LINKS.each { |name| assert_equal (bin/"bh").realpath, (bin/name).realpath }
  end
end
