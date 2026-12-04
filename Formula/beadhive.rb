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
  url "https://github.com/beadhive/beadhive/releases/download/v0.44.0/sha256.sum"
  sha256 "95ed42d268312a21c18d4d309d161a2e32f72499e6d199dd02c535bd384d2937"
  license "MIT"

  bottle do
    root_url "https://github.com/beadhive/beadhive/releases/download/v0.44.0"
    sha256 cellar: :any_skip_relocation, arm64_sonoma: "ba9712ebad35422214183377b9d601dc64a398e6e6a78cfda3cd222e80a3ca5e"
    sha256 cellar: :any_skip_relocation, arm64_linux:  "37fece40b37fd5b2e5ea6d65d14196efa4a23ceb5020a69f6b1c2f0ff2f1773e"
    sha256 cellar: :any_skip_relocation, x86_64_linux: "463f4712ec5663ed0f743707e3475961ff30207d16b79d438da67d8ba23eda56"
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
      url "https://github.com/beadhive/beadhive/releases/download/v0.44.0/beadhive-aarch64-apple-darwin.tar.xz"
      sha256 "3ea72c705550d0c6b2bd0b36f3aa0682610dac9580cbb845518a2f3d566241fa"
    end
  end

  on_linux do
    on_arm do
      resource "shim" do
        url "https://github.com/beadhive/beadhive/releases/download/v0.44.0/beadhive-aarch64-unknown-linux-gnu.tar.xz"
        sha256 "be3c95137f5125327f08a243e341ec6c445b857272701497d0c81787039ffe7e"
      end
    end
    on_intel do
      resource "shim" do
        url "https://github.com/beadhive/beadhive/releases/download/v0.44.0/beadhive-x86_64-unknown-linux-gnu.tar.xz"
        sha256 "2d8820f8667b956d7fc022d885052d01cedfad42b9fadfe3f4c65d5b30525dfa"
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
