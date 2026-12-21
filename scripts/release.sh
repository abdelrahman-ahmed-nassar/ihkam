#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

BUMP_TYPE=""
EXPLICIT_VERSION=""
BUILD_IOS=false
BUILD_SPLIT=true
SKIP_CHECKS=false
GIT_COMMIT=false
CUSTOM_NOTES=""
MIN_BUILD=""

usage() {
  cat <<'EOF'
Usage: ./scripts/release.sh [options]

Automates local release preparation for Ihkam:
  1. Optionally bumps version in pubspec.yaml
  2. Runs flutter pub get and flutter analyze
  3. Builds release artifacts for all distribution channels into dist/v<version>/:
     - Universal APK  (Telegram)
     - Split APKs     (smaller per-ABI APKs for Telegram)
     - App Bundle     (.aab for Google Play Store)
     - iOS IPA        (--ios, for TestFlight / Apple App Store on macOS)
  4. Generates SHA256SUMS.txt and RELEASE_NOTES.txt

Options:
  --bump <patch|minor|major|build>  Bump version in pubspec.yaml before building
  --version <X.Y.Z+N>               Set an explicit version in pubspec.yaml
  --ios                             Also build iOS IPA (requires macOS + Xcode signing)
  --no-split                        Skip --split-per-abi APKs
  --skip-checks                     Skip flutter analyze
  --commit                          Commit pubspec.yaml bump and create git tag v<version>
  --notes <text>                    Custom release notes for version.json and RELEASE_NOTES.txt
  --min-build <N>                   Minimum supported build number for force-update (default: preserve existing)
  -h, --help                        Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --bump)
      BUMP_TYPE="${2:-}"
      shift 2
      ;;
    --version)
      EXPLICIT_VERSION="${2:-}"
      shift 2
      ;;
    --ios)
      BUILD_IOS=true
      shift
      ;;
    --no-split)
      BUILD_SPLIT=false
      shift
      ;;
    --skip-checks)
      SKIP_CHECKS=true
      shift
      ;;
    --commit)
      GIT_COMMIT=true
      shift
      ;;
    --notes)
      CUSTOM_NOTES="${2:-}"
      shift 2
      ;;
    --min-build)
      MIN_BUILD="${2:-}"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage
      exit 1
      ;;
  esac
done

if [[ ! -f "pubspec.yaml" ]]; then
  echo "Error: Run this script from the repository root (pubspec.yaml not found)." >&2
  exit 1
fi

if [[ ! -f "android/key.properties" ]]; then
  echo "Warning: android/key.properties not found. Release builds require upload/release signing." >&2
fi

CURRENT_VERSION="$(grep -E '^version:' pubspec.yaml | head -n 1 | awk '{print $2}' | tr -d '\r')"
if [[ -z "$CURRENT_VERSION" ]]; then
  echo "Error: Could not read version from pubspec.yaml." >&2
  exit 1
fi

update_pubspec_version() {
  local new_ver="$1"
  python3 - "$new_ver" <<'PY'
import pathlib, re, sys
new_ver = sys.argv[1]
p = pathlib.Path("pubspec.yaml")
text = p.read_text(encoding="utf-8")
updated, count = re.subn(r'^version:\s*[^\s]+', f'version: {new_ver}', text, count=1, flags=re.MULTILINE)
if count != 1:
    sys.exit("Failed to update version in pubspec.yaml")
p.write_text(updated, encoding="utf-8")
PY
}

if [[ -n "$EXPLICIT_VERSION" && -n "$BUMP_TYPE" ]]; then
  echo "Error: Use either --bump or --version, not both." >&2
  exit 1
fi

NEW_VERSION="$CURRENT_VERSION"

if [[ -n "$EXPLICIT_VERSION" ]]; then
  if [[ ! "$EXPLICIT_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+\+[0-9]+$ ]]; then
    echo "Error: --version must match X.Y.Z+N (e.g. 1.0.1+2)." >&2
    exit 1
  fi
  NEW_VERSION="$EXPLICIT_VERSION"
elif [[ -n "$BUMP_TYPE" ]]; then
  SEMVER="${CURRENT_VERSION%%+*}"
  BUILD_NUM="${CURRENT_VERSION##*+}"
  IFS='.' read -r MAJOR MINOR PATCH <<< "$SEMVER"
  case "$BUMP_TYPE" in
    major)
      MAJOR=$((MAJOR + 1)); MINOR=0; PATCH=0; BUILD_NUM=$((BUILD_NUM + 1))
      ;;
    minor)
      MINOR=$((MINOR + 1)); PATCH=0; BUILD_NUM=$((BUILD_NUM + 1))
      ;;
    patch)
      PATCH=$((PATCH + 1)); BUILD_NUM=$((BUILD_NUM + 1))
      ;;
    build)
      BUILD_NUM=$((BUILD_NUM + 1))
      ;;
    *)
      echo "Error: --bump must be one of: patch, minor, major, build" >&2
      exit 1
      ;;
  esac
  NEW_VERSION="${MAJOR}.${MINOR}.${PATCH}+${BUILD_NUM}"
fi

if [[ "$NEW_VERSION" != "$CURRENT_VERSION" ]]; then
  echo "==> Bumping version: $CURRENT_VERSION -> $NEW_VERSION"
  update_pubspec_version "$NEW_VERSION"
else
  echo "==> Using version: $NEW_VERSION"
fi

