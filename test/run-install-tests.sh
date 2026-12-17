#!/usr/bin/env bash
# Asserts install.sh, piped into bash as the README runs it, against stub claude and curl commands.
set -euo pipefail
SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
TOP_DIR=$( git -C "$SCRIPT_DIR" rev-parse --show-toplevel )
COMMIT='fedcba9876543210fedcba9876543210fedcba98'

fixture_dir="$(mktemp -d)"
trap 'rm -rf "$fixture_dir"' EXIT

# This claude drains stdin, which in a piped install is the rest of install.sh.
mkdir -p "$fixture_dir/home/.local/bin" "$fixture_dir/bin"
cat > "$fixture_dir/home/.local/bin/claude" <<'EOF'
#!/usr/bin/env bash
cat > /dev/null
EOF
# This curl answers the latest-commit request, and any download with a script that prints its arguments.
cat > "$fixture_dir/bin/curl" <<EOF
#!/usr/bin/env bash
if [[ \$* == *api.github.com* ]]; then
    echo '{"sha":"$COMMIT"}'
    exit
fi
echo 'echo "\$*"' > "\${!#}"
EOF
chmod +x "$fixture_dir/home/.local/bin/claude" "$fixture_dir/bin/curl"

expected="--commit $COMMIT --claude-dir $fixture_dir/claude"
actual="$(HOME="$fixture_dir/home" CLAUDE_DIR="$fixture_dir/claude" PATH="$fixture_dir/bin:$PATH" \
    bash < "$TOP_DIR/install.sh" 2>/dev/null || true)"
if [[ $actual != "$expected" ]]; then
    printf 'FAIL expected=%s actual=%s : a claude that reads stdin does not stop the deploy\n' "$expected" "$actual"
    echo '0/1 passed'
    exit 1
fi
echo '1/1 passed'
