#!/data/data/com.termux/files/usr/bin/env bash
cd "$(dirname "$0")" || exit 1
MANAGER="$PWD/../manager.sh"
REAL_PREFIX="${TERMUX__PREFIX:-$PREFIX}"
export MANAGER
export PATH="$PWD/fakebin:$PATH"
# Disable the optional fzf picker so tests stay hermetic on hosts that have
# fzf installed (otherwise do_install/do_uninstall ask an extra prompt).
export NO_FZF=1
export ICONS=emoji
export TERM="${TERM:-dumb}"

# Worker mode: execute one queued test in its own process. Re-executed by the
# parallel pool below (`run-tests.sh --worker <jobdir>`).
if [ "${1:-}" = "--worker" ]; then
    JOB="$2"
    WORKER_T0=$SECONDS
    # shellcheck disable=SC1090
    . "$JOB/env"
    name=$(cat "$JOB/name"); marker=$(cat "$JOB/marker"); mgr=$(cat "$JOB/mgr")
    filechk=$(cat "$JOB/filechk"); mode=$(cat "$JOB/mode")
    home="$PWD/tmp/$name"
    rm -rf "$home"
    mkdir -p "$home/var/cache/apt/archives"
    touch "$home/var/cache/apt/archives/python3_3.12_arm64.deb"
    if [ -d "$PWD/seeds/$name" ]; then
        cp -R "$PWD/seeds/$name/." "$home/"
    fi
    export HOME="$home" PREFIX="$home" MGR="$mgr"
    log="$home/run.log"
    if [ "$mode" = "cli" ]; then
        cargs=$(cat "$JOB/fzfqueue")
        # shellcheck disable=SC2086
        timeout 30 bash "$MANAGER" $cargs < /dev/null > "$log" 2>&1; rc=$?
        if [ "$rc" -ne 0 ]; then
            printf 'FAIL:%s:exit=%s\n' "$name" "$rc" > "$JOB/result"; exit 0
        fi
        if grep -Fq "$marker" "$log"; then
            printf 'PASS\n' > "$JOB/result"
        else
            printf 'FAIL:%s\n' "$name" > "$JOB/result"
        fi
        printf '%s' "$((SECONDS - WORKER_T0))" > "$JOB/secs"
        exit 0
    elif [ "$mode" = "fzf" ]; then
        cp "$JOB/fzfqueue" "$home/fzfqueue"
        env -u NO_FZF FZF_QUEUE="$home/fzfqueue" FZF_CALL_LOG="$home/fzf-calls" \
            timeout 30 bash "$MANAGER" < "$JOB/feed" > "$log" 2>&1; rc=$?
        if [ "$rc" -eq 124 ] || { [ "$rc" -ne 0 ] && [ "$rc" -ne 1 ]; }; then
            printf 'FAIL:%s:exit=%s\n' "$name" "$rc" > "$JOB/result"; exit 0
        fi
    else
        timeout 30 bash "$MANAGER" < "$JOB/feed" > "$log" 2>&1; rc=$?
        if [ "$rc" -eq 124 ]; then
            printf 'FAIL:%s:timeout\n' "$name" > "$JOB/result"; exit 0
        fi
        if [ "$rc" -ne 0 ] && [ "$rc" -ne 1 ]; then
            printf 'FAIL:%s:exit=%s\n' "$name" "$rc" > "$JOB/result"; exit 0
        fi
    fi
    ok=1
    [ -n "$marker" ] && ! grep -Fq "$marker" "$log" && ok=0
    grep -q "command not found" "$log" && ok=0
    grep -qE "^manager\.sh: line [0-9]+:|bash: " "$log" && ok=0
    if [ "$ok" != "1" ]; then
        printf 'FAIL:%s\n' "$name" > "$JOB/result"; exit 0
    fi
    if [ -n "$filechk" ]; then
        fglob="${filechk%%|*}"; frest="${filechk#*|}"
        fpos="${frest%%|*}"; fneg="${frest#*|}"
        if [ -n "$fglob" ] && ! compgen -G "$home/$fglob" >/dev/null 2>&1; then
            printf 'FAIL:%s:file\n' "$name" > "$JOB/result"; exit 0
        fi
        if [ -n "$fpos" ] && ! grep -qE "$fpos" "$log"; then
            printf 'FAIL:%s:pos\n' "$name" > "$JOB/result"; exit 0
        fi
        if [ -n "$fneg" ] && grep -qE "$fneg" "$log"; then
            printf 'FAIL:%s:neg\n' "$name" > "$JOB/result"; exit 0
        fi
    fi
    printf 'PASS\n' > "$JOB/result"
    printf '%s' "$((SECONDS - WORKER_T0))" > "$JOB/secs"
    exit 0
fi

TOTAL=0 PASS=0 FAIL=0
FAILED=()

# ---- parallel test queue -------------------------------------------------
# Helper tests (T/P/F) are queued here and run at the end in a bounded worker
# pool (ETPM_TEST_JOBS, default 6). Inline scenario blocks in this file still
# run sequentially. Each job gets its own home under tmp/<name>, its own feed
# file and an environment snapshot (so FAKE_* toggles exported right before a
# test still apply when the job runs later).
# RAM-safe on Termux: each worker spawns several bash processes, so 16+
# workers triggers Android's OOM killer on a phone. 4 is the default; override
# with ETPM_TEST_JOBS for a beefier machine (hard cap 8).
TEST_JOBS="${ETPM_TEST_JOBS:-4}"
[ "$TEST_JOBS" -gt 8 ] 2>/dev/null && TEST_JOBS=8
QUEUE_DIR="$PWD/tmp/.queue"
RUNNER="$PWD/run-tests.sh"
rm -rf "$QUEUE_DIR"
mkdir -p "$QUEUE_DIR/jobs"
JOB_SEQ=0

enqueue() {
    local mode="$1" name="$2" feed="$3" marker="$4" mgr="$5" filechk="$6"
    shift 6
    TOTAL=$((TOTAL + 1))
    JOB_SEQ=$((JOB_SEQ + 1))
    local job="$QUEUE_DIR/jobs/$JOB_SEQ-$name"
    mkdir -p "$job"
    cat "$feed" > "$job/feed" 2>/dev/null || : > "$job/feed"
    printf '%s' "$name" > "$job/name"
    printf '%s' "$marker" > "$job/marker"
    printf '%s' "$mgr" > "$job/mgr"
    printf '%s' "$filechk" > "$job/filechk"
    printf '%s' "$mode" > "$job/mode"
    : > "$job/fzfqueue"
    local a
    for a in "$@"; do printf '%s\n' "$a" >> "$job/fzfqueue"; done
    export -p > "$job/env" 2>/dev/null || true
    printf '%s\n' "$job" >> "$QUEUE_DIR/list"
}

run()  { enqueue text "$1" "$2" "$3" "${4:-apt}" "${5:-}"; }
T()    { run "$1" "$2" "$3" apt "$4"; }
P()    { run "$1" "$2" "$3" pkg "$4"; }
# F() — text-mode run with the fake fzf answering from a queue. Remaining args
# become fzf answers, ONE QUEUE LINE each, popped in order; an empty queue
# aborts (like ESC) so the typed/numeric fallbacks kick in.
F() {
    local name="$1" feed="$2" marker="$3"; shift 3
    enqueue fzf "$name" "$feed" "$marker" apt "" "$@"
}

