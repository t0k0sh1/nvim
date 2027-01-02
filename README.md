# Neovim configuration

## Setup

The setup scripts install the runtimes, language servers, formatters, linters,
and test tools used by this configuration.

### macOS

Install Homebrew first, then run:

```sh
./scripts/install-macos.sh
```

Most tools previously installed through Nix are installed with Homebrew. Rust
uses rustup so projects can select their toolchain. Lombok is downloaded from
its official distribution because it does not have a Homebrew formula, and
LuaCov is installed through LuaRocks.

### Ubuntu

Run:

```sh
./scripts/install-ubuntu.sh
```

The script uses `apt-get` for system packages. Tools unavailable or too old in
Ubuntu's repositories are installed from their official distribution channels
into the user account. Add `~/.local/bin` to the shell `PATH` after setup.

### Java formatter (palantir-java-format)

Java files are formatted with `palantir-java-format`, which has no Homebrew
formula or apt package. Neither install script above sets it up, so run this on
each machine (macOS and Linux, requires `java` and `curl`):

```sh
./scripts/install-palantir-java-format.sh
```

The script downloads the jar and its runtime dependencies from Maven Central
into `~/.local/share/palantir-java-format/lib` and writes a wrapper to
`~/.local/bin/palantir-java-format`. Add `~/.local/bin` to the shell `PATH`.

- Set `PALANTIR_JAVA_FORMAT_VERSION` to install another release. Runtime
  dependency versions are pinned in the script, so check the release's POM
  when bumping the version.
- The wrapper passes the `--add-exports jdk.compiler/...` options the formatter
  needs on modern JDKs. A startup of about 0.3 seconds fits conform's
  1000 ms save timeout.
- A `NoClassDefFoundError` at startup means a dependency jar is missing from
  `lib`; rerun the script.

### Kotlin

`*.kt` files use JetBrains' `kotlin-lsp` (alpha) and the `kotlin` Tree-sitter
parser, and `<leader>cf` formats them with `ktlint`. `*.kts` files, including
`*.gradle.kts`, only get highlighting and formatting, because the language server
does not analyze them yet.

Kotlin files are not formatted on save, because `ktlint` can take longer than a
save may block.

The language server imports the Gradle or Maven project when it starts. The
first import downloads the project's dependencies, and completion and
diagnostics only work once it has finished.

On macOS, Gatekeeper blocks the server because JetBrains does not notarize it.
After installing or updating it, run `kotlin-lsp --help` and allow the blocked
file under System Settings → Privacy & Security. Repeat this for each file that
macOS reports.

### Gradle build scripts

`*.gradle` files (Groovy DSL) get completion, an outline, and syntax errors from
Microsoft's `gradle-language-server`. Kotlin DSL files (`*.gradle.kts`) are
covered by the Kotlin section above. Both setup scripts also run this script,
which builds the server from source and needs Java 17 or later and Node.js:

```sh
./scripts/install-gradle-language-server.sh
```

The server only talks over a named pipe, so the installed wrapper relays it to
stdio. Completing dependency coordinates sends the typed text to Maven Central.

`<leader>cf` formats with `npm-groovy-lint`. These files are not formatted on
save, because the first run takes several seconds to start a background server.

### Debug adapters

Both setup scripts also run `scripts/install-debug-adapters.sh`, which installs
the adapters without a Homebrew formula or apt package into
`~/.local/share/debug-adapters`, and `debugpy` with uv. Run it on its own to add
or update them:

```sh
./scripts/install-debug-adapters.sh
```

Go uses Delve. C++ and Rust use `lldb-dap`, which comes with Xcode or the
Command Line Tools on macOS.

### Verify the environment

Open Neovim in the project you want to inspect and run:

```vim
:checkhealth nvim_config
```

The report separates common editor tools, language servers, formatters and
linters, optional test and coverage tools, and dependencies detected for the
current project.

Tree-sitter parsers are not downloaded during startup. Install all parsers used
by this configuration when needed:

