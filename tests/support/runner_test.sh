#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$root"

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

scripts/test.sh --list | grep -q 'tests/unit/api_response_spec.lua' \
  || fail "--list does not include unit specs"

scripts/test.sh --file tests/unit/api_response_spec.lua >/dev/null \
  || fail "--file did not pass"

if scripts/test.sh --filter does-not-exist >/dev/null 2>&1; then
  fail "--filter with no matches should exit non-zero"
fi

if [ ! -d tests/component ]; then
  scripts/test.sh --component | grep -q 'no component specs' \
    || fail "--component should report that no component specs exist yet"
fi

# Directory runs must spawn their spec workers with $NVIM, not vim.v.progpath.
# The Nix wrapper supplies the tree-sitter parsers, so the child must be the
# same executable the user invoked.
wrapper="$(mktemp)"
log="$(mktemp)"
cat > "$wrapper" <<WRAPPER
#!/usr/bin/env bash
printf '%s\n' "\$*" >> "$log"
exec "$(command -v nvim)" "\$@"
WRAPPER
chmod +x "$wrapper"

NVIM="$wrapper" scripts/test.sh --unit >/dev/null \
  || fail "directory run should use \$NVIM for child processes"
grep -q 'plenary.busted' "$log" \
  || fail "directory runner did not spawn spec workers through \$NVIM"

rm -f "$wrapper" "$log"

echo "runner tests OK"
