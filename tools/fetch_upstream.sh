#!/bin/sh
# Downloads the X-Ray plugin the tests run against into .upstream/
# (or $XRAY_UPSTREAM_DIR). XRAY_UPSTREAM_REF picks a branch or tag
# (default: the repository's default branch, i.e. the latest code).
set -eu
dir="${XRAY_UPSTREAM_DIR:-.upstream}"
url="${XRAY_UPSTREAM_URL:-https://github.com/ultimatejimmy/xray.koplugin}"
ref="${XRAY_UPSTREAM_REF:-}"
rm -rf "$dir"
if [ -n "$ref" ]; then
    git clone --quiet --depth 1 --branch "$ref" "$url" "$dir"
else
    git clone --quiet --depth 1 "$url" "$dir"
fi
version=$(sed -n 's/.*version *= *"\([^"]*\)".*/\1/p' "$dir/xray.koplugin/_meta.lua" | head -n1)
echo "X-Ray plugin $(git -C "$dir" rev-parse --short HEAD) (version ${version:-unknown}) in $dir/xray.koplugin"