```vim
:TreeSitterInstallConfigured
```

Some test dependencies intentionally remain project-local so their versions
match the project. Examples include `pytest` and `pytest-cov` in a uv project,
Vitest and its coverage provider in a JavaScript project, GoogleTest in a CMake
project, and JaCoCo configured through a project's Gradle wrapper.

### Common Lisp

Common Lisp buffers (`lisp` filetype, including `.lisp`, `.lsp`, `.cl`, and
`.asd`) use CL-LSP and the `commonlisp` Tree-sitter parser.

The upstream [CL-LSP instructions](https://github.com/cxxxr/cl-lsp)
(`ros install lem-project/lem cxxxr/cl-lsp`) do not work on their own on macOS
(Apple Silicon) with the current Lem. Use these steps instead:

```sh
brew install roswell autoconf automake
export PATH="$HOME/.roswell/bin:$PATH"

# Lem's .asd needs qlot, and its packages need an ASDF newer than the
# 3.3.1 bundled with SBCL (define-package :local-nicknames).
ros install asdf
ros install qlot

# Quicklisp's cl+ssl does not support OpenSSL 4 (Homebrew's `openssl`);
# upstream does. Lem dependencies that are not in Quicklisp are cloned too.
mkdir -p ~/.roswell/local-projects/cl-plus-ssl ~/.roswell/local-projects/lem-project
git clone --depth 1 https://github.com/cl-plus-ssl/cl-plus-ssl.git \
  ~/.roswell/local-projects/cl-plus-ssl/cl-plus-ssl
git clone --depth 1 https://github.com/lem-project/micros.git \
  ~/.roswell/local-projects/lem-project/micros
git clone --depth 1 https://github.com/lem-project/lem-mailbox.git \
  ~/.roswell/local-projects/lem-project/lem-mailbox
ros -e '(ql:register-local-projects)'

# Quicklisp's async-process ships no prebuilt macOS library: build it and
# put it where async-process looks for it.
ros -e '(ql-dist:ensure-installed (ql-dist:release "async-process"))'
src=$(ls -d ~/.roswell/lisp/quicklisp/dists/quicklisp/software/async-process-*)
build=$(mktemp -d)
cp -R "$src/" "$build" && make -C "$build"
mkdir -p "$src/static/$(uname -m)/darwin"
cp -L "$build/.libs/libasyncprocess.dylib" "$src/static/$(uname -m)/darwin/"

ros install lem-project/lem cxxxr/cl-lsp
```

Add `export PATH="$HOME/.roswell/bin:$PATH"` to your shell configuration so
Neovim can find `cl-lsp`. During `ros install`, Lem prints "compilation unit
aborted" for `lem.asd` (line 340); it is harmless, as that system builds the
Lem app, which CL-LSP does not use. The first start compiles Lem and takes a
few minutes; later starts take a few seconds. Updating the Quicklisp dist can
install a new async-process directory without the library; rebuild it if
`cl-lsp` then fails to load `libasyncprocess.dylib`.
The macOS and Ubuntu setup scripts do not install Roswell or CL-LSP.
Restart Neovim and run `:TreeSitterInstallConfigured` to install the parser,
then open a Common Lisp file. `:checkhealth nvim_config` checks the language
server executable and parser. CL-LSP is enabled for Git projects and standalone
files; `:checkhealth vim.lsp` shows whether it attached.

### Ansible

Ansible files use `ansible-language-server`, which also reports `ansible-lint`
findings, and are formatted like other YAML files. A YAML file counts as Ansible
when it is in one of these places:

- a `playbooks`, `group_vars`, or `host_vars` directory
- the `tasks`, `handlers`, `defaults`, `vars`, or `meta` directory of a role
  under `roles`
- a project with `ansible.cfg` or `.ansible-lint`, if the file contains `hosts:`
  or `import_playbook:` in its first 100 lines

Use `:set filetype=yaml.ansible` for other files.

### SQL

`*.sql` files are treated as PostgreSQL. `postgres-language-server` reports
syntax errors and risky statements, such as a `DELETE` without `WHERE`, and
`pg_format` formats the files. Projects need no configuration file.

The language server never connects to a database, so completion, hover, and type
checking are not available.

### LaTeX

LaTeX editing uses vimtex for compiling, viewing and syntax, and `texlab` for
completion and diagnostics. The setup scripts install `texlab`, and vimtex
compiles with `latexmk`.

On Ubuntu, the setup script installs `latexmk` with apt, which also installs
TeX Live's LaTeX base packages; add more `texlive-*` packages as documents need
them. It also installs Zathura, which vimtex uses as the PDF viewer; forward
and inverse search work without setup. On Wayland, vimtex uses the
`zathura_simple` variant because `xdotool` only works on X11.

On macOS, install a TeX distribution separately, such as MacTeX or BasicTeX.
BasicTeX does not include `latexmk`. The macOS setup script installs it with
`tlmgr` (using `sudo`) when a TeX distribution is present; otherwise install it
after the distribution:

```sh
sudo tlmgr install latexmk
```

The macOS setup script installs Skim, and vimtex opens PDFs in it when
`/Applications/Skim.app` exists; otherwise it uses the system's default PDF
viewer. Forward search (`<leader>xv`) works without setup. For inverse search
(Cmd+Shift+click in the PDF), open Skim's Settings → Sync and set Preset to
`Custom`, Command to `nvim`, and Arguments to
`--headless -c "VimtexInverseSearch %line '%file'"`.

Use `% !TeX program = lualatex` at the top of a file to choose another engine.

`.tex` buffers use vimtex's syntax highlighting instead of Tree-sitter, because
vimtex relies on it to detect math and to conceal. The `latex` Tree-sitter
parser is still installed so math in Markdown is highlighted.

### TypeScript versions

The TypeScript language server is selected from the project's local `tsc`:

- TypeScript 7 and later use the native `tsc --lsp --stdio` server.
- TypeScript 6 and earlier use `typescript-language-server` and `tsserver`.

Only one server is started. Projects using TypeScript 7 with `typescript-eslint`
also need the TypeScript 6 compatibility API. `examples/typescript` demonstrates
that alias configuration, while `examples/typescript6` exercises the legacy
server. `:checkhealth nvim_config` reports the selected editor backend and warns
when project dependencies have not been installed.

## Keymaps

`<leader>` is the Space key. Leader mappings can also be discovered through
which-key by pressing Space and waiting for the menu.

### General

| Key | Mode | Action |
| --- | --- | --- |
| `<leader>w` | Normal | Save the current file if it has changed |
| `<leader>qq` | Normal | Quit the current window |
| `<leader>Q` | Normal | Quit Neovim without saving |
| `<leader><leader>` | Normal | Jump to a visible word |
| `<F12>` | Normal, Insert | Enable or disable Copilot suggestions |

The statusline shows ` COPILOT` while Copilot is enabled and hides it while
suggestions are disabled. LSP features and the rest of the editor remain
unchanged.

### Toggles

| Key | Mode | Action |
| --- | --- | --- |
| `<leader>uh` | Normal | Inlay hints, when supported by the LSP server |
| `<leader>uk` | Normal | On-screen display of pressed keys |
| `<leader>ul` | Normal | Diagnostic messages below the affected lines |
| `<leader>us` | Normal | Spell checking in the current window |
| `<leader>uu` | Normal | Undo tree and diff on the left; `<CR>` in the tree restores the selected state |
| `<leader>uw` | Normal | Line wrapping in the current window |

### Sessions

Open files and window layouts are saved per directory and Git branch when Neovim
exits. Sessions are restored only on request, and the terminal is not included.

| Key | Mode | Action |
| --- | --- | --- |
| `<leader>qs` | Normal | Restore the session for the current directory |
| `<leader>ql` | Normal | Restore the last saved session |
| `<leader>qd` | Normal | Do not save the current session on exit |

### Buffers

| Key | Mode | Action |
| --- | --- | --- |
| `<S-h>` | Normal | Go to the previous buffer |
| `<S-l>` | Normal | Go to the next buffer |
| `<leader>bc` | Normal | Close the current buffer and keep its windows open |
| `<leader>bo` | Normal | Close other buffers except pinned, unsaved, and terminal buffers |
| `<leader>bP` | Normal | Pin or unpin the current buffer |

### Terminal

The terminal opens in a bottom split at the current project root. Hiding it
keeps the shell and running processes alive, while its unlisted buffer stays out
of buffer navigation and Telescope results.

| Key | Mode | Action |
| --- | --- | --- |
| `<C-\>` | Normal, Terminal | Show or hide the persistent terminal |
| `<Esc>` | Terminal | Leave Terminal mode without hiding the terminal |
| `<C-h>` | Normal, Terminal | Move to the window on the left |
| `<C-j>` | Normal, Terminal | Move to the window below |
| `<C-k>` | Normal, Terminal | Move to the window above |
| `<C-l>` | Normal, Terminal | Move to the window on the right |

In Terminal mode, a directional Ctrl key is sent to the shell normally when
there is no window in that direction. This preserves terminal controls such as
`<C-l>` for clearing the screen when no right-hand split exists.

### Find

| Key | Mode | Action |
| --- | --- | --- |
| `<leader>ff` | Normal | Find project files |
| `<leader>fg` | Normal | Search text in project files |
| `<leader>fw` | Normal | Search project files for the word under the cursor |
| `<leader>fr` | Normal | Resume the last search |
| `<leader>fb` | Normal | Find an open buffer; pinned buffers are marked |
| `<leader>fd` | Normal | Show diagnostics in the current buffer |
| `<leader>fk` | Normal | Find a keymap by key or description; `<CR>` runs it |

### LSP and code actions

These mappings are available when an LSP server is attached to the buffer.

| Key | Mode | Action |
| --- | --- | --- |
| `<leader>ca` | Normal, Visual | Show available code actions |
| `<leader>ci` | Normal | Organize imports |
| `<leader>cl` | Normal | Show or hide definitions, references, and other LSP locations for the symbol under the cursor |
| `<leader>cq` | Normal | Apply a Quick Fix |
| `<leader>cr` | Normal | Rename the symbol under the cursor |
| `<leader>cs` | Normal | Show or hide the symbol outline of the current file |

### Formatting

Files are also formatted on save, except Gradle build scripts and Kotlin.

| Key | Mode | Action |
| --- | --- | --- |
| `<leader>cf` | Normal, Visual | Format the current file or the selection |

### Diagnostics

The `<leader>cD` and `<leader>cb` lists stay open while you fix the reported problems. They contain only files
that an LSP server or linter has already checked.

| Key | Mode | Action |
| --- | --- | --- |
| `<leader>cd` | Normal | Show the diagnostics on the current line |
| `<leader>cD` | Normal | Show or hide diagnostics for all checked files |
| `<leader>cb` | Normal | Show or hide diagnostics for the current buffer |

### Tests and coverage

| Key | Mode | Action |
| --- | --- | --- |
| `<leader>ra` | Normal | Run tests in the current file |
| `<leader>rc` | Normal | Turn coverage mode on or off |
| `<leader>rC` | Normal | Show the coverage summary |
| `<leader>rd` | Normal | Run and debug the nearest test |
| `<leader>rl` | Normal | Run the previous test again |
| `<leader>ro` | Normal | Show output for the nearest test |
| `<leader>rp` | Normal | Switch between implementation and test files |
| `<leader>rs` | Normal | Stop the nearest test run |
| `<leader>rS` | Normal | Toggle the test summary |
| `<leader>rt` | Normal | Run the nearest test |
| `<leader>rw` | Normal | Start or stop watching tests in the current file |

Turning coverage mode on runs the tests with coverage and highlights the result.
The statusline shows `COVERAGE (running)` during the run and `COVERAGE` while
the result is displayed. Editing the code makes the result stale, so it turns
the mode off; press `<leader>rc` again to measure the new code.

### Debugging

`<leader>rd` runs the nearest test under nvim-dap. Set a breakpoint first; once
the test stops there, use the keys below. Debugging works for C++, Go, Java, Lua,
Python, Rust, and Vitest. The Bun test adapter does not support it.

| Key | Mode | Action |
| --- | --- | --- |
| `<leader>db` | Normal | Set or remove a breakpoint on the current line |
| `<leader>dB` | Normal | Set a breakpoint with a condition |
| `<leader>dc` | Normal | Continue, or start a configuration from the project's `.vscode/launch.json` |
| `<leader>di` | Normal | Step into |
| `<leader>do` | Normal | Step over |
| `<leader>dO` | Normal | Step out |
| `<leader>dr` | Normal | Show or hide the debugger REPL |
| `<leader>dt` | Normal | Terminate the debug session |
| `<leader>du` | Normal | Show or hide the debug UI |

### Markdown

| Key | Mode | Action |
| --- | --- | --- |
| `<leader>mp` | Normal | Toggle the browser preview for the current Markdown or Quarkdown file |
| `<leader>mr` | Normal | Toggle formatted Markdown inside Neovim |

Mermaid diagrams also appear below their code blocks in terminals that support
the Kitty graphics protocol, such as Ghostty, Kitty and Rex. This needs `mmdc`
and ImageMagick, which the setup scripts install. On macOS, `mmdc` also needs
Google Chrome in `/Applications`. `<leader>mr` does not hide the diagrams.

### Quarkdown

`.qd` files get completion and hover documentation from `quarkdown
language-server`. It reports no diagnostics; errors such as an unknown function
appear in the preview.

`<leader>mp` starts `quarkdown compile --preview --watch`, which refreshes the
browser after each save. Pressing it again, deleting the buffer or quitting
Neovim stops it. The preview's output is temporary; to keep a PDF, run
`quarkdown compile file.qd --pdf`.

The macOS setup script installs Quarkdown. On Ubuntu, install it separately; see
the [Quarkdown repository](https://github.com/iamgio/quarkdown).

### LaTeX

vimtex's mappings use `<leader>x` instead of the default
`<localleader>l`. Only the most used ones are listed; see `:help
vimtex-default-mappings` for the rest.

| Key | Mode | Action |
| --- | --- | --- |
| `<leader>xl` | Normal | Start or stop continuous compilation |
| `<leader>xv` | Normal | Open the PDF at the cursor position |
| `<leader>xk` | Normal | Stop compilation |
| `<leader>xe` | Normal | Show errors and warnings |
| `<leader>xc` | Normal | Remove auxiliary files |
| `<leader>xt` | Normal | Open the table of contents |

### Git

| Key | Mode | Action |
| --- | --- | --- |
| `<leader>gb` | Normal | List branches; `<CR>` checks out the selected branch |
| `<leader>gc` | Normal | List commits; `<CR>` opens the changes of the selected commit in the diff view |
| `<leader>gd` | Normal | Compare the working tree with the index side by side |
| `<leader>gD` | Normal | Review the changes committed since the merge base with `main` |
| `<leader>gg` | Normal | Open the Neogit status view |
| `<leader>gh` | Normal | Show the history of the current file |
| `<leader>gq` | Normal | Close the diff view or file history |
| `<leader>gs` | Normal | List changed files; `u` stages or unstages the selected file, `i` starts filtering |
| `<leader>hb` | Normal | Show blame information for the current line |
| `<leader>hB` | Normal | Show or hide blame at the end of the current line |
| `<leader>hd` | Normal | Compare the current file with the index |
| `<leader>hD` | Normal | Compare the current file with the latest commit |
| `<leader>hi` | Normal | Preview the hunk at the cursor inline |
| `<leader>hp` | Normal | Preview the hunk at the cursor in a popup |
| `<leader>hr` | Normal, Visual | Reset the current hunk or selected lines |
| `<leader>hR` | Normal | Reset all unstaged changes in the current file |
| `<leader>hu` | Normal, Visual | Stage the current hunk or selected lines; unstage if already staged |
| `<leader>hU` | Normal | Stage the current file; unstage it if nothing is left to stage |

In the Neogit status view (`?` lists every key):

| Key | Mode | Action |
| --- | --- | --- |
| `<Tab>` | Normal | Expand or collapse the section or file |
| `s` / `u` | Normal, Visual | Stage / unstage the file, hunk, or selected lines |
| `c` `c` | Normal | Commit the staged changes |
| `c` `f` | Normal | Create a fixup commit |
| `r` `i` | Normal | Rebase interactively, starting from the commit at the cursor |
| `r` `f` | Normal | Autosquash fixup commits |

In the rebase todo list, `p`, `r`, `s`, `f`, and `d` set the action for a
commit, and `gk` / `gj` move it. In both the todo list and the commit message,
`<C-c><C-c>` submits and `<C-c><C-k>` aborts.

### LSP navigation

These mappings are available when an LSP server is attached to the buffer.

| Key | Mode | Action |
| --- | --- | --- |
| `gd` | Normal | Go to definition, including CSS classes used in HTML/JSX/TSX |
| `gD` | Normal | Go to declaration |
| `gi` | Normal | Go to implementation |
| `grr` | Normal | Show references |
| `K` | Normal | Show documentation for the symbol under the cursor |
| `<C-k>` | Insert | Show signature help |

### Jump history

Definition jumps made with `gd` are recorded in Neovim's jump list. These keys
work like Back and Forward in a browser.

| Key | Mode | Action |
| --- | --- | --- |
| `<C-o>` | Normal | Go back to an older cursor position |
| `<C-i>` | Normal | Go forward to a newer cursor position |

Depending on the terminal, `<C-i>` and `<Tab>` may be treated as the same key.

### Diagnostics and Git changes

| Key | Mode | Action |
| --- | --- | --- |
| `[d` | Normal | Go to the previous diagnostic and show its message |
| `]d` | Normal | Go to the next diagnostic and show its message |
| `[h` | Normal | Go to the previous Git hunk |
| `]h` | Normal | Go to the next Git hunk |

### Search

| Key | Mode | Action |
| --- | --- | --- |
| `n` | Normal | Go to the next search match and center it |
| `N` | Normal | Go to the previous search match and center it |
| `<leader>*` | Normal | Highlight the word under the cursor without jumping |
| `<Esc>` | Normal | Clear search highlighting |

### Comments

The `gc` operator uses the comment syntax for the current file type. Repeating
the same operation removes the comment.

| Key | Mode | Action |
| --- | --- | --- |
| `gcc` | Normal | Toggle the comment on the current line |
| `gc{motion}` | Normal | Toggle comments over a motion, for example `gcap` for a paragraph |
| `gc` | Visual | Toggle comments on the selection |

### Editing

| Key | Mode | Action |
| --- | --- | --- |
| `x` | Normal | Delete a character without copying it |
| `+` | Normal | Increment the number under the cursor |
| `-` | Normal | Decrement the number under the cursor |
| `<C-a>` | Normal | Select the entire buffer |
| `<` | Visual | Unindent and keep the selection |
| `>` | Visual | Indent and keep the selection |
| `<Esc>` | Terminal | Leave Terminal mode |

### Completion

| Key | Mode | Action |
| --- | --- | --- |
| `<Tab>` | Insert | Accept a Copilot suggestion, jump to the next snippet field, or insert a tab |
| `<C-l>` | Insert | Accept the next word of a Copilot suggestion |
| `<C-j>` | Insert | Accept the next line of a Copilot suggestion |
