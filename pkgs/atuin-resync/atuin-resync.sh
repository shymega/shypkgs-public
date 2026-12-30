#!/usr/bin/env bash
#
# atuin-resync.sh - purge Atuin records a host cannot decrypt, reseed the sync
# server from one primary host, and bring every other host back in sync.
#
# Built for hosts where Atuin is managed by Home Manager (read-only
# config.toml, daemon as a Home Manager-generated systemd --user unit):
#   * It NEVER edits config.toml or unit files.
#   * The daemon is only stopped/started transiently with `systemctl --user`.
#     It is restarted afterwards only if it was running before, even if this
#     script is interrupted or a later phase fails.
#   * Per-host overrides (key path, data dir, binary) go through environment
#     variables / the hosts file, not the config file.
#
# Phases (hosts run in parallel within a phase, with a barrier between phases):
#   preflight  ssh, atuin found, CLI has the needed subcommands, backup-able
#              DBs exist, and ALL hosts share the same key  (fail => abort)
#   stop       stop daemon, remember whether it was running     (fail => abort)
#   backup     copy *.db* into $DATA_DIR/backup-<ts>/           (fail => abort)
#   purge      `store verify`, `store purge`, `store verify`    (fail => abort)
#   push       primary only: `store push --force` (WIPES the server store)
#   sync       others: `atuin sync` (merge) or `store pull --force` (-m)
#   logout     `atuin logout` on every host, so nothing can sync while the
#              rekeying is underway (the daemon skips sync when logged out)
#   rebuild    `store rebuild history`, `store status`
#   verify     final `store verify` + `store status`
#   start      restart the daemon where it was running (always attempted)
#
# Every host is left LOGGED OUT. Run `atuin login` on each one once the
# rekeying is done; a later run of this script needs that too, as push and
# sync need a session.
#
# Progress is recorded in a state dir so an interrupted run can be resumed
# with -r. Run with -n first.
#
set -uo pipefail

PROG=${0##*/}

usage() {
  cat <<EOF
Usage: $PROG [-f hosts_file] [-p primary] [-a atuin_path] [-j N] [-s state_dir]
              [-n] [-m] [-r] [-D] [-y] [-h]

  -f FILE   Hosts file (default: ./atuin-hosts.txt). One ssh target per line:
              target [atuin=/path/to/atuin] [data_dir=/path] [key_path=/path]
            '#' starts a comment. Targets are passed to ssh as-is.
  -p HOST   Primary: its cleaned store reseeds the server. Default: first host.
            Choose the host with the most complete history.
  -a PATH   Default absolute path of atuin on the remotes (also \$ATUIN_BIN),
            for when it is not on the non-interactive ssh PATH.
  -j N      Max parallel hosts per phase (default 4).
  -s DIR    State dir (default: \${XDG_STATE_HOME:-~/.local/state}/atuin-resync).
  -n        Dry run: preflight, then 'store status' + 'store verify' per host.
            Changes nothing (not even the daemon).
  -m        Mirror: non-primary hosts discard their local record store and
            'store pull --force'. Default is a merging 'atuin sync', which
            keeps decryptable records that exist only on that host.
  -r        Resume the previous run: skip backup/push/sync/rebuild/verify steps
            already completed. stop, purge and logout always re-run (they are
            idempotent, and a restored daemon may have synced bad records back in).
  -D        Proceed even if a daemon process is still running after we tried
            to stop it (e.g. launchd-managed, or no systemd user bus).
  -y        Do not prompt for confirmation.
  -h        This help.
EOF
}

# ------------------------------------------------------------------ helpers
info() { printf '%s\n' "$*"; }
warn() { printf 'WARN: %s\n' "$*" >&2; }
err()  { printf 'ERROR: %s\n' "$*" >&2; }
die()  { err "$*"; exit 1; }
slug() { printf '%s' "${1//[^A-Za-z0-9._-]/_}"; }

(( BASH_VERSINFO[0] > 4 || (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] >= 3) )) \
  || die "bash >= 4.3 required (this is ${BASH_VERSION})"

