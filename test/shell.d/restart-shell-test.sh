#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

test_tmp=$(mktemp -d)
restart_pid_one=""
restart_pid_two=""

cleanup() {
  [[ -n $restart_pid_one ]] && kill "$restart_pid_one" 2>/dev/null || true
  [[ -n $restart_pid_two ]] && kill "$restart_pid_two" 2>/dev/null || true
  rm -rf "$test_tmp"
}
trap cleanup EXIT

restart_root="$test_tmp/restart-root"
restart_bin="$restart_root/bin"
restart_state="$test_tmp/restart-pids"
restart_log="$test_tmp/restart.log"
restart_env_log="$test_tmp/restart-env.log"
dispatch_log="$test_tmp/dispatch.log"
ipc_log="$test_tmp/ipc.log"
runtime_dir="$test_tmp/runtime"
mkdir -p "$restart_root/shell" "$restart_bin" "$runtime_dir"
touch "$restart_root/shell/shell.qml"
ln -s "$ROOT/bin/collie-shell" "$restart_bin/collie-shell"
ln -s "$ROOT/bin/collie-launch-shell" "$restart_bin/collie-launch-shell"
ln -s "$ROOT/bin/collie-cmd-missing" "$restart_bin/collie-cmd-missing"

cat >"$restart_bin/qs" <<'SH'
#!/bin/bash

printf '%s\n' "$*" >>"$COLLIE_TEST_IPC_LOG"

case "$*" in
  *'shell ping')
    [[ $* == *"-p $COLLIE_TEST_SESSION_PATH/shell"* ]] &&
      grep -Fx '303' "$COLLIE_TEST_QS_STATE" >/dev/null &&
      printf 'ok\n'
    ;;
  *'lock lock')
    touch "$COLLIE_TEST_QS_STATE.locked"
    printf 'ok\n'
    ;;
  *'lock status')
    if [[ -f $COLLIE_TEST_QS_STATE.locked ]]; then
      printf '{"secure": true, "requested": true}\n'
    else
      printf '{"secure": false, "requested": false}\n'
    fi
    ;;
esac
SH

cat >"$restart_bin/quickshell" <<'SH'
#!/bin/bash

printf '%s\n' "$*" >>"$COLLIE_TEST_QS_LOG"

# Other configs' instances, one "<config dir> <pid>" per line.
strays=${COLLIE_TEST_QS_STRAYS:-/nonexistent}

case " $* " in
  *' list '*)
    [[ -f $strays ]] && jq -R -s -c 'split("\n") | map(select(length > 0) | split(" ") | {config_path: (.[0] + "/shell.qml"), pid: (.[1] | tonumber)})' "$strays"
    ;;
  *' kill -p '*)
    if [[ $3 != "$COLLIE_TEST_SESSION_PATH/shell" ]]; then
      pid=$(awk -v dir="$3" '$1 == dir { print $2; exit }' "$strays" 2>/dev/null)
      [[ $pid =~ ^[0-9]+$ ]] || exit 1
      # The instance outlasts the client's timeout and exits a moment later.
      (
        sleep 0.5
        kill "$pid" 2>/dev/null
        awk -v dir="$3" '$1 != dir' "$strays" >"$strays.next"
        mv "$strays.next" "$strays"
      ) &
      exit 124
    fi

    pid=$(head -n 1 "$COLLIE_TEST_QS_STATE")
    [[ $pid =~ ^[0-9]+$ ]] || exit 1
    kill "$pid" 2>/dev/null
    while kill -0 "$pid" 2>/dev/null; do sleep 0.01; done
    awk 'NR > 1' "$COLLIE_TEST_QS_STATE" >"$COLLIE_TEST_QS_STATE.next"
    mv "$COLLIE_TEST_QS_STATE.next" "$COLLIE_TEST_QS_STATE"
    ;;
  *' -n -p '*)
    printf '%s\n' "${COLLIE_TEST_TRANSIENT_ENV-unset}" >"$COLLIE_TEST_QS_ENV_LOG"
    printf '303\n' >"$COLLIE_TEST_QS_STATE"
    [[ ! -f $strays ]] || cp "$strays" "$strays.at-launch"
    ;;
esac
SH

cat >"$restart_bin/niri" <<'SH'
#!/bin/bash

if [[ ${1:-} == "msg" && ${2:-} == "action" && ${3:-} == "spawn" ]]; then
  printf '%s\n' "$*" >>"$COLLIE_TEST_DISPATCH_LOG"
  COLLIE_PATH="$COLLIE_TEST_SESSION_PATH" \
    env -u COLLIE_TEST_TRANSIENT_ENV collie-launch-shell
  printf 'ok\n'
fi
SH

# Keep the test hermetic where journald has no usable stream socket.
cat >"$restart_bin/systemd-cat" <<'SH'
#!/bin/bash