# --- regression (text/apt) ---
T install_ok       <(printf '1\npython3\n')            "python3 installed!"
T quickkey_install <(printf 'i\npython3\n')            "python3 installed!"
T quickkey_whatsnew <(printf '?\n')                    "What's new"
T no_apt_nag       <(printf '1\npython3\n')            "python3 installed!" "|python3 installed!|stable CLI"
T uninstall_ok     <(printf '3\npython3\ny\n')         "python3 removed!"
T list_ok          <(printf '4\n')                     "python3"
T reinstall_ok     <(printf '5\npython3\ny\n')         "python3 reinstalled!"
T upgrade_all      <(printf '6\na\ny\ny\n')            "Cache cleaned!"
T upgrade_some     <(printf '6\npython3\ny\ny\n')      "Cache cleaned!"
FAKE_UPGRADABLE=empty
export FAKE_UPGRADABLE
T upgrade_none     <(printf '6\n')                     "All packages are up to date!"
unset FAKE_UPGRADABLE
T clean_ok         <(printf '7\ny\n')                  "Cache cleaned!"
T info_ok          <(printf '8\npython3\n')            "Version: 3.12"
T autoremove_ok    <(printf '9\ny\n')                  "System cleaned!"
T depends_ok       <(printf '10\npython3\n')           "Depends: libc"
T rdepends_ok      <(printf '11\npython3\n')           "python-pip"
T size_ok          <(printf '12\npython3\n')           "Download size"
T files_ok         <(printf '13\npython3\n')           "bin/python3"
T owner_ok         <(printf '14\n/usr/bin/python\n')   "python3:"
T hold_ok          <(printf '15\n1\npython3\n')        "now held"
T upgradable_ok    <(printf '18\n')                    "python3/stable 3.12 arm64"
T backup_ok        <(printf '19\n')                    "Backed up" "pkg-backup-*.txt|"
T export_txt       <(printf '21\n1\n\n')               "Exported 2 packages" "pkg-export.txt|"
T settings_show    <(printf '58\n6\n')                 "No config yet"
T settings_icons   <(printf '58\n3\n')                 "Settings saved"
T history_ok       <(printf '1\npython3\n\n24\n1\n')   "install python3"

# --- invalid package errors ---
T install_bad      <(printf '1\ninvalidpkg\n')         "Package not found"
T info_bad         <(printf '8\ninvalidpkg\n')         "Package not found"
T install_nospace  <(printf '1\nnospace\n')            "Not enough disk space"
T install_held     <(printf '1\nheldpkg\n')            "held back"
T install_conflict <(printf '1\nconfpkg\n')            "File conflict"
T rdepends_bad     <(printf '11\ninvalidpkg\n')        "No reverse dependencies found"
T size_bad         <(printf '12\ninvalidpkg\n')        "Package not in cache"

# --- v2.0 expansion #2 (text/apt) ---
T stats_disk       <(printf '26\n2\n')                 "Disk usage by directory"
T stats_files      <(printf '26\n3\n')                 "Largest files"
T inspect_ok       <(printf '31\npython3\n')           "Inspecting python3"
T maint_ok         <(printf '32\nn\nn\nn\nn\nn\n')     "can be upgraded"
FAKE_UPGRADABLE=empty
export FAKE_UPGRADABLE
T maint_clean      <(printf '32\nn\n')                 "System looks healthy!"
T maint_update     <(printf '32\ny\nn\nn\nn\nn\n')     "Hit:1 https"
unset FAKE_UPGRADABLE
T groups_show      <(printf '33\n1\n')                 "git tools"
T groups_install   <(printf '33\n2\n1\ny\n')           "Installing group"
T group_create     <(printf '33\n4\nmytools\ncurl wget\n') "created" ".pkg-manager-groups|"
T bulk_pick_rm     <(printf '29\n3\n1 2\ny\n')         "packages remove complete"
T bulk_pick_up     <(printf '29\n4\n1\ny\n')           "✓ python3"
T fav_pin          <(printf '30\n5\n')                 "Favorites pinned"
T pin_installed    <(printf '59\ny\n')                 "Installing python3"
T log_errors       <(printf '1\ninvalidpkg\n\n24\n2\n') "FAIL: install invalidpkg" ".pkg-manager.log|FAIL: install invalidpkg|"
T undo_remove      <(printf '3\npython3\ny\n\n24\n5\ny\n') "Undo complete!"
T quiet_mode       <(printf '3\npython3\n')             "python3 removed!"
T lock_mode        <(printf '3\npython3\n')             "Canceled."
T group_delete     <(printf '33\n5\n1\ny\n\n33\n5\n')    "No custom groups to delete" ".pkg-manager-groups|"
T undo_pick        <(printf '29\n3\n1 2\ny\n\n24\n5\ny\n') "Undo complete!" "||Setting up picked"
T history_installs <(printf '1\npython3\n\n24\n3\n')    "Install / remove actions:" "||Action history"
T fav_remove_last  <(printf '30\n2\n1\n\n30\n3\n')      "No favorites yet — add some first!"

# --- v2.0 new features (text/apt) ---
T simulate_install <(printf '25\n1\npython3\n')        "Simulated install: python3"
T simulate_remove  <(printf '25\n2\npython3\n')        "Simulated remove: python3"
T simulate_upgrade <(printf '25\n3\n')                 "Simulated upgrade"
T stats_ok         <(printf '26\n1\n')                "Total installed size: 3.0 MiB"
T cache_clean      <(printf '27\n1\ny\n')              "Cache cleaned!"
T cache_autoclean  <(printf '27\n2\ny\n')              "Outdated packages cleaned!"
T cache_show       <(printf '27\n3\n')                 "python3_3.12_arm64.deb"
T deptree_ok       <(printf '28\n1\npython3\n')        "termux-exec"
T orphans_none     <(printf '28\n2\n')                 "No orphaned packages found!"
FAKE_ORPHANS=1
export FAKE_ORPHANS
T orphans_found    <(printf '28\n2\ny\n')              "Orphans removed!"
unset FAKE_ORPHANS
T bulk_install     <(printf '29\n1\npython3 git\ny\n') "Installing 2 packages"
T bulk_remove      <(printf '29\n2\npython3 git\ny\n') "Removing 2 packages"
T fav_add          <(printf '30\n1\npython3\n')        "added to favorites" ".pkg-manager-favs|"
T fav_show         <(printf '30\n3\n')                 "1 favorite"
T fav_dup          <(printf '30\n1\npython3\n')        "already a favorite"
T fav_remove       <(printf '30\n2\n1\n')              "removed from favorites"
T fav_install_all  <(printf '30\n4\ny\n')              "Favorites installed!"

# --- partial / multi-package failures ---
T bulk_partial     <(printf '29\n1\npython3 invalidpkg\ny\n') "1 of 2 succeeded, 1 failed" "||✓ invalidpkg"
T bulk_allfail     <(printf '29\n1\ninvalidpkg\ny\n')     "invalidpkg — Package not found"
T upgrade_partial  <(printf '6\npython3 invalidpkg\ny\ny\n') "1 of 2 succeeded, 1 failed"
T fav_one_fail     <(printf '30\n6\n1\ny\n')              "Package not found"

# --- audit fixes: option injection (M4), upgradable failure (M2), error log (M3) ---
T inject_flag      <(printf '1\n-f\n')                     "Invalid package name"
T inject_double    <(printf '1\n--force\n')                 "Invalid package name"
FAKE_UPGRAD_FAIL=1
export FAKE_UPGRAD_FAIL
T upgr_failure     <(printf '32\n')                         "Could not read the upgradable list"
unset FAKE_UPGRAD_FAIL
T bulk_err_logged  <(printf '29\n1\ninvalidpkg\ny\n\n24\n2\n') "FAIL: install invalidpkg" ".pkg-manager.log|FAIL: install invalidpkg|"
T undo_last_remove_dead <(printf '3\npython3\ny\n')          "python3 removed!" "||remove multiple"
T owner_dash       <(printf '14\n-etc/passwd\n')             "Invalid file path"