# -------------------------------------------------------------------- args
HOSTS_FILE=./atuin-hosts.txt
PRIMARY=""
ATUIN_BIN="${ATUIN_BIN:-}"
JOBS=4
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/atuin-resync"
DRY_RUN=0 MIRROR=0 RESUME=0 DAEMON_FORCE=0 ASSUME_YES=0

while getopts "f:p:a:j:s:nmrDyh" opt; do
  case $opt in
    f) HOSTS_FILE=$OPTARG ;;
    p) PRIMARY=$OPTARG ;;
    a) ATUIN_BIN=$OPTARG ;;
    j) JOBS=$OPTARG ;;
    s) STATE_DIR=$OPTARG ;;
    n) DRY_RUN=1 ;;
    m) MIRROR=1 ;;
    r) RESUME=1 ;;
    D) DAEMON_FORCE=1 ;;
    y) ASSUME_YES=1 ;;
    h) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
  esac
done
[[ $JOBS =~ ^[1-9][0-9]*$ ]] || die "-j must be a positive integer"

# ------------------------------------------------------------- hosts file
[[ -f $HOSTS_FILE ]] || die "hosts file not found: $HOSTS_FILE"
declare -a HOSTS=()
declare -A H_ATUIN=() H_DATA=() H_KEY=() SEEN_HOST=()
while IFS= read -r line || [[ -n $line ]]; do
  line=${line%%#*}
  target="" rest=""
  read -r target rest <<<"$line" || true
  [[ -n $target ]] || continue
  [[ -z ${SEEN_HOST[$target]:-} ]] || die "duplicate host in $HOSTS_FILE: $target"
  SEEN_HOST[$target]=1
  HOSTS+=("$target")
  for kv in $rest; do
    case $kv in
      atuin=*)    H_ATUIN[$target]=${kv#*=} ;;
      data_dir=*) H_DATA[$target]=${kv#*=} ;;
      key_path=*) H_KEY[$target]=${kv#*=} ;;
      *) die "unknown option '$kv' for host $target in $HOSTS_FILE" ;;
    esac
  done
