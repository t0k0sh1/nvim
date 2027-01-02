#!/usr/bin/env bash

set -euo pipefail

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "This script supports macOS only." >&2
  exit 1
fi

if ! command -v brew >/dev/null 2>&1; then
  echo "Homebrew is required: https://brew.sh" >&2
  exit 1
fi

packages=(
  ansible
  ansible-language-server
  ansible-lint
  bash-language-server
  biome
  bun
  busted
  cargo-llvm-cov
  cargo-nextest
  cmake
  delve
  docker-language-server
  fd
  git
  go
  google-java-format
  googletest
  gopls
  imagemagick
  jdtls
  ktlint
  lua
  lua-language-server
  luarocks
  llvm@22
  marksman
  markdownlint-cli2
  mermaid-cli
  neovim
  neovim-remote
  ninja
  node
  openjdk@25
  oxlint
  pgformatter
  prettier
  prettierd
  python
  quarkdown-labs/quarkdown/quarkdown
  ripgrep
  ruff
  shellcheck
  shfmt
  stylua
  texlab
  tombi
  tree-sitter
  ty
  typescript-language-server
  uv
  vscode-langservers-extracted
  yaml-language-server
)

brew install "${packages[@]}"

# The first launch needs approval in System Settings; see README.
brew install --cask kotlin-lsp

# Skim is vimtex's PDF viewer with SyncTeX support.
brew install --cask skim

# vimtex compiles with latexmk, which BasicTeX does not include. The TeX
# distribution itself is left to the user, so skip this when it is missing.
tlmgr_bin="/Library/TeX/texbin/tlmgr"
if [[ -x "$tlmgr_bin" ]]; then
  if [[ ! -x /Library/TeX/texbin/latexmk ]]; then
    sudo "$tlmgr_bin" install latexmk
  fi
else
  echo "TeX distribution not found; install MacTeX or BasicTeX, then run: sudo tlmgr install latexmk" >&2
fi

# Rustup supports project-specific toolchains through rust-toolchain.toml.
if ! command -v rustup >/dev/null 2>&1; then
  curl --proto '=https' --tlsv1.2 --fail --silent --show-error https://sh.rustup.rs \
    | sh -s -- -y --profile default
fi
"${HOME}/.cargo/bin/rustup" toolchain install stable
"${HOME}/.cargo/bin/rustup" default stable
"${HOME}/.cargo/bin/rustup" component add rust-analyzer rustfmt

# LuaCov is not available as a Homebrew formula.
luarocks install --local luacov

# Project rules remain local, while global fallbacks keep linting available.
npm install --global eslint markuplint @markuplint/jsx-parser @markuplint/react-spec

# Formatter for Gradle build scripts.
npm install --global npm-groovy-lint

# The Homebrew build of 0.28.2 reports valid statements as syntax errors, because
# it links a libpg_query version that the server does not support.
npm install --global @postgres-language-server/cli

# Lombok is the only Nix-installed editor dependency without a Homebrew formula.
local_bin="${HOME}/.local/bin"
lombok_dir="${HOME}/.local/share/lombok"
mkdir -p "$local_bin" "$lombok_dir"
curl --fail --location --silent --show-error \
  https://projectlombok.org/downloads/lombok.jar \
  --output "${lombok_dir}/lombok.jar"
printf '#!/usr/bin/env bash\n# %s\nexec java -jar "%s" "$@"\n' \
  "${lombok_dir}/lombok.jar" "${lombok_dir}/lombok.jar" > "${local_bin}/lombok"
chmod +x "${local_bin}/lombok"

# Debug adapters without a Homebrew formula. lldb-dap ships with Xcode and the
# Command Line Tools.
"$(dirname "${BASH_SOURCE[0]}")/install-debug-adapters.sh"

# Gradle language server, built from source.
"$(dirname "${BASH_SOURCE[0]}")/install-gradle-language-server.sh"

echo
echo "Installation complete. Restart Neovim, then run :checkhealth nvim_config."
