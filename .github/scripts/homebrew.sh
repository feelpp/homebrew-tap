#!/usr/bin/env bash
# Run only on the disposable macOS runners in the tap workflow.
set -euo pipefail

setup() {
  : "${GITHUB_WORKSPACE:?Run setup in the Homebrew workflow}"
  test "$(uname -m)" = arm64
  brew update
  local tap
  tap="$(brew --repository)/Library/Taps/feelpp/homebrew-tap"
  mkdir -p "$(dirname "$tap")"
  ln -s "$GITHUB_WORKSPACE" "$tap"
  if brew help trust >/dev/null 2>&1; then brew trust --formula "$FORMULA"; fi
  test "$(brew --repository feelpp/tap)/Formula/feelpp.rb" -ef Formula/feelpp.rb
  brew info --formula "$FORMULA"

  # Serial HDF5 can be linked at the same paths as hdf5-mpi on the hosted image.
  if brew list --versions hdf5 >/dev/null; then brew unlink hdf5; fi
}

measure_install() {
  local usage="$RUNNER_TEMP/install.time"
  LC_ALL=C /usr/bin/time -l -o "$usage" brew install "$@"
  awk '
    $2 == "real" { seconds = $1 }
    /maximum resident set size/ { rss = $1 }
    END {
      if (seconds == "" || rss <= 0) exit 1
      printf "Install time: %s s. Maximum resident set size: %s bytes.\n", seconds, rss
    }
  ' "$usage" | tee -a "$GITHUB_STEP_SUMMARY"
}

bottle_path() {
  local files=("$RUNNER_TEMP"/bottle/*.bottle.tar.gz)
  if [[ ${#files[@]} != 1 || ! -f "${files[0]}" || -L "${files[0]}" ||
        ${files[0]##*/} != feelpp--*.arm64_tahoe.bottle.tar.gz ]]; then
    echo "Expected one Feel++ bottle for macOS 26 on Apple Silicon." >&2
    return 1
  fi
  printf '%s\n' "${files[0]}"
}

case "$1" in
  setup)
    setup
    ;;
  build)
    measure_install --build-bottle "$FORMULA"
    ;;
  bottle)
    mkdir "$RUNNER_TEMP/bottle"
    cd "$RUNNER_TEMP/bottle"
    # This job produces a temporary test artifact for the current source release.
    brew bottle --no-rebuild "$FORMULA"
    bottle="$(bottle_path)"
    digest="$(shasum -a 256 "$bottle" | awk '{print $1}')"
    echo "sha256=$digest" >> "$GITHUB_OUTPUT"
    size="$(stat -f %z "$bottle")"
    echo "Bottle: ${bottle##*/} ($size bytes), SHA-256 $digest" | tee -a "$GITHUB_STEP_SUMMARY"
    ;;
  pour)
    bottle="$(bottle_path)"
    printf '%s  %s\n' "${EXPECTED_SHA256:?Missing bottle checksum}" "$bottle" | shasum -a 256 --check
    cellar="$(brew --cellar "$FORMULA")"
    if [[ -e "$cellar" ]]; then
      echo "Expected a clean runner, found $cellar." >&2
      exit 1
    fi
    measure_install "$bottle"
    # A source build with --build-bottle also sets built_as_bottle.
    prefix="$(brew --prefix "$FORMULA")"
    if ! jq -e --arg tap "${FORMULA%/*}" '.source.tap == $tap and .poured_from_bottle == true' \
      "$prefix/INSTALL_RECEIPT.json" >/dev/null; then
      echo "Homebrew did not pour the expected bottle from ${FORMULA%/*}." >&2
      exit 1
    fi
    ;;
  *)
    echo "Usage: $0 setup|build|bottle|pour" >&2
    exit 2
    ;;
esac
