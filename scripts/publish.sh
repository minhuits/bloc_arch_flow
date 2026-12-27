#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ALL_PACKAGES=(
  "bloc_arch_flow"
  "flutter_bloc_arch_flow"
)

MODE="dry-run"
CREATE_TAGS=false
PUSH_REMOTE=false
SKIP_CHECKS=false
AUTO_YES=false
TARGET_PACKAGES=()

usage() {
  cat <<'EOF'
Usage: scripts/publish.sh [options]

Publishes packages in the bloc_arch_flow Pub Workspace in dependency order:
  1. bloc_arch_flow (pure Dart)
  2. flutter_bloc_arch_flow (Flutter)

Options:
  --dry-run             Run pub publish --dry-run (default)
  --publish             Actually publish packages to pub.dev
  --package <name>      Target a specific package (repeatable)
  --tag                 Create annotated git tags (<pkg>-v<version>) after publish
  --push                Push current branch and tags (`git push origin <branch> --follow-tags`) after publish
  --skip-checks         Skip format, analyze, and test pre-flight checks
  -y, --yes             Skip confirmation prompt before publishing
  -h, --help            Show this help message

Examples:
  scripts/publish.sh
  scripts/publish.sh --package bloc_arch_flow
  scripts/publish.sh --publish --tag --push
EOF
}

log() {
  printf '\n[%s] %s\n' "$(date '+%H:%M:%S')" "$1"
}

die() {
  printf 'Error: %s\n' "$1" >&2
  exit 1
}

read_version() {
  local pubspec="$1"
  awk '/^version:[[:space:]]*/ { print $2; exit }' "$pubspec"
}

validate_package_name() {
  local candidate="$1"
  for pkg in "${ALL_PACKAGES[@]}"; do
    if [[ "$pkg" == "$candidate" ]]; then
      return 0
    fi
  done
  die "Unknown package '$candidate'. Valid packages: ${ALL_PACKAGES[*]}"
}

publish_cmd_for() {
  local pkg="$1"
  if [[ "$pkg" == "bloc_arch_flow" ]]; then
    echo "dart"
  else
    echo "flutter"
  fi
}

wait_for_pub_dev_index() {
  local pkg="$1"
  local version="$2"
  local max_attempts=12
  local attempt=1

  log "Waiting for $pkg ($version) to be indexed on pub.dev..."
  while [[ $attempt -le $max_attempts ]]; do
    if command -v curl >/dev/null 2>&1; then
      if curl -sf "https://pub.dev/api/packages/${pkg}" | grep -q "\"version\":\"${version}\""; then
        log "$pkg ($version) is now live on pub.dev."
        return 0
      fi
    fi
    sleep 5
    attempt=$((attempt + 1))
  done
  log "Proceeding after wait; pub.dev index check timed out for $pkg ($version)."
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run)
      MODE="dry-run"
      shift
      ;;
    --publish)
      MODE="publish"
      shift
      ;;
    --package)
      [[ $# -ge 2 ]] || die "--package requires a package name."
      validate_package_name "$2"
      TARGET_PACKAGES+=("$2")
      shift 2
      ;;
    --tag)
      CREATE_TAGS=true
      shift
      ;;
    --push)
      PUSH_REMOTE=true
      shift
      ;;
    --skip-checks)
      SKIP_CHECKS=true
      shift
      ;;
    -y|--yes)
      AUTO_YES=true
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      die "Unknown argument: $1 (use --help for usage)"
      ;;
  esac
done

if [[ ${#TARGET_PACKAGES[@]} -eq 0 ]]; then
  TARGET_PACKAGES=("${ALL_PACKAGES[@]}")
fi

cd "$ROOT_DIR"

if [[ "$MODE" == "publish" ]]; then
  if [[ -n "$(git status --porcelain)" ]]; then
    die "Git working tree is dirty. Commit or stash changes before publishing."
  fi

  if [[ "$AUTO_YES" == false ]]; then
    printf '\nAbout to publish to pub.dev: %s\n' "${TARGET_PACKAGES[*]}"
    read -r -p "Continue? (y/N): " confirm
    if [[ "$confirm" != "y" && "$confirm" != "Y" ]]; then
      log "Aborted."
      exit 0
    fi
  fi
fi

if [[ "$SKIP_CHECKS" == false ]]; then
  log "Running workspace pre-flight checks"
  flutter pub get
  dart format --output=none --set-exit-if-changed \
    packages/bloc_arch_flow/lib \
    packages/bloc_arch_flow/test \
    packages/bloc_arch_flow/example \
    packages/flutter_bloc_arch_flow/lib \
    packages/flutter_bloc_arch_flow/test \
    packages/flutter_bloc_arch_flow/example \
    example/lib \
    example/test

  for pkg in "${TARGET_PACKAGES[@]}"; do
    log "Analyzing and testing $pkg"
    (cd "$ROOT_DIR/packages/$pkg" && dart analyze --fatal-infos --fatal-warnings)
    if [[ "$pkg" == "bloc_arch_flow" ]]; then
      (cd "$ROOT_DIR/packages/$pkg" && dart test)
    else
      (cd "$ROOT_DIR/packages/$pkg" && flutter test)
    fi
  done

  log "Analyzing and testing example"
  (cd "$ROOT_DIR/example" && dart analyze --fatal-infos --fatal-warnings && flutter test)
fi

total_targets=${#TARGET_PACKAGES[@]}
current_index=0

for pkg in "${TARGET_PACKAGES[@]}"; do
  current_index=$((current_index + 1))
  pkg_dir="$ROOT_DIR/packages/$pkg"
  version="$(read_version "$pkg_dir/pubspec.yaml")"
  [[ -n "$version" ]] || die "Could not read version from $pkg_dir/pubspec.yaml"
  pub_tool="$(publish_cmd_for "$pkg")"

  if [[ "$MODE" == "dry-run" ]]; then
    log "Dry-run publish: $pkg ($version)"
    (cd "$pkg_dir" && "$pub_tool" pub publish --dry-run)
  else
    log "Publishing $pkg ($version) to pub.dev"
    set +e
    publish_output="$(cd "$pkg_dir" && "$pub_tool" pub publish --force 2>&1)"
    publish_status=$?
    set -e
    printf '%s\n' "$publish_output"

    published_now=false
    if [[ $publish_status -eq 0 ]]; then
      published_now=true
    elif [[ "$publish_output" == *"already exists"* ]]; then
      log "$pkg ($version) already exists on pub.dev; skipping."
    else
      die "Failed to publish $pkg ($version) (exit code $publish_status)."
    fi

    if [[ "$CREATE_TAGS" == true ]]; then
      tag_name="${pkg}-v${version}"
      if git rev-parse "$tag_name" >/dev/null 2>&1; then
        log "Tag $tag_name already exists; skipping."
      else
        git tag -a "$tag_name" -m "Release $pkg $version"
        log "Created tag $tag_name"
      fi
    fi

    if [[ "$published_now" == true && $current_index -lt $total_targets ]]; then
      wait_for_pub_dev_index "$pkg" "$version"
    fi
  fi
done

if [[ "$MODE" == "publish" && "$PUSH_REMOTE" == true ]]; then
  branch="$(git rev-parse --abbrev-ref HEAD)"
  log "Pushing $branch and tags to origin"
  git push origin "$branch" --follow-tags
fi

log "Completed ($MODE) for: ${TARGET_PACKAGES[*]}"