# --- coverage gaps: purge / restore / export-json / owner / doctor / favs unpin / history clear ---
T purge_ok         <(printf '16\npython3\ny\n')              "python3 purged!"
T restore_ok       <(printf '20\n%s/tmp/restore_ok/restore.txt\ny\n' "$PWD") "Restore complete!"
T owner_ok2        <(printf '14\n/usr/bin/python\n')         "python3"
T doctor_ok        <(printf '23\ny\n')                       "All helper tools present!"
T export_json      <(printf '21\n2\n\n')                     "Exported 2 packages" "pkg-export.json|"
T fav_unpin        <(printf '30\n5\n\n30\n5\n')              "Favorites removed from the main menu"
T history_clear    <(printf '1\npython3\n\n24\n6\ny\n') "History cleared" ".pkg-manager.log|"
T import_ok        <(printf '22\n%s/tmp/import_ok/pkg-list.txt\ny\n' "$PWD") "Import complete!"
T group_remove     <(printf '33\n3\n1\ny\n')                 "Removing group"
T fixbroken_ok     <(printf '17\ny\n')                       "Dependency problems fixed!"
T unhold_ok        <(printf '15\n2\npython3\n')              "no longer held"
T hold_show        <(printf '15\n3\n')                       "Held packages:"
T stats_cache      <(printf '26\n4\n')                       "Cache breakdown"
T settings_theme   <(printf '58\n3\n3\n')                    "Settings saved"

# --- pkg mode ---
P pkg_list         <(printf '4\n')                     "python3"
P pkg_upgrade      <(printf '6\na\ny\ny\n')            "Cache cleaned!"
P pkg_backup       <(printf '19\n')                    "Backed up" "pkg-backup-*.txt|"

# --- v3.0 new features (text/apt) ---
T localdeb_ok      <(printf '34\n%s/tmp/localdeb_ok/var/cache/apt/archives/python3_3.12_arm64.deb\ny\n' "$PWD") "Installed"
T downgrade_ok     <(printf '35\npython3\n1\ny\n') "downgraded"

# --- downgrade policy fallback (madison empty): must pick a version from the
# version table, never the priority column ("500"/"100") ---
FAKE_MADISON_EMPTY=1
export FAKE_MADISON_EMPTY
TOTAL=$((TOTAL + 1))
home="$PWD/tmp/downgrade_policy"
rm -rf "$home"; mkdir -p "$home/var/cache/apt/archives"
touch "$home/var/cache/apt/archives/python3_3.12_arm64.deb"
export HOME="$home" PREFIX="$home" MGR=apt
out=$(printf '35\npython3\n1\ny\n' | timeout 30 bash "$MANAGER" 2>&1); rc=$?
if [ "$rc" -eq 124 ] || { [ "$rc" -ne 0 ] && [ "$rc" -ne 1 ]; }; then
    FAIL=$((FAIL+1)); FAILED+=("downgrade_policy:exit=$rc")
elif printf '%s\n' "$out" | grep -Fq "downgraded to 3.12"; then
    PASS=$((PASS+1))
else
    FAIL=$((FAIL+1)); FAILED+=("downgrade_policy:$out")
fi
unset FAKE_MADISON_EMPTY
T dlonly_ok        <(printf '36\npython3\ny\n') "Downloaded"
T holdver_show     <(printf '37\n3\n') "Held packages"
T filesearch_ok    <(printf '38\nbin/python\n') "python3:"
T changelog_ok     <(printf '39\npython3\n') "Changelog"
T why_ok           <(printf '40\npython3\n') "Why is"
T notes_add        <(printf '41\n1\npython3\nmy note for 3.0\n\n41\n3\n') "Note added"
T snapshot_create  <(printf '42\n1\n\n42\n2\n') "Snapshot created"
T palette_choose   <(printf '43\n\n1\npython3\n') "Installing python3"

# --- v4.0 new themes (text/apt) ---
T theme_nord       <(printf '58\n2\n1\n5\n\n58\n6\n')        "Settings saved" ".pkg-manager.conf|THEME=nord|"
T theme_teal       <(printf '58\n2\n1\n7\n\n58\n6\n')        "Settings saved" ".pkg-manager.conf|THEME=teal|"
T theme_invalid    <(printf '58\n2\n1\n1\n\n58\n6\n')        "Settings saved" ".pkg-manager.conf|THEME=green|"

# --- v4.0 package watchlist (text/apt) ---
T watch_add        <(printf '44\n1\npython3\n')            "added to the watchlist" ".pkg-manager-watch|"
T watch_dup        <(printf '44\n1\npython3\n')            "already on the watchlist"
T watch_show       <(printf '44\n3\n')                     "Watchlist is empty."
T watch_list       <(printf '44\n3\n')                     "Watchlist (/"
T watch_check      <(printf '44\n4\n')                     "up to date (3.12)"
T watch_missing    <(printf '44\n4\n')                     "no longer available in the repositories"
T watch_rm         <(printf '44\n2\n1\n')                  "removed from the watchlist"

# --- v4.0 mirror speed test (text/apt) ---
T mirror_fastest   <(printf '45\n')                        "already the fastest"
T mirror_switch    <(printf '45\ny\n\n')                   "Mirror switched" "etc/apt/sources.list|packages.termux.dev|"
FAKE_CURL_FAIL=1
export FAKE_CURL_FAIL
T mirror_fail      <(printf '45\n')                        "No mirror responded"
unset FAKE_CURL_FAIL

# --- v4.0 system audit (text/apt) ---
T audit_ok         <(printf '46\n')                        "Health score"
T audit_report     <(printf '46\n')                        "Audit report"

# --- v4.0 mark manual / auto (text/apt) ---
T mark_manual      <(printf '47\n1\npython3\n')            "marked as manual"
T mark_auto        <(printf '47\n2\ngit\n')                "marked as auto"
T mark_show_manual <(printf '47\n3\n')                     "Manually installed packages"
T mark_show_auto   <(printf '47\n4\n')                     "Automatically installed packages"
T mark_satisfies   <(printf '47\n5\npython3\n')            "matching/providing"

# --- v4.0 recycle bin (text/apt) ---
T recycle_empty    <(printf '48\n')                        "recycle bin is empty"
T recycle_archive  <(printf '3\npython3\ny\n')              "archived to the recycle bin" "pkg-trash/*.deb|"
T recycle_restore  <(printf '48\n1\npython3_3.12_arm64.deb\ny\n') "Restored python3_3.12_arm64.deb"
T recycle_restore_traversal <(printf '48\n1\n../../evil.deb\n') "bare .deb filename or an absolute path"
T recycle_all      <(printf '48\n2\ny\n')                  "Recycle bin fully restored!"
T recycle_show     <(printf '48\n3\n')                     "Recycle bin contents"
T recycle_trash    <(printf '48\n4\ny\n')                  "Recycle bin emptied."

# --- v4.0 history charts (text/apt) ---
T history_charts   <(printf '1\npython3\n\n24\n4\n')       "Charts & statistics"
T charts_bars      <(printf '1\npython3\n\n24\n4\n')       "Actions per day (last 14 days"

# --- v4.0 self-update (text/apt, decline + failure paths) ---
T selfupdate_cancel <(printf '54\nn\n')                    "Update canceled"
FAKE_CURL_FAIL=1
export FAKE_CURL_FAIL
T selfupdate_fail  <(printf '54\n')                        "Could not download the latest version"
unset FAKE_CURL_FAIL
FAKE_BAD_SHA=1
export FAKE_BAD_SHA
T selfupdate_badsha <(printf '54\ny\n')                    "SHA-256 mismatch — refusing to install"
unset FAKE_BAD_SHA

# --- v4.0 ---

# --- v5.0 real terminal themes ---
T theme_dracula    <(printf '58\n2\n1\n9\n\n58\n6\n')         "Settings saved" ".pkg-manager.conf|THEME=dracula|"
T theme_rosepine   <(printf '58\n2\n1\n16\n\n58\n6\n')        "Settings saved" ".pkg-manager.conf|THEME=rosepine|"
T termux_theme_legacy <(printf '58\n2\n3\n')                  "no full ANSI table" "||"
export THEME=dracula
T termux_theme_apply <(printf '58\n2\n3\n')                   "colors.properties" ".termux/colors.properties|(theme: dracula)|"
unset THEME
T theme_preview    <(printf '58\n2\n2\n')                     "Theme preview" "|dracula|"

