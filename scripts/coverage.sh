#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PACKAGES=(
  "bloc_arch_flow"
  "flutter_bloc_arch_flow"
)

MIN_COVERAGE=""

usage() {
  cat <<'EOF'
Usage: scripts/coverage.sh [--min <percent>]

Collects line coverage across all workspace library packages (`bloc_arch_flow`
via pure `dart test`, `flutter_bloc_arch_flow` via `flutter test --coverage`),
writes a combined LCOV report to coverage/lcov.info, and prints a per-package
summary table to stdout and coverage/summary.md.

Options:
  --min <percent>   Fail if total line coverage is below <percent> (e.g. 85)
  -h, --help        Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --min)
      [[ $# -ge 2 ]] || { echo "Error: --min requires a percentage." >&2; exit 1; }
      MIN_COVERAGE="$2"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Error: Unknown argument: $1" >&2
      exit 1
      ;;
  esac
done

cd "$ROOT_DIR"
rm -rf "$ROOT_DIR/coverage"
mkdir -p "$ROOT_DIR/coverage"

COMBINED_LCOV="$ROOT_DIR/coverage/lcov.info"
: > "$COMBINED_LCOV"

# 1. Pure Dart package: bloc_arch_flow
echo "Collecting coverage for bloc_arch_flow (pure Dart)..."
(cd "$ROOT_DIR/packages/bloc_arch_flow" && dart test --coverage="$ROOT_DIR/coverage/bloc_arch_flow")
dart run coverage:format_coverage \
  --lcov \
  --in="$ROOT_DIR/coverage/bloc_arch_flow" \
  --out="$ROOT_DIR/coverage/bloc_arch_flow.raw.info" \
  --packages="$ROOT_DIR/.dart_tool/package_config.json" \
  --report-on="$ROOT_DIR/packages/bloc_arch_flow/lib" \
  --check-ignore

sed "s|^SF:${ROOT_DIR}/|SF:|" "$ROOT_DIR/coverage/bloc_arch_flow.raw.info" \
  > "$ROOT_DIR/coverage/bloc_arch_flow.info"
cat "$ROOT_DIR/coverage/bloc_arch_flow.info" >> "$COMBINED_LCOV"

# 2. Flutter package: flutter_bloc_arch_flow
echo "Collecting coverage for flutter_bloc_arch_flow (Flutter)..."
(cd "$ROOT_DIR/packages/flutter_bloc_arch_flow" && flutter test --coverage)
sed 's|^SF:lib/|SF:packages/flutter_bloc_arch_flow/lib/|' \
  "$ROOT_DIR/packages/flutter_bloc_arch_flow/coverage/lcov.info" \
  > "$ROOT_DIR/coverage/flutter_bloc_arch_flow.info"
rm -rf "$ROOT_DIR/packages/flutter_bloc_arch_flow/coverage"
cat "$ROOT_DIR/coverage/flutter_bloc_arch_flow.info" >> "$COMBINED_LCOV"

python3 - "$ROOT_DIR/coverage" "$MIN_COVERAGE" <<'PY'
import pathlib
import sys

cov_dir = pathlib.Path(sys.argv[1])
min_cov = float(sys.argv[2]) if sys.argv[2] else None
packages = ["bloc_arch_flow", "flutter_bloc_arch_flow"]

def summarize(lcov_path: pathlib.Path):
    lf = lh = 0
    for line in lcov_path.read_text().splitlines():
        if line.startswith("LF:"):
            lf += int(line[3:])
        elif line.startswith("LH:"):
            lh += int(line[3:])
    pct = (lh / lf * 100.0) if lf else 0.0
    return lh, lf, pct

lines = [
    "",
    "| Package | Covered Lines | Total Lines | Coverage |",
    "| :--- | ---: | ---: | ---: |",
]
total_lh = total_lf = 0
for pkg in packages:
    lh, lf, pct = summarize(cov_dir / f"{pkg}.info")
    total_lh += lh
    total_lf += lf
    lines.append(f"| `{pkg}` | {lh} | {lf} | {pct:.1f}% |")

total_pct = (total_lh / total_lf * 100.0) if total_lf else 0.0
lines.append(f"| **Total** | **{total_lh}** | **{total_lf}** | **{total_pct:.1f}%** |")

summary = "\n".join(lines)
print(summary)
(cov_dir / "summary.md").write_text(summary + "\n")

if min_cov is not None and total_pct < min_cov:
    print(f"\nError: Total coverage {total_pct:.1f}% is below minimum {min_cov:.1f}%.", file=sys.stderr)
    sys.exit(1)
PY

echo ""
echo "LCOV report written to: coverage/lcov.info"
