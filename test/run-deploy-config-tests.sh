#!/usr/bin/env bash
# Asserts deploy-config.sh against fixture payloads and Claude homes.
# Run run-deploy-config-tests.ps1 for the .ps1 twin, which must pass the same cases.
set -euo pipefail
shopt -s nullglob
SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
TOP_DIR=$( git -C "$SCRIPT_DIR" rev-parse --show-toplevel )

DEPLOY="$TOP_DIR/claude-code/deploy/deploy-config.sh"
COMMIT='fedcba9876543210fedcba9876543210fedcba98'

fixture_dir="$(mktemp -d)"
trap 'rm -rf "$fixture_dir"' EXIT

total=0
failed=0

check() {
    local expected="$1" actual="$2" label="$3"
    total=$((total + 1))
    if [[ $actual != "$expected" ]]; then
        failed=$((failed + 1))
        printf 'FAIL expected=%s actual=%s : %s\n' "$expected" "$actual" "$label"
    fi
}

# Builds a payload at $1 holding CLAUDE.md, one hook, and a settings.json with a placeholder.
build_payload() {
    mkdir -p "$1/hooks"
    printf 'rules\n' > "$1/CLAUDE.md"
    printf 'new hook\n' > "$1/hooks/session-start.sh"
    printf '{"hooks":{"start":"{{SESSION_START}}","part":"{{SESSION_START}} --context-part 2"},"tracked":"new"}\n' > "$1/settings.json"
}

deploy() {
    bash "$DEPLOY" --source "$1" --commit "$COMMIT" --claude-dir "$2" 2>/dev/null && echo ok || echo failed
}

list_entries() {
    (cd "$1" && find . -mindepth 1 | LC_ALL=C sort | tr '\n' ' ')
}

payload="$fixture_dir/payload"
build_payload "$payload"

# A fresh home gets the payload, resolved settings, and the stamp, and nothing left over.
home="$fixture_dir/fresh"
check ok "$(deploy "$payload" "$home")" 'a fresh home deploys'
check './.deployed-commit ./CLAUDE.md ./hooks ./hooks/session-start.sh ./settings.json ' "$(list_entries "$home")" 'a fresh home holds the payload and nothing else'
check "$COMMIT" "$(cat "$home/.deployed-commit")" 'the stamp names the deployed commit'
check "bash \"$home/hooks/session-start.sh\"" "$(jq -r '.hooks.start' "$home/settings.json")" 'a hook placeholder resolves to its script in the home'
check "bash \"$home/hooks/session-start.sh\" --context-part 2" "$(jq -r '.hooks.part' "$home/settings.json")" 'a hook placeholder keeps the arguments after it'

# A redeploy replaces each payload entry whole and keeps everything else of the user's.
home="$fixture_dir/existing"
mkdir -p "$home/hooks" "$home/projects"
printf 'stale\n' > "$home/hooks/removed-hook.sh"
printf 'session\n' > "$home/projects/log"
printf '{"tracked":"old","mine":"kept"}\n' > "$home/settings.json"
check ok "$(deploy "$payload" "$home")" 'an existing home deploys'
check './session-start.sh ' "$(list_entries "$home/hooks")" 'a payload directory replaces its old copy whole'
check 'session' "$(cat "$home/projects/log")" 'an entry outside the payload is kept'
check 'new kept' "$(jq -r '"\(.tracked) \(.mine)"' "$home/settings.json")" 'tracked settings win and user settings are kept'

# The statusLine an earlier deploy registered for the retired status-line hook goes, and one the user wrote stays.
home="$fixture_dir/retired-status-line"
mkdir -p "$home"
printf '{"statusLine":{"type":"command","command":"bash \\"/home/u/.claude/hooks/status-line.sh\\""},"mine":"kept"}\n' > "$home/settings.json"
check ok "$(deploy "$payload" "$home")" 'a home with the retired status line deploys'
check 'null kept' "$(jq -r '"\(.statusLine) \(.mine)"' "$home/settings.json")" 'the retired status line is dropped and other settings are kept'
home="$fixture_dir/own-status-line"
mkdir -p "$home"
printf '{"statusLine":{"type":"command","command":"my-line.sh"}}\n' > "$home/settings.json"
check ok "$(deploy "$payload" "$home")" 'a home with its own status line deploys'
check 'my-line.sh' "$(jq -r '.statusLine.command' "$home/settings.json")" 'a status line the user wrote is kept'

# A settings.json the deploy cannot parse is left as it was.
home="$fixture_dir/bad-settings"
mkdir -p "$home"
printf 'not json' > "$home/settings.json"
check ok "$(deploy "$payload" "$home")" 'a home with invalid settings deploys'
check 'not json' "$(cat "$home/settings.json")" 'invalid settings are left untouched'

# A lock another deploy holds blocks the deploy, until it is old enough to be a killed deploy's.
home="$fixture_dir/locked"
mkdir -p "$home"
: > "$home/.deploy.lock"
check failed "$(deploy "$payload" "$home")" 'a held lock fails the deploy'
check './.deploy.lock ' "$(list_entries "$home")" 'a failed deploy changes nothing and keeps the other lock'
touch -d '-3 minutes' "$home/.deploy.lock"
check ok "$(deploy "$payload" "$home")" 'a stale lock is taken over'
check "$COMMIT" "$(cat "$home/.deployed-commit")" 'a deploy past a stale lock stamps its commit'
check 0 "$(find "$home" -maxdepth 1 \( -name '.deploy.lock' -o -name '.deploy-*' \) | wc -l)" 'a deploy leaves no lock or work directory'

# Bad arguments change nothing.
home="$fixture_dir/bad-args"
check failed "$(bash "$DEPLOY" --source "$payload" --commit main --claude-dir "$home" 2>/dev/null && echo ok || echo failed)" 'a commit that is not a full hash fails'
check failed "$(bash "$DEPLOY" --source "$fixture_dir/missing" --commit "$COMMIT" --claude-dir "$home" 2>/dev/null && echo ok || echo failed)" 'a missing source fails'
check 0 "$([[ -e $home ]] && echo 1 || echo 0)" 'bad arguments create no home'

printf '%s/%s passed\n' "$((total - failed))" "$total"
[[ $failed -eq 0 ]]
