#!/usr/bin/env bash
# Run inside a new terminal. Does not create worktrees, grant approval, or restart pi.
set -euo pipefail
umask 077
if [[ $# != 11 ]]; then
  echo 'usage: terminal-session.sh ATTEMPT_DIR WORKTREE NODEBIN PI_BIN AGENT SESSION_ID PROVIDER MODEL THINKING SESSION_DIR BOOTSTRAP' >&2
  exit 64
fi
run=$1 worktree=$2 nodebin=$3 pi_bin=$4 agent=$5 session=$6
provider=$7 model=$8 thinking=$9 sessions=${10} bootstrap=${11}
# nodebin 兼容误传二进制全路径（期望 bin 目录，含 node 可执行）
[[ -x "$nodebin" && ! -d "$nodebin" ]] && nodebin="$(dirname -- "$nodebin")"
[[ "$run" = /* && -d "$run" && ! -L "$run" ]] || exit 64
# Each invocation needs a fresh attempt directory; never overwrite previous evidence.
mkdir "$run/started" || { echo 'attempt already used' >&2; exit 73; }
trap 'rc=$?; printf "%s\n" "$rc" > "$run/exit-code"' EXIT
fail() { printf '%s\n' "$1" > "$run/error"; echo "$1" >&2; exit 64; }
[[ -t 0 && -t 1 ]] || fail 'interactive stdin/stdout required'
for value in "$worktree" "$nodebin" "$pi_bin" "$sessions" "$bootstrap"; do
  [[ "$value" = /* ]] || fail 'paths must be absolute'
done
[[ -x "$nodebin/node" && -x "$pi_bin" && -f "$bootstrap" && -d "$sessions" ]] || fail 'missing executable, bootstrap or session directory'
[[ "$agent" =~ ^[a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?$ && "$session" =~ ^[a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?$ ]] || fail 'invalid agent or session ID'
[[ -n "$provider" && -n "$model" && "$provider" != -* && "$model" != -* ]] || fail 'confirmed provider and model required'
case "$thinking" in off|minimal|low|medium|high|xhigh|max) ;; *) fail 'invalid thinking level';; esac

# Keep GUI/provider credentials and network policy; remove only parent identity/location overrides.
unset REMOTE_PI_DIRECT_CONFIG REMOTE_PI_DAEMON PI_CODING_AGENT_SESSION_DIR
unset PI_SESSION_ID PI_SESSION_FILE PI_PROVIDER PI_MODEL PI_REASONING_LEVEL BASH_ENV ENV
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
unset GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_CONFIG GIT_CONFIG_COUNT GIT_CONFIG_PARAMETERS
export PATH="$nodebin:$PATH"
cd -- "$worktree"
worktree=$(pwd -P)
gitdir=$(git rev-parse --absolute-git-dir) || fail 'not a git worktree'
[[ -f "$gitdir/commondir" ]] || fail 'linked worktree required'
[[ -f "$worktree/.pi/remote-pi/config.json" ]] || fail 'mesh config missing (先建 <worktree>/.pi/remote-pi/config.json: {"agent_name":"<本票agent名>","auto_start_relay":true})'
command -v flock >/dev/null || fail 'flock missing'
# Session directory is unique per ticket and retained across resume attempts.
exec 9>"$sessions/terminal.lock"
flock -n 9 || { printf '%s\n' 'session already active' > "$run/error"; exit 75; }
printf '%s\n' "$BASHPID" > "$run/wrapper.pid"
ps -p "$BASHPID" -o lstart= > "$run/wrapper.started"
printf '%s\n' "$worktree" > "$run/cwd"
printf '%s\n' "$session" > "$run/session-id"
printf '%s\n' 'terminal-ready' > "$run/status"

# Keep pi's stdin/stdout attached to the terminal. The child records its own PID
# before exec; a foreground invocation lets this wrapper preserve the exit code.
bash --noprofile --norc -c '
  printf "%s\n" "$BASHPID" > "$1/pi.pid"
  ps -p "$BASHPID" -o lstart= > "$1/pi.started"
  shift
  exec "$@"
' mesh-pi "$run" "$pi_bin" --name "$agent" --session-id "$session" \
  --session-dir "$sessions" --provider "$provider" --model "$model" \
  --thinking "$thinking" "@$bootstrap"