# --- v5.0 new main-menu features ---
T essentials_core  <(printf '55\n1\ny\n')                  "packages install complete"
T essentials_all   <(printf '55\n7\ny\n')                  "packages install complete"
T sysinfo_ok       <(printf '56\n')                        "System & network info"
T whatsnew_ok      <(printf '57\n')                        "What's new"

# --- v5.0 fzf integration: fake fzf answers from FZF_QUEUE (one line per arg,
# first arg = main-menu pick since text fzf menus answer before the numbered
# prompt); empty queue = ESC/abort → typed/numeric fallback.
F fzf_install_pick    <(printf 'y\n\n0\n')                 "✓ git"    "📦 Install a package" "git"
F fzf_install_multi   <(printf 'y\n\n0\n')                 "packages install complete"    "📦 Install a package" "MULTI:git figlet"
# ESC in the package picker cancels back to the main menu (no typed-name prompt)
F fzf_install_cancel <(printf '\n0\n')                 "Canceled" "📦 Install a package"
F fzf_uninstall_pick  <(printf 'y\n\n0\n')                 "✓ python3" "🗑️ Uninstall a package" "python3"
F fzf_menu_pick       <(printf 'y\n\n0\n')                "✓ python3" "📦 Install a package" "python3"
F fzf_palette_pick    <(printf 'y\n\n0\n')                "✓ python3" "🪄 Command palette" "📦 Install a package" "python3"
# --- fzf owns the submenus too (FZF_FIRST=1 default) ---
# settings has ONE theme row now (it opens the hub): settings → hub → pick
F fzf_settings_submenu <(printf '\n\n0\n')         "Theme set to dracula" "⚙️ Settings" "🎨  Themes & terminal colors: green" "Pick a theme" "dracula (truecolor)"
F fzf_theme_hub_fzf    <(printf '\n\n0\n')         "Theme preview" "⚙️ Settings" "🎨  Themes & terminal colors: green" "Preview all themes"

# --- structural guard: a shadowed OPTION_* var once rendered two identical
# menu rows and left do_depgraph() unreachable — never again. ---
TOTAL=$((TOTAL+1))
home="$PWD/tmp/menu_unique"
rm -rf "$home"; mkdir -p "$home/var/cache/apt/archives"
touch "$home/var/cache/apt/archives/python3_3.12_arm64.deb"
export HOME="$home" PREFIX="$home" MGR=apt
timeout 30 bash "$MANAGER" < /dev/null > "$home/run.log" 2>&1
# The row style may change ("[1]  label" or " 1) label"), so the extraction
# accepts both — what matters is that the main menu prints every option and
# the Exit row exactly once, with no duplicates.
labels=$(sed 's/\x1b\[[0-9;]*m//g' "$home/run.log" | sed -n 's/^\[[0-9]\{1,\}\]  //p; s/^ *[0-9]\{1,\}) //p')
mcount=$(printf '%s\n' "$labels" | grep -c .)
mdups=$(printf '%s\n' "$labels" | sort | uniq -d)
# 58 numbered options + the [0] Exit row = 59 unique rows.
if [ "$mcount" -eq 59 ] && [ -z "$mdups" ]; then
    PASS=$((PASS+1))
else
    FAIL=$((FAIL+1)); FAILED+=("menu_unique:count=$mcount,dups=${mdups//$'\n'/,}")
fi

# --- v5.0 restored dispatch: 50 = colored dependency graph, 52 = snapshot/diff hub ---
T depgraph_ok     <(printf '51\npython3\n')            "DEPENDENCY TREE: python3"
T snapshot_diff   <(printf '53\n')                     "Create snapshot"

# --- v5.3.1: snapshot restore path guard ---
TOTAL=$((TOTAL+1))
home="$PWD/tmp/snapshot_unsafe"
rm -rf "$home"; mkdir -p "$home/seed"
printf 'x' > "$home/seed/evil.txt"
(
    cd "$home/seed" || exit 1
    tar --absolute-names -czf "$home/evil.tar.gz" "$home/seed/evil.txt"
)
EVIL="$home/evil.tar.gz"
export HOME="$home" PREFIX="$home" MGR=apt
out=$(printf '53\n4\n%s\ny\n' "$EVIL" | timeout 30 bash "$MANAGER" 2>&1)
if printf '%s\n' "$out" | grep -q "unsafe paths"; then
    PASS=$((PASS+1))
else
    FAIL=$((FAIL+1)); FAILED+=("snapshot_unsafe")
fi
unset HOME PREFIX MGR

# --- v5.4: repository search (menu row 2) + pre-install info brief ---
# do_search text branch: term → numbered results → pick → pkg_brief → confirm.
T search_ok          <(printf '2\nfiglet\n1\ny\n')              "figlet installed!"
# The brief must show the state line (installed vs candidate) before the
# confirm — and answering "n" must cancel without touching apt.
T search_brief       <(printf '2\nfiglet\n1\nn\n')              "Canceled."   "|not installed.*candidate 3\.12|"
T search_desc        <(printf '2\nfiglet\n1\nn\n')              "download size"   "|fake package for the test suite|"
# Results that are already installed get a visible marker (git is in the
# fake dpkg installed set); the picker still lets you proceed.
T search_installed   <(printf '2\ngit\n1\nn\n')                 "· installed"
T search_no_match    <(printf '2\nzzzz\n')                      "No packages match"
T search_bad_term    <(printf '2\n-x\n')                        "Invalid search term"
T search_back_row    <(printf '2\nfiglet\n2\n')                 "Canceled."
T search_app_exit    <(printf '2\nfiglet\n3\n')                 "Catch ya later"
# fzf branch: the queue answers the main menu, then the search picker; the
# typed term/confirm come from stdin like every other fzf flow.
F fzf_search_install <(printf 'figlet\ny\n')                    "figlet installed!" "🔎 Search packages" "figlet|【 】 figlet - display large characters made of ordinary screen characters"
F fzf_search_esc     <(printf 'figlet\n')                       "Canceled"          "🔎 Search packages"
# pkg backend: search/brief go through apt-cache, the install through pkg.
P pkg_search         <(printf '2\nfiglet\n1\ny\n')              "figlet installed!"

# --- CLI mode (parsed before the interactive loop; was completely untested) ---
# shellcheck disable=SC2086  # $args is deliberately word-split
cli() {
    local name="$1" args="$2" marker="$3"
    enqueue cli "$name" /dev/null "$marker" apt "" "$args"
}
cli cli_help        "--help"                "Usage:"
cli cli_version     "--version"             "pkg-manager v7.0.0"
cli cli_list_themes "--list-themes"         "Theme preview"
cli cli_theme       "--theme dracula"       "Theme set to dracula"
cli cli_export      "--export-theme rosepine" "colors.properties (theme: rosepine)"
cli cli_why         "--why python3"         "Why is python3 installed?"
cli cli_info        "--info python3"        "Package: python3"
cli cli_files       "--files python3"       "/data/data/com.termux/files/usr/bin/python3"
cli cli_largest     "--largest 2"           "Largest installed packages"
cli cli_triage      "--triage"              "Package triage"
cli cli_search      "--search figlet"       "figlet - display large characters"

# --- v5.4: CLI --search failure paths (rc 1 / rc 2 — cli() only accepts
# rc 0, so these get hand-rolled checks) ---
TOTAL=$((TOTAL + 1))
home="$PWD/tmp/cli_search_none"
rm -rf "$home"; mkdir -p "$home/var/cache/apt/archives"
touch "$home/var/cache/apt/archives/python3_3.12_arm64.deb"
export HOME="$home" PREFIX="$home" MGR=apt
out=$(timeout 30 bash "$MANAGER" --search zzzznomatch 2>&1); rc=$?
if [ "$rc" -eq 1 ] && printf '%s\n' "$out" | grep -Fq "No packages match"; then
    PASS=$((PASS + 1))
