#!/usr/bin/env bash
# Installs the debug adapters that have no Homebrew formula or apt package.
# Requires `curl`, `tar`, `unzip`, and `uv`. Delve and lldb-dap come from the
# platform setup scripts.

set -euo pipefail

js_debug_version=1.151.0
js_debug_sha256=e106f4b93e28240a6d02587709c9b243b866f0fa4a2db3fc44d6e7f69bef27d4
java_debug_version=0.53.1
lua_debug_version=0.3.3

install_dir="${HOME}/.local/share/debug-adapters"

for command in curl tar unzip uv; do
  if ! command -v "$command" >/dev/null 2>&1; then
    echo "${command} is required." >&2
    exit 1
  fi
done

temp_dir="$(mktemp -d)"
trap 'rm -rf "$temp_dir"' EXIT

sha256() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | cut -d ' ' -f 1
  else
    shasum -a 256 "$1" | cut -d ' ' -f 1
  fi
}

download() {
  curl --fail --location --retry 3 --silent --show-error "$1" --output "$2"
}

mkdir -p "$install_dir"

# JavaScript and TypeScript
js_archive="${temp_dir}/js-debug.tar.gz"
download \
  "https://github.com/microsoft/vscode-js-debug/releases/download/v${js_debug_version}/js-debug-dap-v${js_debug_version}.tar.gz" \
  "$js_archive"
if [[ "$(sha256 "$js_archive")" != "$js_debug_sha256" ]]; then
  echo "Checksum mismatch for js-debug." >&2
  exit 1
fi
rm -rf "${install_dir}/js-debug"
tar -xzf "$js_archive" -C "$install_dir"

# Java, loaded by JDTLS
java_url="https://repo1.maven.org/maven2/com/microsoft/java/com.microsoft.java.debug.plugin/${java_debug_version}"
java_jar="com.microsoft.java.debug.plugin-${java_debug_version}.jar"
download "${java_url}/${java_jar}" "${temp_dir}/${java_jar}"
rm -rf "${install_dir}/java-debug"
mkdir -p "${install_dir}/java-debug"
mv "${temp_dir}/${java_jar}" "${install_dir}/java-debug/"

# Lua
lua_archive="${temp_dir}/local-lua-debugger.zip"
download \
  "https://open-vsx.org/api/tomblind/local-lua-debugger-vscode/${lua_debug_version}/file/tomblind.local-lua-debugger-vscode-${lua_debug_version}.vsix" \
  "$lua_archive"
unzip -q "$lua_archive" 'extension/*' -d "${temp_dir}/lua"
# Lua 5.5 makes loop variables constant, and the debugger assigns to one.
lua_debugger="${temp_dir}/lua/extension/debugger/lldebugger.lua"
sed 's/^\( *\)path = Path\.format(path) \.\. Path\.separator$/\1local path = Path.format(path) .. Path.separator/' \
  "$lua_debugger" > "${lua_debugger}.patched"
mv "${lua_debugger}.patched" "$lua_debugger"
rm -rf "${install_dir}/local-lua-debugger"
mv "${temp_dir}/lua/extension" "${install_dir}/local-lua-debugger"

# Python
uv tool install --upgrade debugpy

echo "Debug adapters installed. Restart Neovim to use them."
