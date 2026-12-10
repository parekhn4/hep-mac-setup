#!/usr/bin/env bash
# Sherpa 3.0.5 on macOS with native ROOT output (HepMC3 WriterRootTree)
# Base install + ROOT + a ROOT-enabled HepMC3 + Sherpa built with -DSHERPA_ENABLE_HEPMC3_ROOT=ON
# Run with:  bash install_sherpa_3.0.5_macos_with_root.sh
# Only needed if you want Sherpa to write .root directly

set -euo pipefail
JOBS=$(sysctl -n hw.ncpu)   # compile on all cores

command -v brew >/dev/null || { echo "Install Homebrew first: https://brew.sh"; exit 1; }
xcode-select -p >/dev/null 2>&1 || { echo "Run 'xcode-select --install' first."; exit 1; }

# ROOT 6.40's interpreter needs an SDK matching the OS. A stale Command Line Tools (old clang / old SDK) makes every ROOT file operation crash
os_major="$(sw_vers -productVersion | cut -d. -f1)"
sdk_major="$(xcrun --show-sdk-version 2>/dev/null | cut -d. -f1 || echo 0)"
if [ "${sdk_major:-0}" -lt "${os_major:-0}" ]; then
  echo "Command Line Tools SDK ($sdk_major) is older than macOS ($os_major) -- ROOT will crash."
  echo "Update first (needs your password):"
  echo "  softwareupdate --list        # find the 'Command Line Tools for Xcode' label"
  echo "  sudo softwareupdate --install \"<that label>\""
  echo "then re-run this script."
  exit 1
fi

export HOMEBREW_NO_AUTO_UPDATE=1    # the tap flips hepmc3 versions otherwise
export HOMEBREW_NO_AUTOREMOVE=1     # 'brew uninstall hepmc3' below would else sweep unrelated "orphaned" formulae

brew tap davidchall/hep
brew install --formula cmake libzip lhapdf yoda fastjet rivet root # --formula: there is now an unrelated Homebrew *cask* named "rivet", so bare names would be ambiguous

# HepMC3 with ROOT I/O 
# hepmc3 3.2.7's CMake (a) declares an ancient minimum CMake 4 rejects, and
#                      (b) defaults to C++11 while ROOT 6.40 needs >=17.

FORMULA="$(brew --repository davidchall/hep)/Formula/hepmc3.rb"
if ! grep -q "HEPMC3_CXX_STANDARD=20" "$FORMULA"; then
  /usr/bin/sed -i '' \
    's|-DHEPMC3_INSTALL_INTERFACES=ON|-DCMAKE_POLICY_VERSION_MINIMUM=3.5\n        -DHEPMC3_CXX_STANDARD=20\n        -DHEPMC3_INSTALL_INTERFACES=ON|' \
    "$FORMULA"
  echo "patched $FORMULA (a later 'brew update' may revert this -- re-run if the build fails)"
fi

# Fully remove any existing hepmc3 (a machine that grabbed the tap's brief 3.3.0 has a stale keg; brew reinstall/relink won't clear it reliably), then build 3.2.7 from source with ROOT. rivet still needs libHepMC3.3.dylib, which 3.2.7 provides, so rivet is unaffected

brew uninstall --ignore-dependencies --force hepmc3 2>/dev/null || true
brew install --formula hepmc3 --with-root
[ -e "$(brew --prefix hepmc3)/lib/libHepMC3rootIO.dylib" ] || { echo "libHepMC3rootIO missing"; exit 1; }

# build Sherpa with the ROOT flag
mkdir -p "$HOME/software" && cd "$HOME/software"
[ -d sherpa-3.0.5-src ] || \
  git clone --depth 1 --branch v3.0.5 https://gitlab.com/sherpa-team/sherpa.git sherpa-3.0.5-src
cd sherpa-3.0.5-src
rm -rf build
cmake -B build \
  -DCMAKE_PREFIX_PATH="$(brew --prefix)" \
  -DCMAKE_INSTALL_PREFIX="$HOME/software/sherpa-3.0.5" \
  -DSHERPA_ENABLE_HEPMC3=ON -DSHERPA_ENABLE_HEPMC3_ROOT=ON \
  -DSHERPA_ENABLE_RIVET=ON -DSHERPA_ENABLE_ANALYSIS=ON -DSHERPA_ENABLE_GZIP=ON
cmake --build build -j"$JOBS"
cmake --install build

lhapdf install PDF4LHC21_40_pdfas

# verify
echo "---"
"$HOME/software/sherpa-3.0.5/bin/Sherpa" --version   # expect: 3.0.5 (Erebus)
if otool -L "$HOME/software/sherpa-3.0.5/bin/Sherpa" | grep -qiE "hepmc3rootio|root/lib"; then
  echo "Sherpa linked against ROOT I/O -- OK"
else
  echo "ROOT I/O NOT linked"; exit 1
fi
echo "---"
cat <<'EOF'
Run-card syntax for ROOT output:

  EVENT_OUTPUT: HepMC3_GenEvent[events]   # full record (keeps the Higgs / truth)
  HEPMC3_IO_TYPE: 4                       # 4 = WriterRootTree, 3 = WriterRoot

Writes events.root, tree 'hepmc3_tree', branches hepmc3_event/particles/particles.*
Use HepMC3_Short[events] instead of _GenEvent for final-state-only (smaller).
EOF