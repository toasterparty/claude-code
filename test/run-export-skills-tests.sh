#!/usr/bin/env bash
# Asserts tools/export-skills.sh against this checkout and against throwaway copies of it seeded with
# the leaks the export must refuse.
set -euo pipefail
shopt -s nullglob
SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
TOP_DIR=$( git -C "$SCRIPT_DIR" rev-parse --show-toplevel )
EXPORT="$TOP_DIR/tools/export-skills.sh"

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

# Prints the exit code, then each `claude-code/<file>:<line>` the errors name, one per line.
run_export() {
    local script="$1" code=0 stderr
    shift
    stderr="$(bash "$script" "$@" 2>&1 >/dev/null)" || code=$?
    echo "$code"
    grep -oE 'claude-code/[^: ]+:[0-9]+' <<<"$stderr" || true
}

list_dir() {
    (cd "$1" && LC_ALL=C ls -A | tr '\n' ' ')
}

FIXTURE_DIR="$(mktemp -d)"
trap 'rm -rf "$FIXTURE_DIR"' EXIT

# A copy of the source and the script in a repo of its own, so a case can plant a leak in it.
make_fixture() {
    local fixture="$FIXTURE_DIR/$1"
    mkdir -p "$fixture"
    cp -R "$TOP_DIR/tools" "$TOP_DIR/claude-code" "$fixture/"
    git init -q "$fixture"
    printf '%s' "$fixture"
}

out="$FIXTURE_DIR/out"
check '0' "$(run_export "$EXPORT" --skill refine --out "$out")" 'exporting refine succeeds'
check '.export-skills README.md consult orchestrate refine ' "$(list_dir "$out")" \
    'refine brings the skills it names, and the skills its references name'
check 'decisions.md governance governance.md look-and-feel.md questionnaire.md reports reports.md ' \
    "$(list_dir "$out/consult/references")" 'consult carries every practice file it reaches'
check '1' "$(grep -c '`${CLAUDE_SKILL_DIR}/references/questionnaire.md` describes, in rounds' "$out/consult/SKILL.md")" \
    'a practice pointer becomes a CLAUDE_SKILL_DIR pointer'
check '0' "$(grep -rlE 'practices/|dashboard' "$out" | wc -l)" 'no practice path or dashboard mention reaches the export'

cp -a "$out" "$FIXTURE_DIR/snapshot"
check '0' "$(run_export "$EXPORT" --skill refine --out "$out")" 'exporting again succeeds'
check '' "$(diff -r "$FIXTURE_DIR/snapshot" "$out")" 'exporting again changes nothing'

mkdir -p "$out/mine"
run_export "$EXPORT" --skill consult --out "$out" >/dev/null
check 'yes' "$([[ -d $out/mine ]] && echo yes)" 'a folder the script did not write survives a re-export'

foreign="$FIXTURE_DIR/foreign"
mkdir -p "$foreign/consult"
printf 'mine\n' > "$foreign/consult/SKILL.md"
check '1' "$(run_export "$EXPORT" --skill consult --out "$foreign")" 'a foreign folder of the same name fails the export'
check 'mine' "$(<"$foreign/consult/SKILL.md")" 'a foreign folder is left as it was'
check 'consult ' "$(list_dir "$foreign")" 'a refused export writes nothing'

fixture="$(make_fixture dashboard)"
printf 'Run `agent-dashboard status` first.\n' >> "$fixture/claude-code/practices/questionnaire.md"
check $'1\nclaude-code/practices/questionnaire.md:21' \
    "$(run_export "$fixture/tools/export-skills.sh" --skill consult --out "$fixture/out")" \
    'a dashboard mention in a reached practice file fails, naming its line'

fixture="$(make_fixture language)"
printf 'Read `languages/rust.md` first.\n' >> "$fixture/claude-code/skills/consult/SKILL.md"
check $'1\nclaude-code/skills/consult/SKILL.md:76' \
    "$(run_export "$fixture/tools/export-skills.sh" --skill consult --out "$fixture/out")" \
    'a pointer at a file the export does not carry fails, naming its line'

fixture="$(make_fixture missing)"
printf 'Read `practices/absent.md` first.\n' >> "$fixture/claude-code/skills/consult/SKILL.md"
check $'1\nclaude-code/skills/consult/SKILL.md:76' \
    "$(run_export "$fixture/tools/export-skills.sh" --skill consult --out "$fixture/out")" \
    'a pointer at a missing practice file fails, naming its line'

fixture="$(make_fixture reworded)"
sed -i 's/such as an inbox entry on the dashboard or a file they name/such as a file they name/' \
    "$fixture/claude-code/practices/plans.md"
check '1' "$(run_export "$fixture/tools/export-skills.sh" --skill consult --out "$fixture/out" | head -n 1)" \
    'a passage the export replaces that is gone from its source fails the export'
check '' "$([[ ! -e $fixture/out ]] || echo exists)" 'a failed export creates no output folder'

echo "$((total - failed))/$total passed"
[[ $failed == 0 ]]
