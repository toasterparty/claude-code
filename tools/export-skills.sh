#!/usr/bin/env bash
# Exports skills of this configuration as standalone folders a peer drops into their own Claude Code
# skills directory. Each folder carries, under references/, a copy of every practice file the skill
# reaches, and every skill it names is exported beside it.
set -euo pipefail
shopt -s nullglob globstar dotglob
SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
TOP_DIR=$( git -C "$SCRIPT_DIR" rev-parse --show-toplevel )
SOURCE_DIR="$TOP_DIR/claude-code"
MANIFEST_NAME=.export-skills

# Triples of a file under claude-code/, a passage a peer cannot use, and what the export writes
# instead. The export fails where a passage no longer appears exactly once in its file, so a source
# edit that moves one is reviewed here before it can reach a peer.
REPLACEMENTS=(
    practices/governance.md
    ' In a project on the agent-dashboard the user edits it there, where no session can, so a session asked for a change gives them the rows to enter. Elsewhere it is an untracked `.agent/governance.md`.'
    ' The personal doc is an untracked `.agent/governance.md`.'

    practices/governance.md
    ' The session-start hook loads both docs, so a session usually holds them already.'
    ''

    practices/governance.md
    ' The user: "Delegation is not a rule forbidding agents from acting as supervised at their discretion. The rules only forbid acting more freely than the governance level permits."'
    ''

    practices/decisions.md
    " The user: \"The value of calls is a design decision I didn't consider upfront, and wasn't though to ask in the upfront consult, even though I may still have an opinion that hasn't been asked or stated yet.\""
    ''

    practices/governance.md
    ', except in a domain the user set a level for on the agent-dashboard. In a project on the agent-dashboard, `practices/dashboard/governance.md` adds to all of this.'
    '.'

    practices/governance.md
    'never sees this file or the session-start hook, only'
    'never sees this file, only'

    practices/plans.md
    ' A plan is exempt from the Content rules of `languages/english.md`, the Concise+ rules on leading with the result, narration, and length, and Rhythm, but keeps the Wording rules.'
    ''

    practices/plans.md
    'such as an inbox entry on the dashboard or a file they name'
    'such as a file they name'

    skills/consult/review.md
    ' and hand the file over, as `Deliverables` in `practices/agent-dir.md` describes,'
    ' and give its path in chat,'

    skills/orchestrate/SKILL.md
    'whose branch and merge back would need git writes the rules forbid'
    'whose branch and merge back would add git writes to the run'
)

# The lookbehind keeps `x/practices/a.md` from reading as a pointer.
PRACTICE_PATTERN='(?<![A-Za-z0-9_./-])practices/[A-Za-z0-9_./-]+\.(?:md|sh)'
SKILL_PATTERN='`/[a-z][a-z0-9-]*`'
# A path left under one of these directories names a file a peer lacks.
UNRESOLVED_PATTERN='(?<![A-Za-z0-9_./-])(?:practices|languages|output-styles|hooks|skills)/[A-Za-z0-9_./-]+'
# This configuration's dashboard and hooks are absent on a peer's machine.
FORBIDDEN_PATTERN='dashboard|\bhooks?\b'

declare -A queued_skills=() reported_errors=()
skills=()
errors=0

usage() {
    echo "Usage: $0 --skill <name>... --out <dir>" >&2
    exit 2
}

# A practice file copied into several skills repeats its errors, so each is printed once.
report_error() {
    [[ -z ${reported_errors[$*]:-} ]] || return 0
    reported_errors[$*]=1
    printf 'Error: %s\n' "$*" >&2
    errors=$((errors + 1))
}

