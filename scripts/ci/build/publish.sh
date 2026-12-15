#!/usr/bin/env bash
# Publish dist/* as the immutable release build-<commit>.
#
#   GH_TOKEN, GITHUB_REPOSITORY  as GitHub Actions sets them
#   scripts/ci/build/publish.sh <commit sha> <dist dir>
#
# Safe to re-run. A commit that already has its release is left alone: the
# release is immutable, and a second one could only differ from it. A draft
# left by a run that died before publishing is removed first, because a draft
# does not reserve the tag and `gh release create` would add another beside it.
set -euo pipefail

commit="$1"
dist="$2"
tag="build-$commit"

published_at="$(gh api "repos/$GITHUB_REPOSITORY/releases/tags/$tag" --jq .published_at 2>/dev/null || true)"
if [ -n "$published_at" ]; then
  echo "$tag was published at $published_at; nothing to do"
  exit 0
fi

# Drafts are not found by tag. A leftover is recent, so the first page has it.
gh api "repos/$GITHUB_REPOSITORY/releases?per_page=100" \
  --jq ".[] | select(.draft and .tag_name == \"$tag\") | .id" |
  while read -r draft_id; do
    echo "removing leftover draft $draft_id of $tag"
    gh api --method DELETE "repos/$GITHUB_REPOSITORY/releases/$draft_id"
  done

# A draft first: an immutable release takes no assets once published.
gh release create "$tag" --draft --target "$commit" \
  --title "$tag" --notes "Built from $commit." "$dist"/*
gh release edit "$tag" --draft=false

immutable="$(gh api "repos/$GITHUB_REPOSITORY/releases/tags/$tag" --jq .immutable)"
[ "$immutable" = true ] || {
  echo "::error::$tag was published but is not immutable; is release immutability on for this repository?"
  exit 1
}
echo "published $tag"
