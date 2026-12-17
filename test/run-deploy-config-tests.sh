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
    printf '{"hooks":{"start":"{{HOOK:session-start}}","part":"{{HOOK:session-start}} --context-part 2"},"tracked":"new"}\n' > "$1/settings.json"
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

# The tracked settings name only hooks the payload ships.
home="$fixture_dir/tracked"
check ok "$(deploy "$TOP_DIR/claude-code" "$home")" 'the tracked payload deploys'
check 0 "$(grep -c '{{' "$home/settings.json")" 'every tracked placeholder resolves'
missing_hooks="$(jq -r '.hooks[][].hooks[].command | select(startswith("bash ")) | split("\"")[1]' "$home/settings.json" |
    while IFS= read -r script; do [[ -f $script ]] || printf '%s ' "$script"; done)"
check '' "$missing_hooks" 'every tracked hook command names a deployed script'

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

# The tracked payload registers its status line in place of any other.
home="$fixture_dir/status-line"
mkdir -p "$home"
printf '{"statusLine":{"type":"command","command":"my-line.sh"}}\n' > "$home/settings.json"
check ok "$(deploy "$TOP_DIR/claude-code" "$home")" 'the tracked payload deploys'
check "bash \"$home/hooks/status-line.sh\"" "$(jq -r '.statusLine.command' "$home/settings.json")" 'the tracked status line runs the deployed hook'

# A settings.json the deploy cannot parse is left as it was.
home="$fixture_dir/bad-settings"
mkdir -p "$home"
printf 'not json' > "$home/settings.json"
check ok "$(deploy "$payload" "$home")" 'a home with invalid settings deploys'
check 'not json' "$(cat "$home/settings.json")" 'invalid settings are left untouched'

# An empty settings.json counts as one with no settings.
home="$fixture_dir/empty-settings"
mkdir -p "$home"
: > "$home/settings.json"
check ok "$(deploy "$payload" "$home")" 'a home with an empty settings.json deploys'
check 'new' "$(jq -r '.tracked' "$home/settings.json")" 'an empty settings.json gets the tracked settings'

# settings.json can hold secrets in env, so a deploy never opens it to other users.
home="$fixture_dir/private-settings"
mkdir -p "$home"
printf '{"mine":"kept"}\n' > "$home/settings.json"
chmod 600 "$home/settings.json"
check ok "$(deploy "$payload" "$home")" 'a home with private settings deploys'
check '-rw-------' "$(ls -l "$home/settings.json" | cut -c1-10)" 'settings.json keeps its mode'

# Hooks run from any directory, so a relative home still yields absolute commands.
check ok "$(cd "$fixture_dir" && deploy "$payload" relative)" 'a relative home deploys'
check "bash \"$fixture_dir/relative/hooks/session-start.sh\"" "$(jq -r '.hooks.start' "$fixture_dir/relative/settings.json")" \
    'a relative home resolves hook placeholders to absolute paths'

# Puts an mv on PATH that runs $1, with $from and $to set, before the real one, and prints its directory.
build_mv_stub() {
    local bin
    bin="$(mktemp -d "$fixture_dir/bin-XXXXXX")"
    printf '#!/usr/bin/env bash\nfrom="$1" to="$2"\n%s\nexec "%s" "$@"\n' "$1" "$(command -v mv)" > "$bin/mv"
    chmod +x "$bin/mv"
    printf '%s' "$bin"
}

# A deploy that stops between moving an entry out and its replacement in puts the old entry back.
for stop in 'exit 1' 'kill -TERM $PPID; exit 1'; do
    home="$(mktemp -d "$fixture_dir/stopped-XXXXXX")"
    mkdir "$home/hooks"
    printf 'old\n' > "$home/hooks/old-hook.sh"
    stub="$(build_mv_stub "[[ \$from == */new/hooks ]] && { $stop; }")"
    check failed "$(PATH="$stub:$PATH" deploy "$payload" "$home" 2>/dev/null)" "a deploy stopped by '$stop' fails"
    check './old-hook.sh ' "$(list_entries "$home/hooks")" "a deploy stopped by '$stop' puts the old entry back"
done

# A killed deploy cannot remove its work directory, so the next deploy does.
home="$fixture_dir/orphaned"
mkdir -p "$home/.deploy-work/old/hooks"
check ok "$(deploy "$payload" "$home")" 'a home with a killed deploy work directory deploys'
check './.deployed-commit ./CLAUDE.md ./hooks ./hooks/session-start.sh ./settings.json ' "$(list_entries "$home")" 'a killed deploy work directory is removed'

# Root can write anywhere, so it cannot observe this.
if [[ $EUID -ne 0 ]]; then
    home="$fixture_dir/unwritable"
    mkdir "$home"
    chmod 555 "$home"
    check "Error: $home is not writable" \
        "$(bash "$DEPLOY" --source "$payload" --commit "$COMMIT" --claude-dir "$home" 2>&1 || true)" 'an unwritable home is named as the failure'
fi

# Every placeholder the tracked settings.json uses has to resolve to a hook the payload ships.
home="$fixture_dir/tracked"
check ok "$(deploy "$TOP_DIR/claude-code" "$home")" 'the tracked payload deploys'
check '' "$(grep -o '{{[^}]*}}' "$home/settings.json" | sort -u)" 'no placeholder in the tracked settings stays unresolved'
missing=''
while IFS= read -r script; do
    [[ -f $script ]] || missing+="$script "
done < <(jq -r '.hooks[][].hooks[].command' "$home/settings.json" | sed -n 's/^bash "\([^"]*\)".*/\1/p' | sort -u)
check '' "$missing" 'every hook script the tracked settings run is deployed'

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

# Several sessions starting at once all deploy, and only one at a time may take over a stale lock.
home="$fixture_dir/raced"
for round in 1 2 3; do
    rm -rf "$home"
    mkdir "$home"
    : > "$home/.deploy.lock"
    touch -d '-3 minutes' "$home/.deploy.lock"
    raced="$(for _ in 1 2 3 4 5 6 7 8; do deploy "$payload" "$home" & done; wait)"
    check 8 "$(grep -c '^ok$' <<<"$raced")" "every deploy racing past a stale lock succeeds, round $round"
    check './.deployed-commit ./CLAUDE.md ./hooks ./hooks/session-start.sh ./settings.json ' "$(list_entries "$home")" \
        "deploys racing past a stale lock leave one whole payload, round $round"
done

# Bad arguments change nothing.
home="$fixture_dir/bad-args"
check failed "$(bash "$DEPLOY" --source "$payload" --commit main --claude-dir "$home" 2>/dev/null && echo ok || echo failed)" 'a commit that is not a full hash fails'
check failed "$(bash "$DEPLOY" --source "$fixture_dir/missing" --commit "$COMMIT" --claude-dir "$home" 2>/dev/null && echo ok || echo failed)" 'a missing source fails'
check 0 "$([[ -e $home ]] && echo 1 || echo 0)" 'bad arguments create no home'

printf '%s/%s passed\n' "$((total - failed))" "$total"
[[ $failed -eq 0 ]]