else
    FAIL=$((FAIL + 1)); FAILED+=("cli_search_none:rc=$rc")
fi
TOTAL=$((TOTAL + 1))
out=$(timeout 30 bash "$MANAGER" --search 2>&1); rc=$?
if [ "$rc" -eq 2 ] && printf '%s\n' "$out" | grep -Fq "usage:"; then
    PASS=$((PASS + 1))
else
    FAIL=$((FAIL + 1)); FAILED+=("cli_search_noarg:rc=$rc")
fi
TOTAL=$((TOTAL + 1))
out=$(timeout 30 bash "$MANAGER" --search -x 2>&1); rc=$?
if [ "$rc" -eq 2 ] && printf '%s\n' "$out" | grep -Fq "invalid search term"; then
    PASS=$((PASS + 1))
else
    FAIL=$((FAIL + 1)); FAILED+=("cli_search_badterm:rc=$rc")
fi

TOTAL=$((TOTAL + 1))
home="$PWD/tmp/health_history"
rm -rf "$home"; mkdir -p "$home/var/cache/apt/archives"
touch "$home/var/cache/apt/archives/python3_3.12_arm64.deb"
export HOME="$home" PREFIX="$home" MGR=apt
timeout 30 bash "$MANAGER" --triage >/dev/null 2>&1
timeout 30 bash "$MANAGER" --triage >/dev/null 2>&1
timeout 30 bash "$MANAGER" --health-history 2 < /dev/null > "$home/history.log" 2>&1
rc=$?
if [ "$rc" -eq 0 ] && grep -Fq "Health timeline (last 2 of 2 snapshots)" "$home/history.log" && grep -Fq "Change over window:" "$home/history.log"; then
    PASS=$((PASS + 1))
else
    FAIL=$((FAIL + 1)); FAILED+=("health_history")
fi
TOTAL=$((TOTAL + 1))
dashboard="$home/health-dashboard.html"
printf '2026-01-01T00:00:00+0000\t40\t2\t1\t0\t0\t0\t0\n2026-01-02T00:00:00+0000\t80\t4\t1\t0\t0\t8\t4096\n' > "$home/.pkg-manager-health.tsv"
timeout 30 bash "$MANAGER" --health-dashboard "$dashboard" < /dev/null > "$home/dashboard.log" 2>&1
rc=$?
heights=$(grep -o 'height="[0-9]*"' "$dashboard" 2>/dev/null | sort -u | wc -l)
if [ "$rc" -eq 0 ] && grep -Fq "Package health, at a glance" "$dashboard" && grep -Fq "Reclaimable space" "$dashboard" && [ "$heights" -ge 2 ]; then
    PASS=$((PASS + 1))
else
    FAIL=$((FAIL + 1)); FAILED+=("health_dashboard")
fi
unset HOME PREFIX MGR
cli cli_profiles    "--profiles"            "Available package profiles"
cli cli_profile_apply "--profile-apply dev" "Would install profile dev"

# --- package lock export / restore dry-run ---
TOTAL=$((TOTAL + 1))
home="$PWD/tmp/lock_export"
rm -rf "$home"; mkdir -p "$home/var/cache/apt/archives"
touch "$home/var/cache/apt/archives/python3_3.12_arm64.deb"
export HOME="$home" PREFIX="$home" MGR=apt
lock_file="$home/pkg-lock.txt"
timeout 30 bash "$MANAGER" --lock "$lock_file" < /dev/null > "$home/run.log" 2>&1
rc=$?
if [ "$rc" -eq 0 ] && [ -f "$lock_file" ] && grep -qx 'python3=3.12' "$lock_file" && grep -qx 'git=2.40.0' "$lock_file"; then
    PASS=$((PASS + 1))
else
    FAIL=$((FAIL + 1)); FAILED+=("lock_export")
fi

TOTAL=$((TOTAL + 1))
timeout 30 bash "$MANAGER" --restore-lock "$lock_file" --dry-run < /dev/null > "$home/restore.log" 2>&1
rc=$?
if [ "$rc" -eq 0 ] && grep -Fq "Would install 2 package pins" "$home/restore.log"; then
    PASS=$((PASS + 1))
else
    FAIL=$((FAIL + 1)); FAILED+=("restore_lock_dry_run")
fi
unset HOME PREFIX MGR

# --- v5.1: fzf rewrite regressions ---
# The menu must call fzf exactly ONCE (a duplicated block made ESC reopen it).
TOTAL=$((TOTAL + 1))
home="$PWD/tmp/fzf_once"
rm -rf "$home"; mkdir -p "$home/var/cache/apt/archives"
touch "$home/var/cache/apt/archives/python3_3.12_arm64.deb"
export HOME="$home" PREFIX="$home" MGR=apt
env -u NO_FZF FZF_QUEUE="/dev/null" FZF_CALL_LOG="$home/calls" \
    timeout 30 bash "$MANAGER" < /dev/null > "$home/run.log" 2>&1
n_calls=$(grep -c '^fzf' "$home/calls" 2>/dev/null || echo 0)
if [ "$n_calls" -eq 1 ]; then
    PASS=$((PASS + 1))
else
    FAIL=$((FAIL + 1)); FAILED+=("fzf_once:expected 1 fzf call, got $n_calls")
fi

# --- v5.2: the banner must ride INSIDE the fzf window ---
# Text printed above an fzf window is static: on a terminal resize fzf
# re-anchors its window and the static banner above it is wiped for good
# (fzf cannot repaint it). The banner is therefore the picker's header, so
# fzf redraws it on every resize.
TOTAL=$((TOTAL + 1))
home="$PWD/tmp/fzf_banner_header"
rm -rf "$home"; mkdir -p "$home/var/cache/apt/archives"
touch "$home/var/cache/apt/archives/python3_3.12_arm64.deb"
export HOME="$home" PREFIX="$home" MGR=apt
env -u NO_FZF FZF_QUEUE="/dev/null" FZF_CALL_LOG="$home/calls" \
    timeout 30 bash "$MANAGER" < /dev/null > "$home/run.log" 2>&1
calls_flat=$(tr '\n' ' ' < "$home/calls" 2>/dev/null)
bok=1
case "$calls_flat" in *"--header="*"____"*"pkg-manager v"*) ;; *) bok=0 ;; esac
# and it must NOT also be printed above the picker (that would show it twice)
grep -q '____' "$home/run.log" 2>/dev/null && bok=0
if [ "$bok" -eq 1 ]; then
    PASS=$((PASS + 1))
else
    FAIL=$((FAIL + 1)); FAILED+=("fzf_banner_header")
fi

# Short terminal: the 5-line art is dropped so the picker keeps list rows,
# but the status strip stays in the header (it is what survives a resize).
TOTAL=$((TOTAL + 1))
home="$PWD/tmp/fzf_banner_short"
rm -rf "$home"; mkdir -p "$home/var/cache/apt/archives"
touch "$home/var/cache/apt/archives/python3_3.12_arm64.deb"
export HOME="$home" PREFIX="$home" MGR=apt
env -u NO_FZF FZF_QUEUE="/dev/null" FZF_CALL_LOG="$home/calls" LINES=10 COLUMNS=80 \
    timeout 30 bash "$MANAGER" < /dev/null > "$home/run.log" 2>&1
calls_flat=$(tr '\n' ' ' < "$home/calls" 2>/dev/null)
bok=1
case "$calls_flat" in *"--header="*"pkg-manager v"*) ;; *) bok=0 ;; esac
case "$calls_flat" in *"--header="*"____"*) bok=0 ;; esac
if [ "$bok" -eq 1 ]; then
    PASS=$((PASS + 1))
else
    FAIL=$((FAIL + 1)); FAILED+=("fzf_banner_short")
fi

