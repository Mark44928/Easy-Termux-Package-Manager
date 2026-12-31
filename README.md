> Maintained with an `AGENTS.md` review workflow and an automated package-manager test suite.

<p align="center">
  <img src="https://img.shields.io/badge/Easy%20Termux%20Pkg%20Manager-v7.0.0-000000?logo=termux" alt="Version">
  <img src="https://img.shields.io/badge/platform-Termux-4EAA25?logo=terminal" alt="Platform">
  <img src="https://img.shields.io/badge/tests-213%20passing-brightgreen" alt="Tests">
  <a href="https://github.com/Mark44928/Easy-Termux-Package-Manager/actions/workflows/ci.yml"><img src="https://github.com/Mark44928/Easy-Termux-Package-Manager/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
</p>
<p align="center">
  <img src="https://img.shields.io/badge/shell-Bash-4EAA25?logo=gnubash&logoColor=white" alt="Bash">
  <img src="https://img.shields.io/badge/single%20file-%7E5.4k%20lines-9cf" alt="Single file">
  <img src="https://img.shields.io/badge/license-MIT-blue" alt="License">
  <img src="https://img.shields.io/badge/PRs-welcome-brightgreen" alt="PRs Welcome">
</p>

# Easy Termux Package Manager

[![CI](https://github.com/Mark44928/Easy-Termux-Package-Manager/actions/workflows/ci.yml/badge.svg)](https://github.com/Mark44928/Easy-Termux-Package-Manager/actions/workflows/ci.yml)
[![Pages](https://github.com/Mark44928/Easy-Termux-Package-Manager/actions/workflows/pages.yml/badge.svg)](https://github.com/Mark44928/Easy-Termux-Package-Manager/actions/workflows/pages.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

Install, remove, inspect, back up and repair packages on Termux.

An interactive package manager for [Termux](https://termux.dev) in a single Bash script, for people who would rather not memorize `apt` or `pkg` syntax. You type to filter the menu; the script builds and runs the commands.

<img src="docs/menu.png" width="720" alt="ETPM main menu with figlet banner, fzf preview panel, 58 actions + Exit"/>

> The banner art is stored gzip-compressed in one line of `manager.sh` and decompressed at runtime.

<!-- screenshots -->

## Screenshots

![pkg-manager --help](docs/screenshot-term.png)

## Quick start

> Three commands:

```bash
pkg install curl -y
curl -fsSL https://raw.githubusercontent.com/Mark44928/Easy-Termux-Package-Manager/master/install.sh | bash
pkg-manager
```

The installer puts the app at `$PREFIX/bin/pkg-manager` and then offers to install a **Nerd Font**, so the menu glyphs render. There is no config step.

> **Security note:** the one-liner pipes a remote script straight into `bash`. If you prefer to review it first, use Option 2 below, or download `install.sh`, read it, then run it.

---

## 📑 Table of Contents

- [Quick start](#-quick-start)
- [Highlights](#-highlights)
- [Features](#-features)
- [Requirements](#-requirements)
- [Installation](#-installation)
- [Usage](#-usage)
- [fzf pickers](#-fzf-pickers)
- [Backup / restore workflow](#-backup--restore-workflow)
- [Settings & config](#-settings--config)
- [Removing](#-removing)
- [Project Structure](#-project-structure)
- [Contributing](#-contributing)
- [License](#-license)

---

## Highlights

| | |
|--|--|
| 🎛 **58 menu entries** (58 numbered actions + Exit row) | 🔄 **Upgrade center**: refresh → pick → autoremove → clean in one flow |
| 👁 **Simulate before changing**: dry-run previews (`apt -s`) | 📊 **Package stats & disk**: sizes, per-dir usage, biggest files, cache breakdown |
| 🗃 **Cache manager**: clean all or outdated `.deb`s, browse | 🌳 **Dependency tools**: recursive tree + orphan finder |
| 🔍 **Package inspector**: info, deps, reverse deps, files, hold | 🩺 **Maintenance wizard**: on-demand or on-launch health pass |
| 📚 **Bulk operations**: many at once, or multi-select lists |  **Favorites**: bookmark, pin to menu, reinstall all in one tap |
| 🗂 **Package groups**: curated bundles + your own saved ones | 📋 **History & log viewer**: filter, charts, errors, **undo** last removal |
| 🔒 **Quiet mode + safety lock**: skip or force all confirms | 💾 **Backup & restore**: your exact package set |
| 📤 **Export/import**: plain text or JSON | 🔗 **Deep-dive tools**: deps, reverse deps, sizes, file lists |
| 📌 **Pin/hold packages**: upgrades never break them | 🩹 **Self-healing**: fix broken dependencies with one tap |
| ⚙ **Persistent settings**: stored in `~/.pkg-manager.conf` | 🎨 **18 themes** (12 truecolor) + custom themes + Nerd Font or emoji icons |
| 🛟 **Plain-text fallback**: works without `fzf` | 📋 **Timestamped history** of every action |
| 🆕 **New 4.0** | **Recycle bin** (reinstall from `.deb` offline), **system audit** (health score), **mark manual/auto**, **mirror speed test** (all 65 official mirrors), **watchlist**, **history charts** | 44–48 |
|  **New 5.0** | **12 truecolor themes** (Dracula, Catppuccin, Tokyo Night, Nord, Gruvbox, One Dark, Solarized, Everforest, Rosé Pine, Greenit, Bluney, Yellen) + **theme hub** (preview all, export to `~/.termux/colors.properties`, create/edit custom themes), **essential toolkit** bundles, **system & network dashboard**, themed text mode, banner status strip, **fzf-first pickers** everywhere | 1–3, 43, 55–58 |
| ⌨ **Consistent ESC** | ESC cancels everywhere: submenus go back a level, the top menu exits with a goodbye, and the package pickers say `Canceled.` and return (no more typed-name detours). If fzf itself ever breaks, the app explains why and finishes the session in numbered text mode | all views |
| 🖥 **New 5.1** | **Scriptable CLI**: `--check-updates` lists upgradable packages, `--quiet` prints just the count (for cron/status lines), `--doctor` runs the full system audit and exits without opening a menu | CLI |
| 🧰 **New 5.2** | **live package-info preview panes** in the install/uninstall pickers, a **not-installed-only** install list, uninstall's own finder, a **pre-flight batch preview** (aligned version column, installed-size total, already-present and not-found flags), a **banner that never hides** (it travels inside the picker as its header, so a terminal resize cannot wipe it), and a **text-mode fallback with an explanation** if fzf ever fails | 1, 3, all pickers |
| 🆕 **New 5.3/5.3.1** | the **screen clears** at startup · a **ghost hint** in every picker's input line (with live package counts where they matter) · the menu **list shows the bare action label** while the **preview panel** carries the description, **what the action actually runs** (`apt install …`, `apt purge …`, `dpkg -L …`) and its row number · picker rows **never scroll sideways**: overflow is capped to the pane and fzf itself gets `--no-hscroll --ellipsis=…`, so every row stays anchored at its start (name always readable) instead of showing a `···`-wrapped middle slice · **polished pickers**: whole-row highlight, a slim scrollbar, ranking that prefers matches on the *name* over the description, and **Ctrl-Y copies the highlighted package name** · **one list style everywhere**: text mode uses the same right-aligned `N)` numbering and `❯` prompt in the main menu and every submenu · every submenu picker ends with **⬅ Back to main menu** and **🚪 Exit pkg-manager** rows (selecting packages and then Back still installs them), and **Ctrl-Q** quits from any picker | 1, 3, all pickers |
| ⚡ **New 7.0: Flow & feedback overhaul** | live elapsed-time spinner during package operations with a clear `✓ done in Ns` / `✗ failed after Ns` result line · text-mode main menu **quick keys** (`i` install · `s` search · `u` upgrade · `c` clean · `l` list · `d` doctor · `?` whats-new) · fzf action previews now name their menu group (`row 6 · PACKAGES & UPDATES`) · refreshed welcome tour | all views |
| 🎨 **New 6.0: UI & UX overhaul** | responsive status strip (drops fields on narrow terminals) · one-time welcome tour on first interactive launch · grouped main menu with section headings · themed confirm prompts (y/yes accepts) · titled headers + full-width rules above text-mode pickers · fzf previews get a titled details pane · aligned key/value dashboards | all views |
| 🔎 **New 5.4** | **Search packages** (menu row 2): `apt-cache search` by name **or** description → pick a match (fzf or numbered) → an **info brief** (installed/candidate state, download size, description) → the normal confirm before `apt install`; already-installed hits are **marked**; the text-mode install path shows the same brief before apt runs, so nothing is installed blind · `--search` CLI with distinct exit codes (0 hits / 1 no-match / 2 bad usage) · friendlier apt error hints | 2, all pickers |
| 🔍 **fzf integration** | fzf is a first-class picker: **every package prompt** (reinstall, purge, hold, info, notes, watch, …) opens as a fuzzy finder with the live info preview (ESC cancels back to the menu), multi-select install/uninstall with a **live package-info preview pane** (dpkg status + size-humanized `apt-cache show`, `bat`-colored), an **info pane on the main menu and command palette** describing every entry, search-result multi-pick, and the text-mode menu, all theme-colored and all with ESC fallback to typing | 1–3, 44 |
| 📐 **Screen-adaptive** | the banner and status strip ride inside every picker (they are its header), so they survive a terminal resize; pickers still stay below 100% height (fullscreen fzf switches to the alternate screen and hides them), lists entries top-down in natural order, and moves the preview pane to the side on wide/landscape terminals or below on narrow ones | all fzf views |
| 🧹 **Clean install picker** | only packages you have **not** installed are offered (no more scrolling past 500 installed names); uninstall gets its own finder with installed-only rows and a removal-flavoured preview | 1, 3 |

## Features

| Category | What you get | Menu |
|----------|--------------|:----:|
| 📦 **Basic** | Install, **search**, uninstall, reinstall/repair, upgrade center, clean cache, autoremove | 1–9 |
| 📜 **Upgradable** | live upgradable list with per-package actions | 18 |
| 👁 **Preview** | Simulate install / remove / upgrade before doing anything | 25 |
| 📊 **Insight** | Package stats & disk drill-down, package inspector, sizes, files, owner | 12–14, 26, 31 |
| 🔗 **Relationships** | Dependency tree, dependencies, reverse dependencies, orphan finder | 10, 11, 51, 28 |
| 📌 **Maintenance** | Pin/hold, purge, fix-broken, maintenance wizard (on-demand or on-launch) | 15–17, 32 |
| 📚 **Bulk** | Install/remove many, multi-select from installed/upgradable lists, favorites (pinnable), groups | 29, 30, 33 |
| 💾 **Data** | Backup, restore, export (txt/JSON), import | 19–22 |
| 🔧 **Tooling** | Dependency doctor, cache manager, history & log viewer (filter/charts/undo/clear), settings | 23, 24–25, 27, 58 |
| 🆕 **New 3.0** | Local .deb, downgrade, download-only, hold version, file search, changelog, why, notes, snapshot, palette | 34–43 |
| 🆕🆕 **New 4.0** | Watchlist, mirror speed test, system audit, mark manual/auto, recycle bin | 44–48 |
| 🆕 **New 4.1** | Optional repositories, undo last batch, dependency tree, health dashboard, snapshot/diff hub | 49–53 |
|  **New 5.0** | Real terminal themes (truecolor + Termux `colors.properties` export), theme preview hub, **fzf-first pickers** (install/uninstall multi-select with previews, palette, text menu), **CLI flags** (`--help --version --theme --list-themes --export-theme --export-all-themes`), essential toolkit, system & network info, what's-new screen | 1–3, 43, 54–58 |
| 🔎 **New 5.4** | Repository **search** with a pre-install info brief (state · size · description), installed-result markers, hardened `--search` CLI | 2 |
| 🎨 **New 6.0** | UI & UX overhaul: responsive status strip, welcome tour, grouped main menu, themed confirms, picker headers, fzf details pane, aligned dashboards | all views |
| ⚡ **New 7.0** | Flow & feedback overhaul: live elapsed-time spinner + done/failed summary, text-mode quick keys, group names in fzf previews, refreshed welcome tour | all views |

## 📋 Requirements

- [Termux](https://termux.dev): F-Droid or the [GitHub builds](https://github.com/termux/termux-app/releases) (Google Play builds are deprecated)
- `bash`: preinstalled
- `apt` / `dpkg`: preinstalled
- `curl`: needed for the one-liner / manual install (install with `pkg install curl -y`)
- [`fzf`](https://github.com/junegunn/fzf): **optional UI** for the fuzzy menu, multi-select install/uninstall with previews, palette and every submenu. `install.sh` never installs it; the app works in text mode without it. Disable with `FZF_ENABLED=0` (falls back to the numbered text lists).
- **Nerd Font**: **CaskaydiaCove** (recommended) or **FiraCode** (alternative), both bundled in this repo (`fonts/`); the installer lets you pick and installs it safely (atomic temp-file + rename, then `termux-reload-settings`). Without one, switch to emoji icons from **Settings → Icons**.

## 🛠 Installation

### Option 1: One-liner (recommended)

```bash
pkg install curl -y
curl -fsSL https://raw.githubusercontent.com/Mark44928/Easy-Termux-Package-Manager/master/install.sh | bash
```

This installs **fzf** (if missing), downloads the manager to the global **`$PREFIX/bin/pkg-manager`** (`/data/data/com.termux/files/usr/bin` in Termux), syntax-checks it, and asks which **Nerd Font** to install: **CaskaydiaCove** (recommended) or **FiraCode**. The font is written to a temp file and atomically renamed to `~/.termux/font.ttf` (overwriting it in place can crash the renderer), then settings are reloaded. From then on, `pkg-manager` launches it. When run through the pipe, the installer skips the auto-launch, so run `pkg-manager` yourself. To pick the font non-interactively, set `FONT=1`, `FONT=2`, or `FONT=skip`.

Handy flags for scripted installs:

```bash
bash install.sh --yes                      # no prompts, don't launch the app
bash install.sh --theme dracula            # also write the terminal palette:
                                           #   ~/.termux/colors.properties
bash install.sh --yes --theme catppuccin   # both, for dotfiles / cron setups
```

> `--theme` accepts the truecolor themes only (`pkg-manager --list-themes` shows them all). The previous `colors.properties` is kept as `colors.properties.pkg-manager.bak`; remove it or use **Settings → Themes → Restore** to get your old palette back.

### Option 2: Clone & run

```bash
pkg install git fzf curl -y
git clone https://github.com/Mark44928/Easy-Termux-Package-Manager.git
cd Easy-Termux-Package-Manager
chmod +x manager.sh
./manager.sh
```

### Option 3: Manual

```bash
pkg install curl -y
curl -fsSL https://raw.githubusercontent.com/Mark44928/Easy-Termux-Package-Manager/master/manager.sh -o pkg-manager
chmod +x pkg-manager
mv pkg-manager "$PREFIX/bin/"
pkg-manager
```

## 🎮 Usage

Launch it from the installed path or straight from the clone:

```bash
pkg-manager      # installed via install.sh / manual method
./manager.sh     # or run straight from the cloned repo
```

### ⌨ Non-interactive flags

```bash
pkg-manager --help             # full help text
pkg-manager --version          # v7.0.0
pkg-manager --list-themes      # palette preview of all 18 built-in + custom themes
pkg-manager --theme dracula    # set the app theme (writes ~/.pkg-manager.conf)
pkg-manager --export-theme tokyo
                                # write that palette to ~/.termux/colors.properties,
                                # then run: termux-reload-settings
pkg-manager --export-all-themes ~/palettes
                                # write one <theme>.colors.properties per truecolor
                                # theme into a folder (great for dotfile repos)
pkg-manager --theme-info nord   # every role of a palette: bg, fg, red, bright_cyan…
pkg-manager --search bash       # apt-cache name+description search (read-only;
                                # exit 0 hits / 1 no-match / 2 bad usage)
pkg-manager --why bash          # manual/auto reason + reverse dependencies
pkg-manager --largest 15        # largest installed packages + total size
pkg-manager --triage           # read-only upgrade/orphan/residual-config/cache report
pkg-manager --health-dashboard # write a standalone visual health dashboard
pkg-manager --health-dashboard ~/package-health.html
pkg-manager --lock ~/pkg.lock # write exact package=version pins (default ~/pkg-lock.txt)
pkg-manager --restore-lock ~/pkg.lock # dry-run the pins from that file
pkg-manager --restore-lock ~/pkg.lock --apply # install the exact pins
pkg-manager --profiles         # core, dev, net, power, media, themes, everything
pkg-manager --profile-apply media   # dry-run built-in media profile
pkg-manager --profile-apply dev --apply # apply the development profile
pkg-manager --stats             # installed/upgradable counts, apt lists, themes
pkg-manager --stats-json        # same numbers as JSON
pkg-manager --backup ~/pkgs.txt # non-interactive package snapshot (new)
```

> `install.sh --theme <name>` does the export for you right after installing. `--export-theme` accepts the 12 truecolor themes plus any custom theme (it derives a full 18-slot palette from the six accent colors); the 7 legacy 256-color themes can't be expressed as a full ANSI table.

**Custom themes:** Settings → Themes & terminal colors → Create or edit a custom theme. The editor asks for six colors (hex or 0–255), writes `~/.pkg-manager-themes/<name>.json`, and adds the theme to the picker and `--list-themes`. Re-run it with the same name to edit.

### 🔍 fzf pickers

With **fzf** installed it *is* the UI, themed to match the current color scheme (backgrounds, pointer `➜`, marker `✓`). Toggle **Settings → fzf picker** to disable it; the numbered text lists take over.

| Where | What you get |
|-------|--------------|
| **Text-mode main menu** | no filter; a right-aligned numbered list (1–58, `0` exits). Type a number and press Enter |
| **Install / Uninstall** (1, 3) | multi-select from the not-yet-installed packages (install) or installed packages (uninstall), with a live `apt-cache show` preview, then a batch preview before apt runs. **ESC** / **Back** returns to the menu |
| **Search packages** (2) | type a term, fuzzy-pick a match (live info preview), then a one-line **brief** (state · size · description) and the normal confirm; already-installed hits are marked |
| **Command palette** (43) | fuzzy-find any of the 58 actions |

```bash
fzf -m --layout=reverse --cycle --info=inline \
    --preview='apt-cache show {} | head -n 12' --preview-window='right:45%:wrap'
```

Disable it entirely with `FZF_ENABLED=0` in `~/.pkg-manager.conf` (or `NO_FZF=1` in the environment), or toggle **Settings → fzf picker**. The package list itself is cached under `~/.pkg-manager-fzf-cache` for ~30 minutes, so repeat picks open instantly.

### 📟 The menu at a glance

> **fzf** (installed by default) *is* the UI: type to filter, Enter to run. With neither fzf nor a TTY, just type the number and press Enter.

```text
  Easy Termux Package Manager · v7.0.0

 1) 📦 Install a package
 2) 🔎 Search packages
 ⋮
58) ⚙ Settings
 0) 🚪 Exit
❯
```

### 🧭 Menu map

#### 📦 Core: everyday package actions (1–9)

| # | Option | What it does |
|:-:|--------|--------------|
| 1 | 📦 Install a package | `apt install -y <name>` |
| 2 | 🔎 Search packages | `apt-cache search` by name or description → info brief (state · size · description) → install a match |
| 3 | 🗑  Uninstall a package | `apt remove -y <name>` |
| 4 | 📜 List installed packages | `apt list --installed` |
| 5 | 🔧 Reinstall / repair a package | `apt install --reinstall -y <name>` |
| 6 | 🔄 Upgrade center | `apt update`, pick what to upgrade, then `apt autoremove` + `apt clean` |
| 7 | 🧹 Clean download cache | `apt clean` |
| 8 | ℹ  Show package info | `apt show <name>` |
| 9 | 🧽 Autoremove cleanup | `apt autoremove -y` |

#### 🔗 Relationships & files (10–14)

| # | Option | What it does |
|:-:|--------|--------------|
| 10 | 🔗 Dependencies | `apt depends <name>` |
| 11 | 🔃 Reverse deps | `apt rdepends <name>` |
| 12 | ⚖  Package size | `apt-cache show <name>` |
| 13 | 📁 Installed files | `dpkg -L <name>` |
| 14 | 🏷  File owner | `dpkg -S <path>` |

#### 📌 Maintenance & safety (15–17, 32)

| # | Option | What it does |
|:-:|--------|--------------|
| 15 | 📌 Pin / hold packages | `apt-mark hold/unhold` |
| 16 | 🧨 Purge a package | `apt purge -y <name>` |
| 17 | 🩹 Fix broken packages | `apt --fix-broken install -y` |
| 32 | 🩺 Maintenance wizard | health pass: optional `apt update` refresh, upgradable, orphans, broken packages, cache, held |

#### 💾 Data & backup (19–22)

| # | Option | What it does |
|:-:|--------|--------------|
| 19 | 💾 Backup installed packages | dump names to `~/pkg-backup-*.txt` |
| 20 | ♻  Restore from backup | installs the listed packages (batched into one `apt install`, falls back to per-package reporting on failure) |
| 21 | 📤 Export package list | plain text, or JSON when `python3` is installed (else auto-falls back to text) |
| 22 | 📥 Import package list | install from any list file |

#### 🛠 Tooling (23–25)

| # | Option | What it does |
|:-:|--------|--------------|
| 23 | 🔧 Dependency doctor | check/install `fzf`, `git`, `curl`, `figlet` |
| 24 | 📋 History & log viewer | view/filter the log (incl. **charts & statistics** with per-day bars and top actions), show errors, undo last removal, clear (undo reads the action log, so keep “History log” enabled in Settings) |
| 25 | 👁  Simulate a change | `apt install -s` / `remove -s` / `upgrade -s` dry-runs |

#### 📊 Insight & upgrades (18, 26–28, 31)

| # | Option | What it does |
|:-:|--------|--------------|
| 18 | 📈 Upgradable list | `apt list --upgradable` |
| 26 | 📊 Package stats & disk | overview, per-directory disk usage, largest files, cache breakdown |
| 27 | 🗃  Cache manager | `apt clean`, `apt autoclean`, or browse cached `.deb` files |
| 28 | 🌳 Dependency tools | recursive dependency tree + orphan finder |
| 31 | 🔍 Package inspector | info + dependencies + reverse deps + installed files + hold status + **why it is installed** (manual/auto, repo origin, safe-removal hint) in one screen |

#### 📚 Bulk, favorites & groups (29–30, 33)

| # | Option | What it does |
|:-:|--------|--------------|
| 29 | 📚 Bulk operations | install/remove many, or multi-select from installed/upgradable lists |
| 30 |  Favorites | add/remove/show, install all, install one, pin to main menu |
| 33 | 🗂  Package groups | curated bundles (web dev, python dev, media…) + custom groups |

#### 🆕 New in 3.0: advanced (34–43)

| # | Option | What it does |
|:-:|--------|--------------|
| 34 | 📁 Local .deb install | `dpkg -i <file>` then `apt --fix-broken install -y` if needed |
| 35 | 🔧 Downgrade package | `apt install <pkg>=<ver>` from `apt-cache madison` |
| 36 | 🗃 Download only | `apt download` or `apt install --download-only` to cache |
| 37 | 📌 Hold specific version | install chosen version then `apt-mark hold` |
| 38 | 🔎 File search (pre-install) | `apt-file search` / `pkgfile` or `dpkg -S` fallback |
| 39 | 📋 Changelog | `apt changelog` / `apt-get changelog` or `apt show` |
| 40 | 🔗 Why installed | `apt-mark showmanual/showauto` + `apt rdepends` |
| 41 | 📝 User notes | annotate packages in `~/.pkg-manager-notes` (`pkg::note`) |
| 42 | 💾 Snapshot / Diff | full device snapshot as tar (`pkg-list.txt` + favs/groups/conf/notes) to `~/pkg-snapshot-*.tar.gz`, then list/diff/restore/delete snapshots in one hub |
| 43 | 🪄 Command palette | fuzzy-find any of the 58 options with `fzf` |

#### 🆕🆕 New in 4.0: watch, speed, audit, recycle (44–48)

| # | Option | What it does |
|:-:|--------|--------------|
| 44 | 👁 Package watchlist | track packages in `~/.pkg-manager-watch`, compare installed vs candidate versions, `termux-notification` summary when updates appear |
| 45 | 🌐 Mirror speed test | times candidate mirrors (official + community), shows a ranked table, optionally rewrites the main repo line in `sources.list` (old file kept as `.bak`) and runs `apt update` |
| 46 | 🛡 System audit | health score from upgrades, orphans, holds, leftover configs, cache weight and free disk, with a findings list |
| 47 | ☑ Mark manual / auto | `apt-mark manual/auto`, show manual/auto lists, `apt satisfies` (what provides a virtual package) |
| 48 | 🗑 Recycle bin | with **Settings → Recycle bin** on, every remove/purge first downloads the `.deb` into `~/pkg-trash/`; restore one or all of them later via `dpkg -i` (+ `apt --fix-broken install`); no network needed |

> The mirror test only touches the **main** repo line; `root` and `x11` repos in `sources.list.d/` are never modified.

#### 🆕 New in 4.1: repos, undo, graph, health, snapshot/diff (49–53)

| # | Option | What it does |
|:-:|--------|--------------|
| 49 | 📂 Optional repositories | add/remove `root` and `x11` snippet files under `sources.list.d/` (files are kept as `disabled.bak` before removal), peek the main line |
| 50 | 📋 Undo last batch | audit-logged replay/reverse of the last install/remove/purge batch; pick the entry to invert |
| 51 | 🔗 Dependency tree | colored dependency graph for one package: forward `Depends`/`Recommends`/`Suggests` tree, reverse dependents, and whether it was installed manually or pulled in as a dependency |
| 52 | 🛡 Health dashboard | combined check: upgradables, broken deps, disk headroom, cache weight, stale locks, dpkg state, with repair suggestions |
| 53 | 💾 Snapshot / Diff | shortcut to the full snapshot hub (same as row 42) |

#### New in 5.0: self-update, toolkit, dashboards (54–58)

| # | Option | What it does |
|:-:|--------|--------------|
| 54 | ⬆ Update pkg-manager | downloads the latest `manager.sh` from GitHub, syntax-checks it (`bash -n`), then atomically replaces the running copy |
| 55 |  Essential toolkit | one-tap bundles: Core (git, curl, wget, nano, termux-tools) · Dev (python, nodejs, jq) · Net (openssh, rsync, nmap) · Power (htop, ripgrep, fd, tree, bat) · Media (ffmpeg, mpv, yt-dlp) · Themes (starship, micro, neovim, lazygit) · or everything |
| 56 | 🌐 System & network info | read-only dashboard: kernel, CPU, RAM, disk, Termux version, batteries via `termux-battery-status`, public IP via curl |
| 57 |  What's new in v7.0.0 | the changelog screen for this release |

> Self-update replaces the script you are currently running (repo copy or `$PREFIX/bin/pkg-manager`) and asks first; restart the app to use the new version.

#### 🚪 Exit & pinned favorites

| # | Option | What it does |
|:-:|--------|--------------|
| 58 | ⚙  Settings | backend, **Themes & terminal colors** (theme hub: pick / preview / export palette / restore), icons, toggles, quiet mode, safety lock |
| 59+ | 📍 Pinned: *name* | one-tap install of a pinned favorite (appears when Favorites are pinned) |
| 0 | 🚪 Exit | leaves the app |

> Labels above use emoji icons; in the app they render as Nerd Font glyphs by default (or emoji if `ICONS=emoji`). Keep the label *text* matching the `OPTION_*` definitions in `manager.sh`; if a label changes, update these tables too.
>
> Commands assume the default `apt` backend; switch to Termux's `pkg` wrapper anytime from **Settings → Package manager**. Note: the inspect & dependency tools (dependencies, sizes, files, owner, hold, purge, fix-broken, stats, cache, dependency tree, orphan finder, maintenance) call `apt`/`dpkg` directly where `pkg` has no equivalent subcommand; plain install/remove/upgrade/clean always respect your chosen backend.

### 🏁 First run

1. Install (any option above) and run `pkg-manager`
2. Pick **🔄 Upgrade center** first: refresh lists, upgrade, autoremove and clean in one flow
3. Visit **⚙  Settings** to pick your backend (`apt`/`pkg`), color theme, quiet mode, and safety lock
4. Optional: **💾 Backup installed packages** so you can restore later
5. Optional: add the packages you always want to **Favorites**, then pin them to the main menu or reinstall them all on a fresh setup

### 💾 Backup / restore workflow

```bash
# Create a backup (option 19) → ~/pkg-backup-20260802-123456-<pid>.txt
# On a fresh device:
# Option 20 → pick the file → confirm → everything reinstalls
# Or restore with a one-liner (the app batches the same way):
tr ' ' '\n' < ~/pkg-backup-*.txt | xargs apt install -y
```

### ⚙ Settings & config

Inside **⚙ Settings** (main menu 58, the last numbered row) you get: package manager, **Themes & terminal colors** (the single theme entry, which opens the theme hub: pick / preview all / create or edit a custom theme / apply to Termux / export palette / restore), icons, safety confirms, history log, show config file, quiet mode, safety lock, maintenance on launch, recycle bin, **fzf picker** (on/off), and Back.

Settings are persisted to `~/.pkg-manager.conf`:

```ini
MGR=apt           # apt or pkg
THEME=green       # legacy 256-color: green, blue, purple, red, amber, teal, mono
                  # real truecolor themes (official palettes): nord, dracula, catppuccin,
                  # tokyo, gruvbox, onedark, solarized, everforest, rosepine
                  # truecolor themes can also be exported to ~/.termux/colors.properties
                  # from the theme hub (Settings → Themes & terminal colors) so the
                  # whole Termux terminal matches
CONFIRM=1         # ask before destructive actions
LOG_ENABLED=1     # write action history
ICONS=nerd        # nerd (font glyphs) or emoji
QUIET=0           # 1 = skip all confirmation prompts
LOCK=0            # 1 = always confirm destructive ops (blocks quiet mode)
STARTUP_CHECK=0   # 1 = run the maintenance wizard on every launch
FAVS_PINNED=0     # 1 = show favorite packages at the end of the main menu
RECYCLE=0         # 1 = keep a .deb in ~/pkg-trash before every remove/purge
FZF_ENABLED=1     # 1 = fzf-first pickers (install/uninstall/palette/menu)
```
> `NO_FZF=1` in the environment disables the same code paths without touching the config; handy for tests and slow terminals.

Changes made in **Settings** apply immediately; edits to the file itself apply on the next launch.

> The config is parsed as plain `KEY=VALUE` data (never executed), so a stray line, comment or even a CRLF/Windows-created file is harmless: unknown keys are ignored and invalid values fall back to the defaults above.

> **Icons:** the default `nerd` set uses Nerd Fonts glyphs and needs a Nerd Font installed in the terminal. If you see empty boxes, switch to `emoji` from **Settings → Icons** (or set `ICONS=emoji` above).

## 📁 Project Structure

```
Easy-Termux-Package-Manager/
├── fonts/          # CaskaydiaCove + FiraCode Nerd Fonts, Regular (bundled, ~5.4 MB total)
├── install.sh      # installer → global $PREFIX/bin/pkg-manager (uses local manager.sh, else downloads)
├── manager.sh      # the entire app (~5k lines, single file)
├── Makefile        # dev tasks: run / test / lint / check / install / uninstall / clean
├── tests/          # automated harness (fakebin stubs + 213 tests); run bash tests/run-tests.sh
├── LICENSE         # MIT License
└── README.md       # Docs

~/.termux/font.ttf       # Termux app font (set by the installer's font prompt)
~/.pkg-manager.conf      # settings (created the first time you change a setting)
~/.pkg-manager.log       # action history (created on the first logged action)
~/.pkg-manager-favs      # favorites list (created by the Favorites option)
~/.pkg-manager-groups    # custom package groups (created by Package groups)
~/.pkg-manager-notes     # user notes (created by User notes option)
~/.pkg-manager-watch     # watchlist, one package per line (created by Package watchlist)
~/pkg-trash/*.deb        # recycle bin: .debs kept before removals (created by removals when RECYCLE=1)
~/pkg-backup-*.txt       # backups (created by Backup option)
~/pkg-snapshot-*.tar.gz  # full snapshots (created by Full snapshot option)
```

## 🧹 Removing

```bash
rm "$PREFIX/bin/pkg-manager"       # the app
rm ~/.pkg-manager.conf ~/.pkg-manager.log   # its settings & history (optional)
```

## 🤝 Contributing

Open an [issue](https://github.com/Mark44928/Easy-Termux-Package-Manager/issues) or submit a PR for bugs and new options; see also [CONTRIBUTING.md](CONTRIBUTING.md).

A few ground rules to keep the docs in sync:

- **Menu labels** in the README menu-map tables must keep the same text as the `OPTION_*` definitions in `manager.sh` (icons are swapped via the `ICONS` setting).
- **Icons:** new emoji → pick a Nerd Fonts v3 glyph, verify its codepoint against a patched font (all glyphs must exist in `fonts/`), and add it to both branches of `init_icons()` in `manager.sh`. Bash escapes: `$'\uXXXX'` accepts **4** hex digits only; use `$'\U000XXXXX'` (8 digits, zero-padded) for codepoints above U+FFFF, e.g. `md-hand_wave` is `$'\U000F1821'`.
- **Bumping the version** means updating every place the name appears: the badge, the menu snapshot, the installer banner (`install.sh`), the `VERSION` string in `manager.sh`, and the two README banner blocks. The banner art itself carries no version (the status strip prints it), so regenerate it only when the wordmark changes:
  ```bash
  art=$(figlet -f slant "ETPM" | sed -e :a -e '/^[[:space:]]*$/{$d;N;ba' -e '}')
  b64=$(printf '%s' "$art" | gzip -9 | base64 -w0)
  # then replace BANNER_B64="..." in manager.sh with $b64
  ```
- Test locally by running `bash manager.sh` in a bare Termux; `fzf` is optional and the script degrades to numbered lists.
- Run `make lint` (`bash -n` + shellcheck) after every edit; it takes seconds.
- Run the full suite only at the end of a cross-cutting change: `bash tests/run-tests.sh` (fakebin stubs for `apt`/`dpkg`/`fzf` + 213 scenario tests, ~2.5–3 min with the parallel pool; tune with `ETPM_TEST_JOBS`). It has no per-test filter, so don't use it as a routine check.

### 🛠 Make targets (developers)

Termux needs `pkg install make shellcheck` once. From the repo root:

| Command | What it does |
|---------|--------------|
| `make` / `make help` | list targets |
| `make run` | launch the app (`NO_FZF=1 make run` for text mode) |
| `make test` | full 213-test suite (~2.5–3 min, parallel worker pool, fakebin with no real apt); **run it at the end, not per edit** |
| `make lint` | `bash -n` + `shellcheck --severity=style` on every shell script |
| `make check` | lint + test |
| `make install` | run `install.sh` → `$PREFIX/bin/pkg-manager` |
| `make uninstall` | remove `$PREFIX/bin/pkg-manager` |
| `make clean` | delete `tests/tmp/` artifacts |

## 📜 License

Distributed under the [MIT License](LICENSE).

---

<div align="center">

```
    ________________  __  ___
   / ____/_  __/ __ \/  |/  /
  / __/   / / / /_/ / /|_/ /
 / /___  / / / ____/ /  / /
/_____/ /_/ /_/   /_/  /_/
```

**Easy Termux Package Manager** · v7.0.0 · MIT

Bugs and ideas go to the [issue tracker](https://github.com/Mark44928/Easy-Termux-Package-Manager/issues).

[![License: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE)
[![PRs welcome](https://img.shields.io/badge/PRs-welcome-brightgreen)](https://github.com/Mark44928/Easy-Termux-Package-Manager/pulls)

</div>

## 🛠 More from Mark44928

Tiny tools from the same family:

- [Pythonator](https://github.com/Mark44928/Pythonator): Python rewrite of Plusalator, stdlib-only, `--eval`/`--json`
- [Solvamath](https://github.com/Mark44928/Solvamath): terminal math puzzle game, seven puzzle types, daily seed, achievements
- [Bluney](https://github.com/Mark44928/Bluney): blue-injected theme family, dark + light, single palette.json
- [Fluffless Prompt](https://github.com/Mark44928/FlufflessPrompt): quiet Oh My Zsh theme, Git state, exit codes, clock
- [Weatui](https://github.com/Mark44928/Weatui): Open-Meteo weather TUI, saved cities, forecasts, no API key
- [Yellen](https://github.com/Mark44928/Yellen): golden-yellow theme family, dark + light, single palette.json
- [Mark44928](https://github.com/Mark44928): profile and project index
- [plusafetch](https://github.com/Mark44928/plusafetch): C++23 fetch for Termux, ~23 ms, zero subprocesses on the default path
- [Plusalator](https://github.com/Mark44928/Plusalator): C++17 calculator REPL, Qalculate-flavored, ghost autosuggest, 19 themes
- [GrubBlastersHTML](https://github.com/Mark44928/GrubBlastersHTML): turn-based artillery in one HTML file, 73 weapons, fully destructible terrain
- [SnakTUI](https://github.com/Mark44928/SnakTUI): Snake game for the terminal, Textual + Python
- [NoNameOS](https://github.com/Mark44928/NoNameOS): OS simulation in a single C++17 file, virtual FS, real shell
- [Greenit](https://github.com/Mark44928/Greenit): green-injected theme family, dark + light, single palette.json
- [CalculaHTML](https://github.com/Mark44928/CalculaHTML): static HTML calculator, 16 themes + System mode, zero deps
- [android12-fastfetch](https://github.com/Mark44928/android12-fastfetch): fastfetch config for Android 12 + native X11 Termux desktops
- [debloat-android-tv](https://github.com/Mark44928/debloat-android-tv): ADB debloat for rooted Android 9+ TV sticks & boxes
- [Android9-audios](https://github.com/Mark44928/Android9-audios): 217 stock Android 9 system sounds + per-file SHA-256

---

<div align="center">
<img width="100%" src="https://api.star-history.com/svg?repos=Mark44928/Easy-Termux-Package-Manager&amp;type=Date" alt="Star history" />
</div>

---

**More projects:** [Mark44928's hub](https://mark44928.github.io/Mark44928/), a family of mostly small tools for Termux, Linux and the terminal; a few TUIs lean on Textual or FTXUI.