count_occurrences() {
    local text="$1" passage="$2" rest
    rest="${text//"$passage"/}"
    echo $(( (${#text} - ${#rest}) / ${#passage} ))
}

validate_replacements() {
    local i file count
    for ((i = 0; i < ${#REPLACEMENTS[@]}; i += 3)); do
        file="${REPLACEMENTS[i]}"
        if [[ ! -f $SOURCE_DIR/$file ]]; then
            report_error "claude-code/$file: no such file, named by a replacement"
            continue
        fi
        count="$(count_occurrences "$(<"$SOURCE_DIR/$file")" "${REPLACEMENTS[i + 1]}")"
        [[ $count == 1 ]] \
            || report_error "claude-code/$file: passage to replace found $count times, expected once: ${REPLACEMENTS[i + 1]}"
    done
}

apply_replacements() {
    local rel="$1" dest="$2" i content
    content="$(<"$dest")"
    for ((i = 0; i < ${#REPLACEMENTS[@]}; i += 3)); do
        [[ ${REPLACEMENTS[i]} == "$rel" ]] || continue
        content="${content//"${REPLACEMENTS[i + 1]}"/"${REPLACEMENTS[i + 2]}"}"
    done
    printf '%s\n' "$content" > "$dest"
}

queue_skill() {
    local name="$1"
    [[ -z ${queued_skills[$name]:-} ]] || return 0
    queued_skills[$name]=1
    skills+=("$name")
}

# Prints `line:match` for each match of a Perl regex.
find_matches() {
    local pattern="$1" file="$2"
    grep -noP -- "$pattern" "$file" || true
}

# Copies one source file into a skill folder, then queues what it points at: a practice file into the
# same folder's references/, and a skill of this configuration as a sibling folder.
stage_file() {
    local rel="$1" dest="$2" skill_dir="$3" match line target
    mkdir -p "$(dirname -- "$dest")"
    cp -p "$SOURCE_DIR/$rel" "$dest"
    apply_replacements "$rel" "$dest"

    while IFS= read -r match; do
        line="${match%%:*}" target="${match#*:}"
        if [[ ! -f $SOURCE_DIR/$target ]]; then
            report_error "claude-code/$rel:$line: no file $target"
            continue
        fi
        [[ -e $skill_dir/references/${target#practices/} ]] \
            || stage_file "$target" "$skill_dir/references/${target#practices/}" "$skill_dir"
    done < <(find_matches "$PRACTICE_PATTERN" "$dest")

    while IFS= read -r match; do
        target="${match#*:\`/}"
        target="${target%\`}"
        [[ ! -f $SOURCE_DIR/skills/$target/SKILL.md ]] || queue_skill "$target"
    done < <(find_matches "$SKILL_PATTERN" "$dest")

    sed -i -E 's#(^|[^A-Za-z0-9_./-])practices/([A-Za-z0-9_./-]+\.(md|sh))#\1${CLAUDE_SKILL_DIR}/references/\2#g' "$dest"
    check_exported "$rel" "$dest"
}

check_exported() {
    local rel="$1" dest="$2" match
    while IFS= read -r match; do
        report_error "claude-code/$rel:${match%%:*}: points at ${match#*:}, which a peer lacks"
    done < <(find_matches "$UNRESOLVED_PATTERN" "$dest")
    while IFS= read -r match; do
        report_error "claude-code/$rel:${match%%:*}: mentions ${match#*:}, which a peer lacks"
    done < <(find_matches "(?i)$FORBIDDEN_PATTERN" "$dest")
}

stage_skill() {
    local name="$1" staging="$2" file rel
    for file in "$SOURCE_DIR/skills/$name"/**; do
        [[ -f $file ]] || continue
        rel="${file#"$SOURCE_DIR"/}"
        stage_file "$rel" "$staging/$name/${rel#skills/"$name"/}" "$staging/$name"
    done
}

read_manifest() {
    local manifest="$1/$MANIFEST_NAME"
    [[ ! -f $manifest ]] || cat -- "$manifest"
}

validate_ownership() {
    local out="$1" owned entry
    owned="$(read_manifest "$out")"
    for entry in "${skills[@]}" README.md; do
        [[ -e $out/$entry ]] || continue
        grep -Fxq -- "$entry" <<<"$owned" \
            || report_error "$out/$entry: exists and was not written by this script"
    done
}

get_description() {
    sed -nE '/^---$/,/^---$/s/^description: *//p' "$1"
}

write_readme() {
    local out="$1" name
    {
        echo '# Shared Claude Code skills'
        echo
        echo 'Skills for Claude Code, exported from a personal configuration. Each folder is one skill:'
        echo
        while IFS= read -r name; do
            [[ -f $out/$name/SKILL.md ]] || continue
            printf -- '- `/%s` - %s\n' "$name" "$(get_description "$out/$name/SKILL.md")"
        done < <(grep -v '^README.md$' "$out/$MANIFEST_NAME")
        cat <<'EOF'

## Install
Copy each folder into `~/.claude/skills/` for every project, or into `<project>/.claude/skills/` for one, then start a new session and type `/<name>`. Install the folders together: a skill that names another, such as `/refine` handing decisions to `/consult`, uses it where it is installed. Under `references/`, each folder carries the shared rules it reads, so edit a rule in every folder that has it.

## Words
- **Report** - the file a skill run keeps its record in, under `.agent/scratch/` in the project. Add `.agent/` to the project's `.gitignore`.
- **Questionnaire** - the numbered questions a skill asks. Reply `1a` to pick option a of question 1, a bare `1` for the recommended option, `1 <text>` to answer in your own words, and `1 drop` or `1 defer` to close or postpone it.
- **Going unattended** - what a skill says once it will ask nothing more, so you can leave the keyboard. Any message from you lets it ask again.
- **Call** - a choice the agent made without asking that you could see and might veto, listed in the report under `Decided without asking`.
- **Open work** - work a run leaves for you, listed in its report.
- **Governance doc** - an optional `doc/maintainer/governance.md`, or an untracked `.agent/governance.md`, that sets how much authority agents hold in each area of the project. Without one, an agent settles alone only the kinds of decision the project's instructions leave to it. `references/governance/template.md` is a starting point.
EOF
    } > "$out/README.md"
}

install_export() {
    local staging="$1" out="$2" name manifest="$2/$MANIFEST_NAME" owned
    owned="$(read_manifest "$out")"
    for name in "${skills[@]}"; do
        rm -rf -- "${out:?}/$name"
        mv -- "$staging/$name" "$out/$name"
    done
    printf '%s\n' "$owned" "${skills[@]}" README.md | grep -v '^$' | LC_ALL=C sort -u > "$manifest"
    write_readme "$out"
}

main() {
    local out="" i
    while [[ $# -gt 0 ]]; do
        case $1 in
            --skill)
                shift
                [[ $# -gt 0 && $1 != --* ]] || usage
                while [[ $# -gt 0 && $1 != --* ]]; do
                    [[ -f $SOURCE_DIR/skills/$1/SKILL.md ]] || { echo "Error: no skill '$1' in $SOURCE_DIR/skills" >&2; exit 1; }
                    queue_skill "$1"
                    shift
                done
                ;;
            --out)
                [[ -n ${2:-} ]] || usage
                out="$2"
                shift 2
                ;;
            *) echo "Error: unknown argument '$1'" >&2; usage ;;
        esac
    done
    [[ -n $out && ${#skills[@]} -gt 0 ]] || usage

    validate_replacements
    # Global, so the trap still sees it once main returns.
    staging="$(mktemp -d)"
    trap 'rm -rf -- "$staging"' EXIT
    # Staging a skill can queue more, so the loop rereads the array's length.
    for ((i = 0; i < ${#skills[@]}; i++)); do
        stage_skill "${skills[i]}" "$staging"
    done
    validate_ownership "$out"
    [[ $errors == 0 ]] || { echo "$errors errors, nothing exported" >&2; exit 1; }

    mkdir -p -- "$out"
    install_export "$staging" "$out"
    echo "Exported ${skills[*]} to $out"
}

main "$@"