# ---- v5.2 menu picking: invisible delimiter, detail coverage, ghost, clear ----
# The fzf list shows the bare action label only, so the extra preview columns
# must sit behind an INVISIBLE separator: fzf's --with-nth leaves a delimiter
# marker for hidden fields, and a visible one prints it at the end of every
# row (that is exactly what shipped in 5.2 and looked broken).
TOTAL=$((TOTAL + 1))
home="$PWD/tmp/menu_delim"
rm -rf "$home"; mkdir -p "$home/var/cache/apt/archives"
touch "$home/var/cache/apt/archives/python3_3.12_arm64.deb"
export HOME="$home" PREFIX="$home" MGR=apt
env -u NO_FZF FZF_QUEUE="/dev/null" FZF_CALL_LOG="$home/calls" \
    timeout 30 bash "$MANAGER" < /dev/null > "$home/run.log" 2>&1
args=$(tr '\n' ' ' < "$home/calls" 2>/dev/null)
dok=1
case "$args" in
    *"--with-nth=1"*) ;;
    *) dok=0 ; echo "no with-nth=1 (list must show the label only)" ;;
esac
case "$args" in
    *"--nth=1,2"*) ;;
    *) dok=0 ; echo "no nth=1,2 (search must cover label + description)" ;;
esac
# the separator fzf is told about must be invisible: 0x1f, NOT '|'
case "$args" in
    *'--delimiter=\x1f'*) ;;
    *) dok=0 ; echo "delimiter is not the invisible US char" ;;
esac
case "$args" in
    *'--delimiter=|'*) dok=0 ; echo "delimiter is the visible pipe" ;;
esac
# the preview must carry a FOURTH column (the action detail) — a two-column
# preview would leave the detail line missing.
case "$args" in
    *"--preview="*"{4}"*) ;;
    *) dok=0 ; echo "preview does not use the detail field {4}" ;;
esac
# and a FIFTH column naming the menu group (row 6 · PACKAGES & UPDATES).
case "$args" in
    *"--preview="*"{5}"*) ;;
    *) dok=0 ; echo "preview does not use the menu-group field {5}" ;;
esac
if [ "$dok" -eq 1 ]; then PASS=$((PASS + 1)); else FAIL=$((FAIL + 1)); FAILED+=("menu_delim"); fi

# Every menu row must have a detail line — a missing one leaves a blank line
# in the preview panel, which is the exact regression this guards.
TOTAL=$((TOTAL + 1))
detail_head="$PWD/tmp/detail_head.sh"
mkdir -p "$PWD/tmp"
awk '/^FIRST_LOOP=1$/{exit} {print}' "$MANAGER" > "$detail_head" 2>/dev/null
detail_out=$(HOME="$PWD/tmp/detail_cov" PREFIX="$PWD/tmp/detail_cov" bash -c '
    f="$1"; shift          # our own argument must not reach the CLI-mode case
    source "$f"
    missing=0
    for i in "${MENU_ITEMS[@]}" "$OPTION_EXIT"; do
        d="${MENU_DETAIL[$i]:-}"
        [ -n "$d" ] || { echo "no detail: $i"; missing=1; }
    done
    exit $missing
' bash "$detail_head" 2>&1)
rm -f "$detail_head"
if [ -z "$detail_out" ]; then PASS=$((PASS + 1)); else FAIL=$((FAIL + 1)); FAILED+=("menu_detail_cov:$detail_out"); fi

# The ghost hint is passed only when the installed fzf understands --ghost
# (>= 0.61); an unknown flag makes fzf exit 2 and the app drops to text mode.
TOTAL=$((TOTAL + 1))
ghost_out=$(bash -c 'source <(sed -n "/^have_fzf()/,/^}/p;/^FZF_GHOST_OK=/p;/^fzf_supports_ghost()/,/^}/p" "'"$MANAGER"'")
    fzf() { echo "$1"; }        # pretend an old fzf
    FZF_GHOST_OK=""
    fzf_supports_ghost && echo "old fzf accepted"
    case "0.58" in 0.*) ;; esac
    FZF_GHOST_OK=""
    v=$(fzf --version)
    fzf() { echo "0.74 (devel)"; }
    FZF_GHOST_OK=""
    fzf_supports_ghost || echo "0.74 rejected"
    fzf() { echo ""; }
    FZF_GHOST_OK=""
    fzf_supports_ghost && echo "empty accepted"
    fzf() { echo "1.2.3"; }
    FZF_GHOST_OK=""
    fzf_supports_ghost || echo "1.2.3 rejected"' 2>&1)
# supporting 0.74+ and 1.x, rejecting <0.61 and unreadable versions
if [ -z "$ghost_out" ]; then
    PASS=$((PASS + 1))
else
    FAIL=$((FAIL + 1)); FAILED+=("fzf_supports_ghost:$ghost_out")
fi

# ---- v5.2 install list: rows must FIT the list pane ----
# A row longer than the pane makes fzf scroll the list horizontally, and the
# user then sees a useless middle slice of the description ("·nes for reading
# and writing data files in FITS (Fle…") instead of the package name. The
# display column is capped with fzf_disp_max, so cap it and measure the rows.
TOTAL=$((TOTAL + 1))
home="$PWD/tmp/row_cap"
rm -rf "$home"; mkdir -p "$home/var/cache/apt/archives"
touch "$home/var/cache/apt/archives/python3_3.12_arm64.deb"
cap_out=$(HOME="$home" PREFIX="$home" MGR=apt COLUMNS=100 LINES=24 bash -c '
    source <(sed -n "/^term_size()/,/^}/p;/^fzf_disp_max()/,/^}/p" "'"$MANAGER"'" 2>/dev/null)
    fzf_disp_max' 2>/dev/null)
long_rows=$(printf '%s\n' \
    "cfitsio|a library of C and Fortran subroutines for reading and writing data files in FITS (Flexible Image Transport System) data format" \
    "git|fast, scalable, distributed revision control system" | \
    awk -v cap="$cap_out" '{ d="【 】 " $1 " · " $2; if (length(d) > cap) d=substr(d,1,cap) "…"; print length(d) "\t" d }' | awk -v cap="$cap_out" '$1 > cap {print}')
# every rendered display column must fit inside the cap
if [ -z "$long_rows" ] && [ -n "$cap_out" ]; then
    PASS=$((PASS + 1))
else
    FAIL=$((FAIL + 1)); FAILED+=("row_cap:cap=$cap_out,overflow=${long_rows//$'\n'/,}")
fi

# The checkbox must be the fancy bracket pair, and the cap must track the
# screen: a wider screen keeps a wider list (the preview pane takes ~45% on
# wide/landscape screens, and sits below on narrow ones, so the cap follows
# the LAYOUT — 60 cols and 140 cols are both side panes).
TOTAL=$((TOTAL + 1))
cap_wide=$(HOME="$PWD/tmp/row_cap" MGR=apt COLUMNS=200 LINES=60 bash -c '
    source <(sed -n "/^term_size()/,/^}/p;/^fzf_disp_max()/,/^}/p" "'"$MANAGER"'" 2>/dev/null)
    fzf_disp_max' 2>/dev/null)
cap_narrow=$(HOME="$PWD/tmp/row_cap" MGR=apt COLUMNS=140 LINES=60 bash -c '
    source <(sed -n "/^term_size()/,/^}/p;/^fzf_disp_max()/,/^}/p" "'"$MANAGER"'" 2>/dev/null)
    fzf_disp_max' 2>/dev/null)
cap_floor=$(HOME="$PWD/tmp/row_cap" MGR=apt COLUMNS=30 LINES=24 bash -c '
    source <(sed -n "/^term_size()/,/^}/p;/^fzf_disp_max()/,/^}/p" "'"$MANAGER"'" 2>/dev/null)
    fzf_disp_max' 2>/dev/null)
cok=1
[ "$cap_wide" -gt "$cap_narrow" ] 2>/dev/null || cok=0   # wider screen, wider list
[ "$cap_floor" -ge 24 ] 2>/dev/null || cok=0             # floor holds
grep -q '【 】' "$MANAGER" || cok=0                       # the fancy bracket pair
! grep -qF '[ ] ' "$MANAGER" || cok=0                    # old plain checkbox gone
if [ "$cok" -eq 1 ]; then PASS=$((PASS + 1)); else FAIL=$((FAIL + 1)); FAILED+=("row_cap_adaptive:cap=$cap_wide/$cap_narrow/$cap_floor"); fi

# ---- v5.3: overflowing rows are cut at the right edge, never H-scrolled ----
# fzf's default --ellipsis is the string '··' and a row wider than the list
# pane gets horizontally scrolled so the matched substring plus hscroll-off
# stays visible: the user saw a useless middle slice wrapped in '··'s with
# the row's leading marker scrolled off ('··passphrase2pgp · Generate
# EdDSA...··'). --no-hscroll anchors every row at its start and cuts the
# tail instead (the same pattern the pkgs tool uses), and --ellipsis='…'
# makes a cut read as normal truncation. Both flags come from fzf_select,
# the one chokepoint every picker passes through.
TOTAL=$((TOTAL + 1))
home="$PWD/tmp/no_hscroll"
rm -rf "$home"; mkdir -p "$home/var/cache/apt/archives"
touch "$home/var/cache/apt/archives/python3_3.12_arm64.deb"
: > "$home/fzfqueue"
export HOME="$home" PREFIX="$home" MGR=apt
env -u NO_FZF FZF_QUEUE="$home/fzfqueue" FZF_CALL_LOG="$home/calls" \
    timeout 30 bash "$MANAGER" < /dev/null > "$home/run.log" 2>&1
calls_flat=$(tr '\n' ' ' < "$home/calls" 2>/dev/null)
nok=1
case "$calls_flat" in *"--no-hscroll"*) ;; *) nok=0 ;; esac
case "$calls_flat" in *"--ellipsis=…"*) ;; *) nok=0 ;; esac
# Probed whole-row polish (the fake fzf now answers --help like the real one)
case "$calls_flat" in *"--highlight-line"*) ;; *) nok=0 ;; esac
case "$calls_flat" in *"--scrollbar=▏"*) ;; *) nok=0 ;; esac
# One-key app exit from any picker, plus better ranking
case "$calls_flat" in *"ctrl-q:execute-silent"*) ;; *) nok=0 ;; esac
case "$calls_flat" in *"--tiebreak=begin,length,index"*) ;; *) nok=0 ;; esac
if [ "$nok" -eq 1 ]; then PASS=$((PASS + 1)); else FAIL=$((FAIL + 1)); FAILED+=("fzf_no_hscroll"); fi