while (( $# > 0 )); do
  [[ $1 == "--" ]] && { shift; break; }
  shift
done
exec "$@"
SH

cat >"$restart_bin/systemctl" <<'SH'
#!/bin/bash

if [[ ${1:-} == "--user" && ${2:-} == "show-environment" ]]; then
  printf 'COLLIE_PATH=%s\n' "$COLLIE_TEST_SESSION_PATH"
elif [[ ${1:-} == "--user" && ${2:-} == "try-restart" ]]; then
  exit 0
else
  exit 1
fi
SH

cat >"$restart_bin/busctl" <<'SH'
#!/bin/bash
if [[ -z ${COLLIE_TEST_NOTIFICATION_CHECKS:-} ]]; then
  echo 'b false'
else
  checks=0
  [[ ! -f $COLLIE_TEST_NOTIFICATION_CHECKS ]] || read -r checks <"$COLLIE_TEST_NOTIFICATION_CHECKS"
  (( checks += 1 ))
  printf '%s\n' "$checks" >"$COLLIE_TEST_NOTIFICATION_CHECKS"
  # The service was running before the restart and, when asked to, never
  # comes back afterwards.
  if [[ ${COLLIE_TEST_NOTIFICATIONS_DIE:-0} == 1 ]]; then
    (( checks == 1 )) && echo 'b true' || echo 'b false'
    exit 0
  fi
  if (( checks == 1 || checks >= 4 )); then
    echo 'b true'
  else
    echo 'b false'
  fi
fi
SH

chmod +x "$restart_bin/qs" "$restart_bin/quickshell" "$restart_bin/niri" "$restart_bin/systemd-cat" "$restart_bin/systemctl" "$restart_bin/busctl"

sleep 30 &
restart_pid_one=$!
sleep 30 &
restart_pid_two=$!
printf '%s\n%s\n' "$restart_pid_one" "$restart_pid_two" >"$restart_state"

caller_root="$test_tmp/caller-root"
mkdir -p "$caller_root/shell"
touch "$caller_root/shell/shell.qml"

PATH="$restart_bin:$PATH" \
COLLIE_PATH="$caller_root" \
XDG_RUNTIME_DIR="$runtime_dir" \
COLLIE_TEST_QS_STATE="$restart_state" \
COLLIE_TEST_QS_LOG="$restart_log" \
COLLIE_TEST_QS_ENV_LOG="$restart_env_log" \
COLLIE_TEST_DISPATCH_LOG="$dispatch_log" \
COLLIE_TEST_IPC_LOG="$ipc_log" \
COLLIE_TEST_SESSION_PATH="$restart_root" \
COLLIE_TEST_TRANSIENT_ENV=leaked \
COLLIE_TEST_NOTIFICATION_CHECKS="$test_tmp/notification-checks" \
  timeout 5 "$ROOT/bin/collie-restart-shell"

if kill -0 "$restart_pid_one" 2>/dev/null; then
  fail "restart stops the first matching shell instance"
fi
if kill -0 "$restart_pid_two" 2>/dev/null; then
  fail "restart stops duplicate matching shell instances"
fi
wait "$restart_pid_one" 2>/dev/null || true
wait "$restart_pid_two" 2>/dev/null || true
restart_pid_one=""
restart_pid_two=""
[[ $(<"$restart_state") == 303 ]] || fail "restart leaves exactly one fresh shell instance"
[[ $(grep -c '^-n -p ' "$restart_log") == 1 ]] || fail "restart launches one fresh shell process"
grep -F "kill -p $restart_root/shell --any-display" "$restart_log" >/dev/null || fail "restart stops the shell from the session checkout"
[[ $(<"$restart_env_log") == "unset" ]] || fail "restart uses the session environment for the fresh shell"
grep -F 'msg action spawn -- collie-launch-shell' "$dispatch_log" >/dev/null || fail "restart launches the fresh shell through Niri"
grep -F "ipc -n -p $restart_root/shell call -- shell ping" "$ipc_log" >/dev/null || fail "restart checks readiness in the session checkout"
pass "restart replaces duplicate shell instances from the session checkout"
[[ $(<"$test_tmp/notification-checks") == 4 ]] || fail "restart waits for the existing notification service after core IPC is ready"
pass "restart waits for notification readiness before one-time update hooks"

# A worktree's shell left running after a visual check holds the notification
# server and is out of collie-shell's reach, so a restart stops it too. A
# Quickshell config that is not an Collie tree is someone else's and stays.
worktree_root="$test_tmp/worktree"
other_root="$test_tmp/other"
mkdir -p "$worktree_root/shell" "$worktree_root/bin" "$other_root/shell"
ln -s "$ROOT/bin/collie-launch-shell" "$worktree_root/bin/collie-launch-shell"
sleep 30 &
restart_pid_one=$!
sleep 30 &
restart_pid_two=$!
printf '%s %s\n%s %s\n' "$worktree_root/shell" "$restart_pid_one" "$other_root/shell" "$restart_pid_two" >"$test_tmp/strays"
printf '303\n' >"$restart_state"
rm -f "$restart_state.locked" "$test_tmp/notification-checks"
: >"$restart_log"

PATH="$restart_bin:$PATH" \
COLLIE_PATH="$restart_root" \
XDG_RUNTIME_DIR="$runtime_dir" \
COLLIE_TEST_QS_STATE="$restart_state" \
COLLIE_TEST_QS_STRAYS="$test_tmp/strays" \
COLLIE_TEST_QS_LOG="$restart_log" \
COLLIE_TEST_QS_ENV_LOG="$restart_env_log" \
COLLIE_TEST_DISPATCH_LOG="$dispatch_log" \
COLLIE_TEST_IPC_LOG="$ipc_log" \
COLLIE_TEST_SESSION_PATH="$restart_root" \
  timeout 5 "$ROOT/bin/collie-restart-shell" || fail "restart with a worktree shell running succeeds"

if kill -0 "$restart_pid_one" 2>/dev/null; then
  fail "restart stops a worktree's shell" "$(cat "$restart_log")"
fi
! grep -q "^$worktree_root/shell " "$test_tmp/strays.at-launch" || fail "restart waits for a slow worktree shell to exit before launching"
kill -0 "$restart_pid_two" 2>/dev/null || fail "restart leaves a Quickshell config outside Collie running"
wait "$restart_pid_one" 2>/dev/null || true
restart_pid_one=""
[[ $(<"$restart_state") == 303 ]] || fail "restart with a worktree shell leaves one fresh session shell"
pass "restart stops a worktree's shell and leaves other Quickshell configs alone"