done <"$HOSTS_FILE"
(( ${#HOSTS[@]} > 0 )) || die "no hosts in $HOSTS_FILE"

PRIMARY=${PRIMARY:-${HOSTS[0]}}
[[ -n ${SEEN_HOST[$PRIMARY]:-} ]] || die "primary '$PRIMARY' is not in $HOSTS_FILE"
OTHERS=()
for h in "${HOSTS[@]}"; do [[ $h == "$PRIMARY" ]] || OTHERS+=("$h"); done

# ---------------------------------------------------------------- state dir
mkdir -p "$STATE_DIR" || die "cannot create $STATE_DIR"
if command -v flock >/dev/null 2>&1; then
  exec 9>"$STATE_DIR/lock"
  flock -n 9 || die "another $PROG run holds $STATE_DIR/lock"
fi
RUN_DIR=$STATE_DIR/run
if (( ! RESUME )) && [[ -d $RUN_DIR ]]; then
  mv "$RUN_DIR" "$STATE_DIR/run.$(date +%Y%m%d-%H%M%S)" || die "cannot rotate old run dir"
fi
LOG_DIR=$RUN_DIR/logs MARK_DIR=$RUN_DIR/marks FP_DIR=$RUN_DIR/fp
DAEMON_DIR=$STATE_DIR/daemon   # persists across runs: "daemon was running"
mkdir -p "$LOG_DIR" "$MARK_DIR" "$FP_DIR" "$DAEMON_DIR" || die "cannot create state dirs"
(( RESUME )) && [[ ! -d $RUN_DIR/marks ]] && warn "nothing to resume; starting fresh"

CM_DIR=$(mktemp -d "${TMPDIR:-/tmp}/atuin-resync.XXXXXX") || die "mktemp failed"
SSH_OPTS=(-o BatchMode=yes -o ConnectTimeout=10
          -o ServerAliveInterval=15 -o ServerAliveCountMax=4
          -o ControlMaster=auto -o "ControlPath=$CM_DIR/%C" -o ControlPersist=120)

# ------------------------------------------------------------ remote runner
# Remote script is fed on stdin, read fully, then run with stdin=/dev/null so a
# command inside (atuin, cp, ...) can't swallow the rest of the script. The
# whole thing is one single-quoted string, so it survives any login shell.
REMOTE_RUNNER='bash -c '\''exec bash -c "$(cat)" </dev/null'\'

read -r -d '' REMOTE_PREAMBLE <<'EOF' || true
set -euo pipefail
_u="$(id -un)"; _uid="$(id -u)"
export PATH="$PATH:/run/current-system/sw/bin:/run/wrappers/bin:/etc/profiles/per-user/$_u/bin:$HOME/.local/state/nix/profiles/home-manager/home-path/bin:$HOME/.nix-profile/bin:/nix/var/nix/profiles/default/bin:$HOME/.atuin/bin:$HOME/.cargo/bin:$HOME/.local/bin:/usr/local/bin:/opt/homebrew/bin:/home/linuxbrew/.linuxbrew/bin"

# `systemctl --user` needs these; non-interactive ssh often lacks them.
if [ -z "${XDG_RUNTIME_DIR:-}" ] && [ -d "/run/user/$_uid" ]; then
  export XDG_RUNTIME_DIR="/run/user/$_uid"
fi
if [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ] && [ -S "${XDG_RUNTIME_DIR:-/nonexistent}/bus" ]; then
  export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"
fi

# Find atuin: override, then PATH (extended above), then the login shell's PATH.
if [ -n "$ATUIN_BIN_OVERRIDE" ]; then
  [ -x "$ATUIN_BIN_OVERRIDE" ] || { echo "atuin path is not executable: $ATUIN_BIN_OVERRIDE" >&2; exit 1; }
  PATH="$(dirname "$ATUIN_BIN_OVERRIDE"):$PATH"
fi
if ! command -v atuin >/dev/null 2>&1; then
  for _f in -lc -lic; do
    _p="$("${SHELL:-/bin/sh}" $_f 'command -v atuin' 2>/dev/null </dev/null | tail -n1 || true)"
    if [ -n "$_p" ] && [ -x "$_p" ]; then PATH="$(dirname "$_p"):$PATH"; break; fi
  done
fi
if ! command -v atuin >/dev/null 2>&1; then
  echo "atuin not found on $(hostname) (user $_u). PATH=$PATH" >&2
  echo "Set atuin=/full/path in the hosts file, or pass -a." >&2
  exit 1
fi

# Home Manager owns config.toml (read-only), so overrides go via env only.
if [ -n "$KEY_PATH_OVERRIDE" ]; then export ATUIN_KEY_PATH="$KEY_PATH_OVERRIDE"; fi
if [ -n "$DATA_DIR_OVERRIDE" ]; then
  DATA_DIR=$DATA_DIR_OVERRIDE
else
  DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/atuin"
fi

daemon_proc()   { pgrep -u "$_uid" -f '[a]tuin daemon' >/dev/null 2>&1; }
unit_exists()   { systemctl --user cat "$1" >/dev/null 2>&1; }
daemon_active() {
  systemctl --user is-active --quiet atuin-daemon.service 2>/dev/null && return 0
  systemctl --user is-active --quiet atuin-daemon.socket  2>/dev/null && return 0
  return 1
}
EOF

read -r -d '' R_PREFLIGHT <<'EOF' || true
echo "atuin:  $(command -v atuin) ($(atuin --version 2>&1 | head -n1))"
for sub in verify purge push pull rebuild status; do
  atuin store --help 2>&1 | grep -qw -- "$sub" \
    || { echo "this atuin has no 'store $sub' (check: atuin store --help)" >&2; exit 1; }
done
atuin logout --help >/dev/null 2>&1 || { echo "this atuin has no 'logout'" >&2; exit 1; }
atuin store push --help 2>&1 | grep -q -- '--force' \
  || { echo "'atuin store push' has no --force in this version" >&2; exit 1; }
echo "FP=$(atuin key | sha256sum | cut -c1-16)"
unit=no; unit_exists atuin-daemon.service && unit=yes
act=no;  daemon_active && act=yes
prc=no;  daemon_proc && prc=yes
echo "daemon: unit=$unit active=$act process=$prc"
shopt -s nullglob
dbs=("$DATA_DIR"/*.db)
EOF

read -r -d '' R_STOP <<'EOF' || true
was=0; daemon_active && was=1
echo "WAS_ACTIVE=$was"
systemctl --user stop atuin-daemon.socket  2>/dev/null || true
systemctl --user stop atuin-daemon.service 2>/dev/null || true
for _ in 1 2 3 4 5 6 7 8 9 10; do daemon_proc || break; sleep 1; done
if daemon_proc; then
  if [ "$DAEMON_FORCE" = 1 ]; then
    echo "WARN: a daemon process is still running; continuing because of -D"
  else
    echo "daemon process still running after stop. It is not controllable via" >&2
    echo "'systemctl --user' (launchd? no user bus?). Stop it by hand, or use -D." >&2
    exit 1
  fi
fi
echo "daemon stopped (was_active=$was)"
EOF

read -r -d '' R_BACKUP <<'EOF' || true
shopt -s nullglob
files=("$DATA_DIR"/*.db "$DATA_DIR"/*.db-wal "$DATA_DIR"/*.db-shm)
[ "${#files[@]}" -gt 0 ] || { echo "nothing to back up in $DATA_DIR; refusing to continue" >&2; exit 1; }
b="$DATA_DIR/backup-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$b"
cp -a "${files[@]}" "$b"/
echo "backup: $b (${#files[@]} files)"
EOF

read -r -d '' R_PURGE <<'EOF' || true
echo "--- verify (before)"
atuin store verify || echo "(verify reported problems; expected before purge)"
echo "--- purge"
atuin store purge || true
echo "--- verify (after)"
atuin store verify
EOF

read -r -d '' R_PUSH <<'EOF' || true
atuin store status
echo "--- push --force (wipes the server store, then uploads this host's)"
atuin store push --force
EOF

read -r -d '' R_SYNC_MERGE <<'EOF' || true
atuin sync
EOF

read -r -d '' R_SYNC_MIRROR <<'EOF' || true
atuin store pull --force
EOF

read -r -d '' R_LOGOUT <<'EOF' || true
atuin logout
EOF

read -r -d '' R_REBUILD <<'EOF' || true
atuin store rebuild history
atuin store status
EOF

read -r -d '' R_VERIFY <<'EOF' || true
atuin store verify
atuin store status
EOF

read -r -d '' R_STATUS <<'EOF' || true
atuin store status || true
atuin store verify || true
EOF

read -r -d '' R_START <<'EOF' || true
systemctl --user start atuin-daemon.socket  2>/dev/null || true
systemctl --user start atuin-daemon.service 2>/dev/null || true
sleep 1
daemon_active || { echo "daemon did not come back after start" >&2; exit 1; }
echo "daemon running again"
EOF

remote_header() {
  local h=$1
  printf 'ATUIN_BIN_OVERRIDE=%q\n' "${H_ATUIN[$h]:-$ATUIN_BIN}"
  printf 'DATA_DIR_OVERRIDE=%q\n'  "${H_DATA[$h]:-}"
  printf 'KEY_PATH_OVERRIDE=%q\n'  "${H_KEY[$h]:-}"
  printf 'DAEMON_FORCE=%q\n'       "$DAEMON_FORCE"
}

# remote HOST SCRIPT. Retries only on ssh-level failure (rc 255) and only when
# CUR_TRIES > 1, which is set for idempotent phases.
remote() {
  local host=$1 script=$2 payload rc attempt=0 tries=${CUR_TRIES:-1}
  payload="$(remote_header "$host")"$'\n'"$REMOTE_PREAMBLE"$'\n'"$script"
  while :; do
    attempt=$((attempt + 1))
    ssh "${SSH_OPTS[@]}" "$host" "$REMOTE_RUNNER" <<<"$payload"
    rc=$?
    if (( rc == 255 && attempt < tries )); then
      echo "ssh to $host failed (attempt $attempt/$tries); retrying" >&2
      sleep $((attempt * 3))
      continue
    fi
    return $rc
  done
}

# ------------------------------------------------------------------ phases
phase_preflight() {
  local host=$1 out rc fpf="$FP_DIR/$(slug "$1")"
  rm -f "$fpf"
  out=$(remote "$host" "$R_PREFLIGHT"); rc=$?
  printf '%s\n' "$out"
  (( rc == 0 )) || return $rc
  sed -n 's/^FP=//p' <<<"$out" >"$fpf"
  [[ -s $fpf ]] || { echo "no key fingerprint returned"; return 1; }
}

phase_stop() {
  local host=$1 out rc m="$DAEMON_DIR/$(slug "$1").was_active"
  out=$(remote "$host" "$R_STOP"); rc=$?
  printf '%s\n' "$out"
  # Record before checking rc: if stop half-worked, we must still restore it.
  grep -q '^WAS_ACTIVE=1$' <<<"$out" && : >"$m"
  return $rc
}

phase_backup()  { remote "$1" "$R_BACKUP"; }
phase_purge()   { remote "$1" "$R_PURGE"; }
phase_push()    { remote "$1" "$R_PUSH"; }
phase_logout()   { remote "$1" "$R_LOGOUT"; }
phase_rebuild() { remote "$1" "$R_REBUILD"; }
phase_verify()  { remote "$1" "$R_VERIFY"; }
phase_status()  { remote "$1" "$R_STATUS"; }
phase_sync() {
  if (( MIRROR )); then remote "$1" "$R_SYNC_MIRROR"; else remote "$1" "$R_SYNC_MERGE"; fi
}

phase_start() {
  local host=$1 m="$DAEMON_DIR/$(slug "$1").was_active"
  if [[ ! -e $m ]]; then echo "daemon was not running before; nothing to start"; return 0; fi
  remote "$host" "$R_START" || return $?
  rm -f "$m"
}

# Phases whose ssh calls are safe to retry, and ones that must always re-run.
declare -A TRIES=([preflight]=3 [stop]=3 [logout]=3 [verify]=3 [status]=3 [start]=3)
# On -r these re-run even if a marker exists: stop/purge/logout are idempotent
# and cheap, and a daemon restarted after an aborted run may have synced bad
# records back in. Skipped on resume: backup, push, sync, rebuild, verify.
declare -A ALWAYS=([preflight]=1 [stop]=1 [purge]=1 [logout]=1 [status]=1 [start]=1)

# ------------------------------------------------------------ phase runner
declare -A RESULT=()
declare -a PHASE_FAILED=()
FAIL_COUNT=0

job() {   # job PHASE HOST  (runs in a background subshell)
  local phase=$1 host=$2 s rc
  s=$(slug "$host")
  local log="$LOG_DIR/$s.log" mark="$MARK_DIR/$s.$phase"
  {
    printf '\n### %s %s\n' "$(date -Is)" "$phase"
    CUR_TRIES=${TRIES[$phase]:-1}
    "phase_$phase" "$host"
  } >>"$log" 2>&1
  rc=$?
  if (( rc == 0 )); then
    : >"$mark"; rm -f "$mark.failed"
    printf '  %-30s %-9s ok\n' "$host" "$phase"
  else
    rm -f "$mark"; : >"$mark.failed"
    printf '  %-30s %-9s FAILED (rc=%s)\n' "$host" "$phase" "$rc"
  fi
  return $rc
}

run_phase() {   # run_phase PHASE HOST...  -> sets PHASE_FAILED
  local phase=$1; shift
  local h s
  local -A skipped=()
  PHASE_FAILED=()
  info ""
  info "== $phase: $*"
  for h in "$@"; do
    s=$(slug "$h")
    if (( RESUME )) && [[ -z ${ALWAYS[$phase]:-} && -e $MARK_DIR/$s.$phase ]]; then
      printf '  %-30s %-9s skipped (done in earlier run)\n' "$h" "$phase"
      skipped[$h]=1
      continue
    fi
    rm -f "$MARK_DIR/$s.$phase" "$MARK_DIR/$s.$phase.failed"
    while (( $(jobs -pr | wc -l) >= JOBS )); do wait -n || true; done
    job "$phase" "$h" &
  done
  wait || true
  for h in "$@"; do
    s=$(slug "$h")
    if [[ -n ${skipped[$h]:-} ]]; then
      RESULT["$h|$phase"]=skip
    elif [[ -e $MARK_DIR/$s.$phase ]]; then
      RESULT["$h|$phase"]=ok
    else
      RESULT["$h|$phase"]=fail
      PHASE_FAILED+=("$h")
      FAIL_COUNT=$((FAIL_COUNT + 1))
    fi
  done
}

show_last_log() {   # show_last_log HOST PHASE : print that phase's last log section
  local f="$LOG_DIR/$(slug "$1").log"
  [[ -f $f ]] || return 0
  awk -v p="$2" '
    /^### / { buf = ""; keep = ($NF == p) }
    keep    { buf = buf "    " $0 "\n" }
    END     { printf "%s", buf }' "$f"
}

abort_if_failed() {   # abort_if_failed PHASE [extra message]
  (( ${#PHASE_FAILED[@]} == 0 )) && return 0
  local h
  for h in "${PHASE_FAILED[@]}"; do
    err "$1 failed on $h:"; tail -n 12 "$LOG_DIR/$(slug "$h").log" | sed 's/^/    /' >&2
  done
  die "${2:-$1 failed on: ${PHASE_FAILED[*]}. Aborting before anything destructive is left half-done.}"
}

# ------------------------------------------------------ restore / summary
RESTORE_TRIED=0
restore_daemons() {
  (( RESTORE_TRIED )) && return 0
  RESTORE_TRIED=1
  local h need=()
  for h in "${HOSTS[@]}"; do
    [[ -e $DAEMON_DIR/$(slug "$h").was_active ]] && need+=("$h")
  done
  (( ${#need[@]} )) || return 0
  info ""
  info "Restoring daemons on: ${need[*]}"
  run_phase start "${need[@]}"
  (( ${#PHASE_FAILED[@]} == 0 )) \
    || warn "could not restart daemon on: ${PHASE_FAILED[*]} (marker kept; re-run '$PROG -r' or start it by hand)"
}

print_summary() {
  local phases=(preflight stop backup purge push sync logout rebuild verify start) h p r cell
  (( DRY_RUN )) && phases=(preflight status)
  printf '\n%-30s' HOST; for p in "${phases[@]}"; do printf ' %-9s' "$p"; done; printf '\n'
  for h in "${HOSTS[@]}"; do
    printf '%-30s' "$h"
    for p in "${phases[@]}"; do
      r=${RESULT["$h|$p"]:-}
      case $r in ok) cell=ok ;; skip) cell=skip ;; fail) cell=FAIL ;; *) cell=- ;; esac
      printf ' %-9s' "$cell"
    done
    printf '\n'
  done
  printf '\nlogs: %s\n' "$LOG_DIR"
}

STARTED=0
finish() {
  local rc=$?
  trap - EXIT INT TERM
  if (( STARTED )); then
    kill $(jobs -p) 2>/dev/null
    (( DRY_RUN )) || restore_daemons
    print_summary
  fi
  for h in "${HOSTS[@]}"; do
    ssh -o "ControlPath=$CM_DIR/%C" -O exit "$h" >/dev/null 2>&1
  done
  rm -rf "$CM_DIR"
  if (( rc == 0 && FAIL_COUNT > 0 )); then rc=1; fi
  exit $rc
}
trap finish EXIT
trap 'exit 130' INT TERM

# -------------------------------------------------------------------- main
: >"$RUN_DIR/started"
STARTED=1

info "hosts:   ${HOSTS[*]}"
info "primary: $PRIMARY"
info "mode:    $( (( DRY_RUN )) && echo dry-run || echo "purge + reseed + $( (( MIRROR )) && echo mirror || echo merge)" )"

run_phase preflight "${HOSTS[@]}"
abort_if_failed preflight

# All hosts must hold the same Atuin key, or the purge deletes each other's data.
declare -A FPSEEN=()
for h in "${HOSTS[@]}"; do
  fp=$(<"$FP_DIR/$(slug "$h")")
  printf '  %-30s key sha256[:16] = %s\n' "$h" "$fp"
  FPSEEN[$fp]=1
done
(( ${#FPSEEN[@]} == 1 )) \
  || die "hosts do not share the same Atuin key (fingerprints above). Fix the Agenix secret / key_path first."

if (( DRY_RUN )); then
  run_phase status "${HOSTS[@]}"
  for h in "${HOSTS[@]}"; do info ""; info "-- $h"; show_last_log "$h" status; done
  info ""; info "Dry run complete; nothing was changed."
  exit 0
fi

for h in "${HOSTS[@]}"; do
  [[ -e $DAEMON_DIR/$(slug "$h").was_active ]] \
    && info "note: $h has a daemon-was-running marker from an earlier run; it will be restored at the end"
done

if (( ! ASSUME_YES )); then
  cat <<EOF

About to:
  - stop the Atuin daemon (transiently; config and units are not touched) on all hosts
  - back up local DBs, then purge undecryptable records on: ${HOSTS[*]}
  - WIPE the sync server's record store and re-upload it from: $PRIMARY
  - $( (( MIRROR )) && echo "mirror (pull --force) onto" || echo "merge-sync (atuin sync) on" ): ${OTHERS[*]:-(no other hosts)}
  - log out of the sync server on every host, so nothing syncs until you log in again
  - rebuild the history DB on every host, then restart daemons that were running
EOF
  read -r -p "Type 'wipe' to continue: " ans
  [[ $ans == wipe ]] || die "aborted"
fi

run_phase stop "${HOSTS[@]}";   abort_if_failed stop
run_phase purge "${HOSTS[@]}";  abort_if_failed purge

run_phase push "$PRIMARY"
if (( ${#PHASE_FAILED[@]} )); then
  show_last_log "$PRIMARY" push >&2
  die "push from $PRIMARY failed. The server store may now be empty or partial. Re-run '$PROG -r' to retry; local backups are in each host's data dir. If an earlier run logged this host out, run 'atuin login' there first."
fi

OK_HOSTS=("$PRIMARY")
if (( ${#OTHERS[@]} )); then
  run_phase sync "${OTHERS[@]}"
  for h in "${OTHERS[@]}"; do
    [[ ${RESULT["$h|sync"]:-} == fail ]] || OK_HOSTS+=("$h")
  done
fi

run_phase logout "${HOSTS[@]}"
(( ${#PHASE_FAILED[@]} == 0 )) \
  || warn "could not log out: ${PHASE_FAILED[*]}. They can still sync: run 'atuin logout' there by hand before rekeying."

run_phase rebuild "${OK_HOSTS[@]}"
run_phase verify "${OK_HOSTS[@]}"

# daemons restored by the EXIT handler
if (( FAIL_COUNT > 0 )); then
  warn "$FAIL_COUNT host/phase failure(s); see summary. Fix and re-run with -r to resume."
else
  info ""
  info "Every host is logged out of the sync server. Run 'atuin login' on each one once the rekeying is done."
fi
exit 0