# ---- Submenu Exit row ----
# Every submenu picker appends a "Back to main menu" row: one tap leaves the
# menu, exactly like ESC. The row is stripped from the answer INSIDE
# fzf_select (the one chokepoint every picker passes through), so no caller
# can ever install a package called "Back to main menu". Picked alone it is a
# plain cancel (rc 1) — it must NOT quit the app: only the main menu's own
# Exit row does that.
TOTAL=$((TOTAL + 1))
home="$PWD/tmp/sub_exit_plain"
rm -rf "$home"; mkdir -p "$home/var/cache/apt/archives"
touch "$home/var/cache/apt/archives/python3_3.12_arm64.deb"
: > "$home/fzfqueue"
printf '%s\n' "📦 Install a package" "⬅️ Back to main menu" >> "$home/fzfqueue"
export HOME="$home" PREFIX="$home" MGR=apt
env -u NO_FZF ICONS=emoji FZF_QUEUE="$home/fzfqueue" FZF_CALL_LOG="$home/calls" \
    timeout 30 bash "$MANAGER" < /dev/null > "$home/run.log" 2>&1
eok=1
grep -Fq "Canceled." "$home/run.log" || eok=0               # picker went back a level
[ "$(grep -c '^fzf' "$home/calls")" -eq 2 ] || eok=0        # menu → picker → menu again
[ -f "$home/.pkg-manager-exit" ] && eok=0                    # Back is not an app exit
if [ "$eok" -eq 1 ]; then PASS=$((PASS + 1)); else FAIL=$((FAIL + 1)); FAILED+=("sub_exit_plain"); fi

# ...but the explicit "Exit pkg-manager" row (or Ctrl-Q) DOES leave the app,
# from any depth: it sets the flag the main loop answers with the farewell.
TOTAL=$((TOTAL + 1))
home="$PWD/tmp/sub_exit_app"
rm -rf "$home"; mkdir -p "$home/var/cache/apt/archives"
touch "$home/var/cache/apt/archives/python3_3.12_arm64.deb"
: > "$home/fzfqueue"
printf '%s\n' "📦 Install a package" "🚪 Exit pkg-manager" >> "$home/fzfqueue"
export HOME="$home" PREFIX="$home" MGR=apt
env -u NO_FZF ICONS=emoji FZF_QUEUE="$home/fzfqueue" FZF_CALL_LOG="$home/calls" \
    timeout 30 bash "$MANAGER" < /dev/null > "$home/run.log" 2>&1
xok=1
grep -Fq "Catch ya later" "$home/run.log" || xok=0           # farewell = app left
grep -Fq "Canceled." "$home/run.log" && xok=0                # not a cancel message
grep -Fq "python3 installed" "$home/run.log" && xok=0        # nothing was installed
if [ "$xok" -eq 1 ]; then PASS=$((PASS + 1)); else FAIL=$((FAIL + 1)); FAILED+=("sub_exit_app"); fi

# Picking a package AND then "Back" must keep the package in the answer: the
# row is stripped in fzf_select and the rest of the selection survives.
TOTAL=$((TOTAL + 1))
shome="$PWD/tmp/sub_exit_strip"
rm -rf "$shome"; mkdir -p "$shome/bin" "$shome/var/cache/apt/archives"
cat > "$shome/bin/fzf" <<'STUB'
#!/data/data/com.termux/files/usr/bin/env bash
printf 'git|【 】 git · distributed vcs\n\xe2\xac\x85\xef\xb8\x8f Back to main menu|\xe2\xac\x85\xef\xb8\x8f Back to main menu\n'
exit 0
STUB
chmod +x "$shome/bin/fzf"
shead="$PWD/tmp/sub_exit_head.sh"
awk '/^FIRST_LOOP=1$/{exit} {print}' "$MANAGER" > "$shead" 2>/dev/null
strip_out=$(HOME="$shome" PREFIX="$shome" MGR=apt ICONS=emoji COLUMNS=100 LINES=24 \
    PATH="$shome/bin:$PATH" bash -c '
    f="$1"; shift
    source "$f"
    sel=$(printf "%s\n" "git|【 】 git · distributed vcs" \
        "\xe2\xac\x85\xef\xb8\x8f Back to main menu|\xe2\xac\x85\xef\xb8\x8f Back to main menu" | fzf_select "h" "p " 1)
    printf "RETURN<%s>ANSWER<%s>" "$?" "$sel"
' bash "$shead" 2>/dev/null)
rm -f "$shead"
case "$strip_out" in
    *"RETURN<0>ANSWER<git|【 】 git · distributed vcs>"*) PASS=$((PASS + 1)) ;;
    *) FAIL=$((FAIL + 1)); FAILED+=("sub_exit_strip:$strip_out") ;;
esac

