#!/usr/bin/env bash
# Publishes every package under packages/ and plugins/ that is not private and whose version the registry does not
# have yet. pnpm packs each one, because only pnpm turns `workspace:*` into versions and applies `publishConfig`;
# npm publishes the tarball, because npm is what speaks trusted publishing (OIDC) to the registry.
#
# In the release workflow npm authenticates through GitHub's OIDC token and adds provenance. Extra arguments go to
# `npm publish`, for example `--dry-run`. Each published package prints a `New tag:` line, which changesets/action
# turns into a git tag and a GitHub release.
set -euo pipefail

out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT

for dir in packages/* plugins/*; do
  [ -f "$dir/package.json" ] || continue
  read -r name version private < <(node -p "const p = require('./$dir/package.json'); [p.name, p.version, p.private === true].join(' ')")
  if [ "$private" = true ]; then
    continue
  fi
  if npm view "$name@$version" version >/dev/null 2>&1; then
    echo "$name@$version is already on npm"
    continue
  fi
  tarball=$(cd "$dir" && pnpm pack --pack-destination "$out" | tail -n 1)
  npm publish "$tarball" --access public "$@"
  echo "New tag: $name@$version"
done
