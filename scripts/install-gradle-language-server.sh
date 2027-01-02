#!/usr/bin/env bash
# Builds Microsoft's gradle-language-server from source and installs a
# `gradle-language-server` wrapper that runs it over stdio. Requires `curl`,
# `tar`, `node`, and Java 17 or later.

set -euo pipefail

version=3.19.0
commit=16485cf6cffb79711ab3cf685dff39e27b4a2044
install_dir="${HOME}/.local/share/gradle-language-server"
local_bin="${HOME}/.local/bin"
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

for command in curl tar node java; do
  if ! command -v "$command" >/dev/null 2>&1; then
    echo "${command} is required." >&2
    exit 1
  fi
done

temp_dir="$(mktemp -d)"
trap 'rm -rf "$temp_dir"' EXIT

curl --fail --location --retry 3 --silent --show-error \
  "https://codeload.github.com/microsoft/vscode-gradle/tar.gz/${commit}" \
  --output "${temp_dir}/source.tar.gz"
mkdir "${temp_dir}/source"
tar -xzf "${temp_dir}/source.tar.gz" -C "${temp_dir}/source" --strip-components=1

(cd "${temp_dir}/source" && ./gradlew --no-daemon --console=plain :gradle-language-server:installDist)

rm -rf "$install_dir"
mkdir -p "$install_dir" "$local_bin"
cp -R "${temp_dir}/source/gradle-language-server/build/install/gradle-language-server/." "$install_dir"
cp "${script_dir}/gradle-language-server.mjs" "${install_dir}/stdio-bridge.mjs"

cat > "${local_bin}/gradle-language-server" <<EOF
#!/bin/sh
exec node "${install_dir}/stdio-bridge.mjs" "${install_dir}/bin/gradle-language-server"
EOF
chmod +x "${local_bin}/gradle-language-server"

echo "Installed gradle-language-server ${version} to ${install_dir}"
echo "Wrapper: ${local_bin}/gradle-language-server (make sure it is on your PATH)"