# Geometry + preview contract (pure functions, no TTY needed).
TOTAL=$((TOTAL + 1))
geo_out=$(bash -c 'source <(sed -n "/^term_size()/,/^}/p;/^fzf_height()/,/^}/p;/^fzf_layout()/,/^}/p;/^fzf_margin()/,/^}/p;/^pkg_preview_cmd()/,/^}/p" "'"$MANAGER"'")
    # wide/landscape → side pane; narrow → bottom pane
    l1=$(COLUMNS=120 LINES=40 fzf_layout); case "$l1" in right:45%:wrap:border-left) ;; *) echo "layout-wide:$l1";; esac
    l2=$(COLUMNS=60 LINES=30 fzf_layout);  case "$l2" in down:45%:wrap:border-top) ;; *) echo "layout-narrow:$l2";; esac
    # height must stay below 100%: at 100% fzf goes fullscreen (alternate
    # screen) and hides the picker. The banner is the window header, so
    # the window may use the whole screen minus one row.
    h1=$(COLUMNS=80 LINES=24 fzf_height);  case "$h1" in 95%) ;; *) echo "height-24:$h1";; esac
    h2=$(COLUMNS=80 LINES=40 fzf_height);  case "$h2" in 95%) ;; *) echo "height-40:$h2";; esac
    h3=$(COLUMNS=80 LINES=200 fzf_height); case "$h3" in 95%) ;; *) echo "height-cap:$h3";; esac
    h4=$(COLUMNS=80 LINES=8 fzf_height);   case "$h4" in 87%) ;; *) echo "height-short:$h4";; esac
    m1=$(COLUMNS=80 LINES=24 fzf_margin);  case "$m1" in 0,2) ;; *) echo "margin-narrow:$m1";; esac
    m2=$(COLUMNS=130 LINES=45 fzf_margin); case "$m2" in 0,6) ;; *) echo "margin-wide:$m2";; esac
    m3=$(COLUMNS=60 LINES=16 fzf_margin);  case "$m3" in 0,2) ;; *) echo "margin-short:$m3";; esac
    # reverse layout keeps natural top-down order
    grep -q -- '--layout=reverse' "$MANAGER" || echo "layout-not-reverse"
    # preview must use the field placeholder and the empty-name guard
    p=$(pkg_preview_cmd); case "$p" in *"{1}"*) ;; *) echo "preview-no-field";; esac
    case "$p" in *"no package under cursor"*) ;; *) echo "preview-no-guard";; esac' 2>/dev/null)
if [ -z "$geo_out" ]; then PASS=$((PASS + 1)); else FAIL=$((FAIL + 1)); FAILED+=("fzf_geometry:$geo_out"); fi
cli cli_check_upd    "--check-updates"        "package(s) can be upgraded"
cli cli_quiet        "--quiet"                "1"
cli cli_doctor       "--doctor"               "Health score"
cli cli_backup       "--backup $PWD/tmp/cli_backup/pkg.txt" "Backed up"

# --- v5.2: nala as a manager, with apt fallback when it is missing ---
cli cli_mgr_nala_cfg  "--version"     "pkg-manager v7.0.0"
TOTAL=$((TOTAL + 1))
home="$PWD/tmp/nala_fallback"
rm -rf "$home"; mkdir -p "$home/var/cache/apt/archives"
touch "$home/var/cache/apt/archives/python3_3.12_arm64.deb"
# Build a PATH that has the Termux tools this test needs EXCEPT nala, so the
# fallback path is genuinely exercised (nala is installed on most dev devices).
# Never symlink the whole ~1800-file bin dir: that loop alone cost minutes.
mkdir -p "$home/bin"
for f in bash timeout rm mkdir touch cat sed grep tr cut sort head tail wc date mktemp awk base64 gzip; do
    src=$(command -v "$f" 2>/dev/null) && ln -sf "$src" "$home/bin/$f"
done
out=$(HOME="$home" PREFIX="$home" MGR=nala NO_FZF=1 ICONS=emoji TERM=dumb PATH="$home/bin:$PWD/fakebin" \
      timeout 20 bash "$MANAGER" --version < /dev/null 2>&1)
# config validation must accept MGR=nala: the app runs (prints version) rather
# than dying, and the fallback keeps every apt call working.
if printf '%s\n' "$out" | grep -q "pkg-manager v7.0.0"; then
    PASS=$((PASS + 1))
else
    FAIL=$((FAIL + 1)); FAILED+=("nala_fallback:$out")
fi

# --- self-update replace path: runs against a COPY of the script, never the repo file ---
TOTAL=$((TOTAL+1))
home2="$PWD/tmp/selfupdate_replace"
rm -rf "$home2"
mkdir -p "$home2"
cp "$MANAGER" "$home2/pkg-manager"
export HOME="$home2" PREFIX="$home2" MGR=apt
printf '54\ny\n' | timeout 30 bash "$home2/pkg-manager" > "$home2/run.log" 2>&1; rc=$?
if [ "$rc" -ne 0 ] && [ "$rc" -ne 1 ]; then
    FAIL=$((FAIL+1)); FAILED+=("selfupdate_replace:exit=$rc")
elif grep -q "fake pkg-manager 9.9" "$home2/pkg-manager" && grep -q "Updated to" "$home2/run.log"; then
    PASS=$((PASS+1))
else
    FAIL=$((FAIL+1)); FAILED+=("selfupdate_replace")
fi

# ---- Real-theme export contract ----
# Every truecolor theme must write a full 18-row colors.properties
# (background, foreground, color0..color15) of valid #RRGGBB values, and a
# legacy 256-color theme must refuse with a clear message instead of writing
# a broken palette.
TOTAL=$((TOTAL + 1))
exhome="$PWD/tmp/export_theme"
rm -rf "$exhome"; mkdir -p "$exhome"
export HOME="$exhome" PREFIX="$exhome" MGR=apt
export_ok=1
for t in dracula catppuccin tokyo nord gruvbox onedark solarized everforest rosepine; do
    rm -rf "$exhome/.termux"
    if ! timeout 20 bash "$MANAGER" --export-theme "$t" > "$exhome/run.log" 2>&1; then
        export_ok=0; FAILED+=("export_theme:$t:rc"); break
    fi
    if [ "$(grep -cE '^[a-z0-9]+=#?[0-9A-F]{6}$' "$exhome/.termux/colors.properties" 2>/dev/null)" -ne 18 ]; then
        export_ok=0; FAILED+=("export_theme:$t:rows"); break
    fi
done
if [ "$export_ok" -eq 1 ]; then
    rm -rf "$exhome/.termux"
    if timeout 20 bash "$MANAGER" --export-theme green > "$exhome/legacy.log" 2>&1; then
        export_ok=0; FAILED+=("export_theme:legacy_green_rc")
    elif ! grep -qF "no full ANSI table" "$exhome/legacy.log"; then
        export_ok=0; FAILED+=("export_theme:legacy_green_msg")
    fi
fi
if [ "$export_ok" -eq 1 ]; then
    PASS=$((PASS + 1))
else
    FAIL=$((FAIL + 1))
fi

# ---- run the queued helper tests in parallel ----------------------------
INLINE_SECS=$SECONDS
if [ -s "$QUEUE_DIR/list" ]; then
    xargs -P "$TEST_JOBS" -n 1 bash "$RUNNER" --worker < "$QUEUE_DIR/list" >/dev/null 2>&1 || true
    while IFS= read -r job; do
        [ -n "$job" ] || continue
        res=$(cat "$job/result" 2>/dev/null || printf 'FAIL:no-result')
        if [ "$res" = "PASS" ]; then
            PASS=$((PASS + 1))
        else
            FAIL=$((FAIL + 1))
            FAILED+=("${res#FAIL:}")
        fi
    done < "$QUEUE_DIR/list"
    slowest=$(while IFS= read -r job; do
        printf '%s %s\n' "$(cat "$job/secs" 2>/dev/null || echo 0)" "$(basename "$job")"
    done < "$QUEUE_DIR/list" | sort -rn | head -3 | tr '\n' ',' )
    echo "slowest jobs: ${slowest%,}"
fi

echo
echo "== RESULTS =="
echo "TOTAL: $TOTAL  PASS: $PASS  FAIL: $FAIL  (inline ${INLINE_SECS}s · pool $((SECONDS - INLINE_SECS))s · jobs $TEST_JOBS)"
if [ ${#FAILED[@]} -gt 0 ]; then
    echo "FAILED:"
    printf '  %s\n' "${FAILED[@]}"
    exit 1
fi
