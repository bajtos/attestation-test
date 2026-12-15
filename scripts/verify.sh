#!/usr/bin/env bash
# What a node would run: download the binary built from a commit and verify
# that this repository's build workflow built it from exactly that commit.
#
# Uses no GitHub token. The release assets are public, and gh verifies the
# attestation from the bundle on disk against a trusted root on disk.
#
#   scripts/verify.sh <commit sha> [amd64|arm64] [output dir]
set -euo pipefail

REPO=bajtos/attestation-test
SIGNER_WORKFLOW="$REPO/.github/workflows/build.yml"

die() {
  echo "ERROR: $*" >&2
  exit 1
}

commit="${1:-}"
arch="${2:-amd64}"
out_dir="${3:-$(mktemp -d)}"

[[ "$commit" =~ ^[0-9a-f]{40}$ ]] || die "usage: verify.sh <40-character commit sha> [amd64|arm64] [output dir]"
[[ "$arch" =~ ^(amd64|arm64)$ ]] || die "unknown architecture '$arch'"
command -v gh >/dev/null || die "gh is not installed"

binary="attestation-test-linux-$arch"
base="https://github.com/$REPO/releases/download/build-$commit"
mkdir -p "$out_dir/gh-config" "$out_dir/gh-cache"

# No login and no token, whatever the caller has.
run_gh() {
  env -u GH_TOKEN -u GITHUB_TOKEN -u GH_ENTERPRISE_TOKEN \
    GH_CONFIG_DIR="$out_dir/gh-config" XDG_CACHE_HOME="$out_dir/gh-cache" gh "$@"
}

for asset in "$binary" provenance.sigstore.jsonl; do
  curl --fail --silent --show-error --location --output "$out_dir/$asset" "$base/$asset" ||
    die "could not download $asset for $commit; has its build finished?"
done

# A node would keep this file and refresh it now and then: Sigstore rotates it.
trusted_root="${TRUSTED_ROOT:-$out_dir/trusted_root.jsonl}"
[ -s "$trusted_root" ] || run_gh attestation trusted-root >"$trusted_root" ||
  die "could not fetch the Sigstore trusted root"

run_gh attestation verify "$out_dir/$binary" \
  --repo "$REPO" \
  --signer-workflow "$SIGNER_WORKFLOW" \
  --source-digest "$commit" \
  --deny-self-hosted-runners \
  --bundle "$out_dir/provenance.sigstore.jsonl" \
  --custom-trusted-root "$trusted_root" ||
  die "$binary is not a build of $commit by $SIGNER_WORKFLOW"

echo "verified: $out_dir/$binary was built from $commit"