VERSION_NAME="${NEW_VERSION%%+*}"
OUT_DIR="dist/v${NEW_VERSION}"
mkdir -p "$OUT_DIR"

if [[ "$SKIP_CHECKS" == false ]]; then
  echo "==> Running pub get and analyze..."
  flutter pub get
  flutter analyze --no-pub --no-fatal-infos
fi

echo "==> Building universal Android APK..."
flutter build apk --release
cp "build/app/outputs/flutter-apk/app-release.apk" "${OUT_DIR}/Ihkam-v${NEW_VERSION}-universal.apk"

if [[ "$BUILD_SPLIT" == true ]]; then
  echo "==> Building split-per-ABI Android APKs..."
  flutter build apk --release --split-per-abi
  for abi in arm64-v8a armeabi-v7a x86_64; do
    src="build/app/outputs/flutter-apk/app-${abi}-release.apk"
    if [[ -f "$src" ]]; then
      cp "$src" "${OUT_DIR}/Ihkam-v${NEW_VERSION}-${abi}.apk"
    fi
  done
fi

echo "==> Building Android App Bundle (.aab) for Google Play..."
flutter build appbundle --release --dart-define=ENABLE_UPDATE_CHECK=false
cp "build/app/outputs/bundle/release/app-release.aab" "${OUT_DIR}/Ihkam-v${NEW_VERSION}.aab"

if [[ "$BUILD_IOS" == true ]]; then
  if [[ "$(uname -s)" != "Darwin" ]]; then
    echo "Error: --ios requires macOS." >&2
    exit 1
  fi
  echo "==> Building iOS IPA for TestFlight / App Store..."
  flutter build ipa --release --dart-define=ENABLE_UPDATE_CHECK=false
  IPA_FILE="$(find build/ios/ipa -maxdepth 1 -name '*.ipa' | head -n 1 || true)"
  if [[ -n "$IPA_FILE" ]]; then
    cp "$IPA_FILE" "${OUT_DIR}/Ihkam-v${NEW_VERSION}.ipa"
  else
    echo "Warning: No .ipa found in build/ios/ipa/." >&2
  fi
fi

echo "==> Generating SHA-256 checksums..."
(
  cd "$OUT_DIR"
  if command -v shasum >/dev/null 2>&1; then
    shasum -a 256 Ihkam-* > SHA256SUMS.txt
  else
    sha256sum Ihkam-* > SHA256SUMS.txt
  fi
)

echo "==> Generating release notes..."
LAST_TAG="$(git describe --tags --abbrev=0 2>/dev/null || true)"
{
  echo "Ihkam v${VERSION_NAME} (build ${NEW_VERSION##*+})"
  echo "=========================================="
  echo ""
  if [[ -n "$CUSTOM_NOTES" ]]; then
    printf "%s\n" "$CUSTOM_NOTES"
  elif [[ -n "$LAST_TAG" ]]; then
    echo "Changes since ${LAST_TAG}:"
    git log "${LAST_TAG}..HEAD" --pretty=format:"- %s" --no-merges
  else
    echo "Recent changes:"
    git log -n 10 --pretty=format:"- %s" --no-merges
  fi
  echo ""
  echo ""
  echo "Telegram install note:"
  echo "Tap the APK file -> Allow 'Install unknown apps' for Telegram if prompted -> Install."
} > "${OUT_DIR}/RELEASE_NOTES.txt"

echo "==> Updating landing/version.json..."
python3 - "$VERSION_NAME" "${NEW_VERSION##*+}" "$CUSTOM_NOTES" "$MIN_BUILD" <<'PY'
import json, pathlib, sys
version_name, build_num, custom_notes, min_build_arg = (
    sys.argv[1],
    int(sys.argv[2]),
    sys.argv[3].strip(),
    sys.argv[4].strip(),
)
p = pathlib.Path("landing/version.json")
existing = {}
if p.exists():
    try:
        existing = json.loads(p.read_text(encoding="utf-8"))
    except Exception:
        existing = {}
min_build = int(min_build_arg) if min_build_arg else int(existing.get("min_build", 0))
data = {
    "version": version_name,
    "build": build_num,
    "min_build": min_build,
    "update_url": "https://abdelrahman-ahmed-nassar.github.io/ihkam/#download",
    "notes": custom_notes or f"الإصدار {version_name} متوفر الآن للتحميل.",
}
p.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
PY

if [[ "$GIT_COMMIT" == true ]]; then
  echo "==> Committing version bump and tagging v${NEW_VERSION}..."
  if ! git diff --quiet pubspec.yaml landing/version.json; then
    git add pubspec.yaml landing/version.json
    git commit -m "chore(release): v${NEW_VERSION}"
  fi
  git tag -a "v${NEW_VERSION}" -m "Release v${NEW_VERSION}"
fi

echo ""
echo "=========================================="
echo "Release artifacts ready in: ${OUT_DIR}/"
echo "=========================================="
ls -lh "$OUT_DIR"
echo ""
echo "Where to upload:"
echo "  • Telegram           : Ihkam-v${NEW_VERSION}-arm64-v8a.apk (or -universal.apk)"
echo "  • Google Play Store  : Ihkam-v${NEW_VERSION}.aab"
if [[ "$BUILD_IOS" == true ]]; then
  echo "  • Apple App Store    : Ihkam-v${NEW_VERSION}.ipa (via Transporter or Xcode)"
fi
echo ""
echo "Open folder: open \"${OUT_DIR}\""
