# hep-mac-setup: ROOT and Sherpa on a Mac, and a first Higgs analysis

This tutorial takes you from a fresh Mac to your first particle-physics analysis:

1. install **ROOT** (CERN's data-analysis framework) and **Sherpa 3** (an event generator that simulates proton-proton collisions)
2. check that both work
3. simulate Higgs bosons decaying to two photons, and the QCD background of ordinary photon pairs
4. analyse both in a Jupyter notebook and see how the photon momentum ratio separates them

Time: about 1.5 hours, most of it waiting for compilation. Disk space: about 10 GB.

**Requirements:** a Mac with Apple silicon (M1 or later; `uname -m` prints `arm64`) running macOS 15 or newer, and an
administrator password. Check with `sw_vers -productVersion`. On macOS 14 or older, update macOS first (System Settings →
General → Software Update): Homebrew only provides ready-built packages for current macOS versions, and on older ones it
tries to compile everything (including LLVM and Rust) from source, which takes many hours and often fails.
Intel Macs, Linux and Windows are not covered yet.

All commands are typed in the **Terminal** app. Lines starting with `#` are comments.

---

## 1. Compilers and Homebrew

```bash
xcode-select --install
```

A window opens; click *Install*. This gives you the compilers and `git`. If it says they are already installed, check for updates:

```bash
softwareupdate --list
```

If the list contains "Command Line Tools for Xcode", install it (use the exact label it prints):

```bash
sudo softwareupdate --install "Command Line Tools for Xcode-<version>"
```

The Command Line Tools must be at least as new as your macOS, otherwise ROOT crashes when it opens a file.

Then install **Homebrew**, the package manager for macOS: follow the one-line command on <https://brew.sh> and the
"Next steps" it prints at the end (they add `brew` to your shell).

## 2. ROOT

```bash
brew install root
```

This downloads a ready-built ROOT (a few minutes). Test it:

```bash
mkdir -p ~/hep-tests && cd ~/hep-tests
cp /path/to/this/repository/tests/test_root.C .
root -l -b -q test_root.C
```

(`-l`: no splash screen, `-b`: no windows, `-q`: quit when done.) You should see

```
entries 10000, mean 0.0xx, sigma 1.0xx
Info in <TCanvas::Print>: png file test.png has been created
```

and the folder now contains `test.root` and `test.png`. Open `test.png`: a Gaussian histogram.

## 3. Sherpa

Sherpa 3 is not in Homebrew, so it is built from source. The script does everything: it installs the libraries Sherpa needs
(FastJet, LHAPDF, Rivet, YODA, ROOT), builds HepMC3 (the event-record library) with ROOT support so that Sherpa can write
its events directly as ROOT files, compiles Sherpa 3.0.5 into `~/software/sherpa-3.0.5` (20-30 minutes), downloads the proton
structure functions (PDFs) it needs, and checks the result.

```bash
bash /path/to/this/repository/install/install_sherpa_macos.sh
```

At the end it prints `3.0.5 (Erebus)` and `Sherpa linked against ROOT I/O -- OK`. If not, see Troubleshooting.

**Always run Sherpa by its full path**, `~/software/sherpa-3.0.5/bin/Sherpa`. Homebrew can install an older Sherpa 2, and a plain
`Sherpa` might start that one.

### Test it

Sherpa writes all its files into the folder you start it from, so make one folder per run:

```bash
mkdir -p ~/hep-tests/sherpa && cd ~/hep-tests/sherpa
cp /path/to/this/repository/tests/sherpa_first_test.yaml .
~/software/sherpa-3.0.5/bin/Sherpa sherpa_first_test.yaml EVENTS=100 > run.log 2>&1
```

- `sherpa_first_test.yaml` is the **run card**: it tells Sherpa what to simulate (here: a Higgs boson + 1 jet at 13.6 TeV,
  Higgs $p_T > 250$ GeV, Higgs decaying to two photons).
- `EVENTS=100` sets the number of events. Any setting of the card can be changed this way on the command line.
- `> run.log 2>&1` writes all output, including errors, to `run.log`.

It takes 2-3 minutes. Then check:

```bash
grep "SHERPA v" run.log      # must say: SHERPA v3.0.5 (Erebus)
grep "XS =" run.log | tail -1 # cross section, about 0.24 pb
ls                            # events.root, Analysis.yoda.gz, Results.zip, Process/ ...
```

## 4. Python

Create a Python environment for the analysis with Apple's own Python (`/usr/bin/python3`, installed with the Command Line Tools):

```bash
/usr/bin/python3 -m venv ~/venvs/hep
~/venvs/hep/bin/pip install --upgrade pip
~/venvs/hep/bin/pip install uproot awkward numpy pandas matplotlib fastjet jupyter
~/venvs/hep/bin/python -c "import uproot, fastjet; print('ok')"
```

Why not Homebrew's Python: on some macOS versions (e.g. 26.2) a new venv made with Homebrew's Python 3.13/3.14 ends up without
`pip` ("ensurepip ... returned non-zero exit status 1"), because that Python expects a newer system XML library. Apple's
Python does not have this problem. ROOT's own Python interface (`import ROOT`) is not available in this environment; the
analysis here does not need it (`uproot` reads ROOT files without ROOT).

## 5. Simulate signal and background

From the top folder of this repository:

```bash
mkdir -p runs/higgs runs/diphoton

cd runs/higgs
cp ../../tests/sherpa_first_test.yaml .
~/software/sherpa-3.0.5/bin/Sherpa sherpa_first_test.yaml EVENTS=2000 > run.log 2>&1      # about 3 minutes

cd ../diphoton
cp ../../cards/diphoton_background.yaml .
~/software/sherpa-3.0.5/bin/Sherpa diphoton_background.yaml EVENTS=2000 > run.log 2>&1    # about 4 minutes
cd ../..
```

The first run of a card spends most of its time on the **integration**: Sherpa works out the cross section and where in
phase space the events lie, and saves this in `Process/` and `Results.zip`. Running the same card again in the same folder
reuses it and only generates events. Change the card (cuts, energy, process) and you need a new folder.

## 6. Analyse

```bash
cd notebooks
~/venvs/hep/bin/jupyter notebook hepmc3_exploration.ipynb
```

Run all cells. The notebook reads `runs/higgs/events.root` with `uproot`, selects two isolated photons (as a detector
analysis would: other particles within $\Delta R < 0.2$ must carry less than 5% of the photon's $p_T$), clusters jets with
FastJet (anti-$k_t$, $R = 0.4$, $p_T > 30$ GeV), builds one table row per event ($m_{\gamma\gamma}$, $p_T^{\gamma\gamma}$,
jet variables) and plots them. Expected with 2000 Higgs events (your numbers will fluctuate a little):

```
Events: 2,000   with >= 2 isolated photons: 1,436
events passing photon_sel: 1,335 of 2,000
```

To look at the background, set `FILE = '../runs/diphoton/events.root'` in the first code cell and run it again. Compare,
for example, the photon $p_T$ ratio $R = p_T^{\gamma_1}/p_T^{\gamma_2}$: Higgs photons share the momentum evenly ($R$ near 1),
background photons less so.

---

## How a Sherpa run works

```bash
~/software/sherpa-3.0.5/bin/Sherpa card.yaml EVENTS=1000 > run.log 2>&1                      # integrate (first time) and generate
~/software/sherpa-3.0.5/bin/Sherpa card.yaml EVENTS=0 > integ.log 2>&1                       # integrate only
~/software/sherpa-3.0.5/bin/Sherpa card.yaml EVENTS=100000 RANDOM_SEED=1001 > run.log 2>&1   # more events, own random seed
```

- For a bigger sample, copy the card, `Process/` and `Results.zip` into several folders and run each with its own
  `RANDOM_SEED`; each run is an independent sample, and they can run in parallel.
- Events carry **weights** (`hepmc3_event/weights`; the first entry is the event weight in pb, the fourth `EXTRA__NTrials`).
  The cross section is the sum of the weights divided by the sum of `NTrials`, not by the number of events.
- In the run cards, `93` means "any jet" (light quark or gluon), `22` a photon, `25` the Higgs boson.

## Troubleshooting

| Problem | Cause and fix |
| --- | --- |
| `SHERPA v2.2...` in `run.log` | Homebrew's old Sherpa ran. Use the full path `~/software/sherpa-3.0.5/bin/Sherpa`. |
| `Fatal error: Use_HO_SM_Widths specified, but particle masses not in SM range` | Your card sets a Higgs mass other than 125.09 GeV (or a top mass other than 172.5). Add `Use_HO_SM_Widths: false` under `HARD_DECAYS`. |
| Install script stops with `libHepMC3rootIO missing` or `ROOT I/O NOT linked` | A `brew update` undid the script's patch to the HepMC3 recipe. Run the script again; it re-applies it. |
| `Library not loaded: ... libHepMC3 ...` when Sherpa starts | HepMC3 and Rivet versions do not match (usually after `brew upgrade`). Rerun the install script; it repairs this. Avoid upgrading `hepmc3` or `rivet` on their own. |
| ROOT crashes when opening or writing a file | Command Line Tools older than macOS: update them (section 1). |
| `ensurepip ... returned non-zero exit status 1` when making a venv | Homebrew's Python on some macOS versions: use `/usr/bin/python3 -m venv` (section 4). |
| `Homebrew no longer builds bottles for this configuration` or `brew install root` compiles for hours | Your macOS is too old (14 or earlier) or the Mac has an Intel chip. Stop it (Ctrl-C), update macOS to 15 or newer, update the Command Line Tools (section 1), and run the command again. |
| Sherpa seems stuck at "Calculating xs" for a new card | Integration can take long for processes with many jets; check `run.log` is still growing. A cut the simplest process can never pass also makes it hang. |

## What is in this repository

| File | Purpose |
| --- | --- |
| `install/install_sherpa_macos.sh` | installs ROOT, Sherpa 3.0.5 and its libraries with Homebrew, with ROOT output for the events |
| `tests/test_root.C` | ROOT check: histogram, file write and read, plot |
| `tests/sherpa_first_test.yaml` | Sherpa check and Higgs signal sample: $H$ + 1 jet, $p_T^H > 250$ GeV, $H \to \gamma\gamma$ |
| `cards/diphoton_background.yaml` | QCD diphoton background: $\gamma\gamma$ + 1 jet, pair $p_T > 250$ GeV |
| `notebooks/hepmc3_exploration.ipynb` | reads the Sherpa ROOT file: isolated photons, jets, event table, plots |

Tested on macOS 26 (Apple M3) with Homebrew ROOT 6.40, Sherpa 3.0.5, HepMC3 3.2.7 and Rivet 3.1.10.
