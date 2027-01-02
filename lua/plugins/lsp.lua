if vim.lsp.config then
  -- Explicitly enable and setup servers installed on your system using Neovim 0.11+ API

  vim.lsp.config("*", {
    capabilities = require("core.lsp").client_capabilities(),
  })

  -- Lua
  vim.lsp.config("lua_ls", {
    settings = {
      Lua = {
        diagnostics = {
          -- Fix: 'undefined global vim'
          globals = { "vim" },
        },
      },
    },
  })

  -- Python
  vim.lsp.config("ty", {})

  -- JavaScript / TypeScript. TypeScript 7 ships a native LSP in tsc, while
  -- older projects continue to use typescript-language-server and tsserver.
  local typescript = require("core.typescript")
  vim.lsp.config("ts_ls", {
    root_dir = typescript.root_for("legacy"),
    settings = {
      typescript = {
        suggest = {
          -- Enable auto-imports in the completion list
          autoImports = true,
        },
      },
      javascript = {
        suggest = {
          autoImports = true,
        },
      },
    },
  })
  vim.lsp.config("ts_native", {
    cmd = function(dispatchers, config)
      local tsc = assert(typescript.compiler(config.root_dir), "TypeScript compiler not found")
      return vim.lsp.rpc.start({ tsc, "--lsp", "--stdio" }, dispatchers)
    end,
    filetypes = {
      "javascript",
      "javascriptreact",
      "typescript",
      "typescriptreact",
    },
    root_dir = typescript.root_for("native"),
  })

  -- HTML / CSS
  vim.lsp.config("html", {})
  vim.lsp.config("cssls", {})

  -- JSON / YAML / TOML
  vim.lsp.config("jsonls", {
    settings = {
      json = {
        schemas = require("schemastore").json.schemas(),
        validate = { enable = true },
      },
    },
  })
  vim.lsp.config("yamlls", {
    settings = {
      yaml = {
        schemaStore = {
          enable = false,
          url = "",
        },
        schemas = require("schemastore").yaml.schemas(),
      },
    },
  })
  vim.lsp.config("tombi", {})

  -- Ansible. ansible-language-server runs ansible-lint for diagnostics.
  vim.lsp.config("ansiblels", {
    settings = {
      ansible = {
        python = { interpreterPath = "python3" },
      },
    },
  })

  -- Shell Script
  vim.lsp.config("bashls", {})

  -- Markdown
  vim.lsp.config("marksman", {})

  -- Quarkdown
  vim.lsp.config("quarkdown", {
    cmd = { "quarkdown", "language-server" },
    filetypes = { "quarkdown" },
    root_markers = { ".git" },
  })

  -- Dockerfile / Docker Compose / Docker Bake
  vim.lsp.config("docker_language_server", {})

  -- Rust
  vim.lsp.config("rust_analyzer", {
    settings = {
      ["rust-analyzer"] = {
        -- Options for code completion and imports
        completion = {
          autoimport = {
            -- Enable auto-import suggestions in completions/actions
            enable = true,
          },
        },
        imports = {
          granularity = {
            -- Keep imports from the same crate in a single use statement
            group = "crate",
            enforce = true,
          },
          -- Separate standard library, external crate, and local imports
          group = {
            enable = true,
          },
        },
        -- Optional: Run `cargo check` on save to get live diagnostics
        checkOnSave = true,
        check = {
          command = "check",
        },
      },
    },
  })

  -- Go
  vim.lsp.config("gopls", {
    settings = {
      gopls = {
        -- Enable auto-import suggestions for unimported packages
        completeUnimported = true,

        -- Optional: Shows parameter names in function signatures (Inlay Hints)
        hints = {
          assignVariableTypes = true,
          compositeLiteralFields = true,
          functionTypeParameters = true,
        },
      },
    },
  })

  -- Gradle (Groovy DSL only)
  vim.lsp.config("gradle_ls", {
    -- Completion items carry this client-side command, which only VS Code implements.
    commands = { ["gradle.completion"] = function() end },
    root_dir = function(bufnr, on_dir)
      if not vim.api.nvim_buf_get_name(bufnr):match("%.gradle$") then
        return
      end
      on_dir(vim.fs.root(bufnr, { { "settings.gradle", "settings.gradle.kts", "gradlew" }, "build.gradle", ".git" }))
    end,
  })

  -- Kotlin. The kotlin-lsp command is a deprecated launcher next to bin/intellij-server.
  local kotlin_lsp = vim.fn.exepath("kotlin-lsp")
  if kotlin_lsp ~= "" then
    vim.lsp.config("kotlin_lsp", {
      cmd = { vim.fs.joinpath(vim.fs.dirname(vim.fn.resolve(kotlin_lsp)), "bin", "intellij-server"), "--stdio" },
    })
  end

  -- PostgreSQL. Without these settings the server connects to a database on localhost by default.
  vim.lsp.config("postgres_lsp", {
    root_markers = { "postgres-language-server.jsonc", ".git" },
    workspace_required = false,
    settings = { db = { disableConnection = true } },
  })

  -- C / C++
  vim.lsp.config("clangd", {})

  -- Common Lisp (installed separately with Roswell).
  vim.lsp.config("cl_lsp", {
    cmd = { "cl-lsp" },
    filetypes = { "lisp" },
    root_markers = { ".git" },
  })

  -- Prefer Biome over ESLint when the project has a Biome configuration.
  vim.lsp.config("biome", {})

  local oxlint_root_dir = vim.lsp.config.oxlint.root_dir
  vim.lsp.config("oxlint", {
    root_dir = function(bufnr, on_dir)
      if vim.fs.root(bufnr, { "biome.json", "biome.jsonc" }) then
        return
      end
      return oxlint_root_dir(bufnr, on_dir)
    end,
  })

  local eslint_root_dir = vim.lsp.config.eslint.root_dir
  vim.lsp.config("eslint", {
    root_dir = function(bufnr, on_dir)
      if vim.fs.root(bufnr, { "biome.json", "biome.jsonc" }) then
        return
      end
      return eslint_root_dir(bufnr, on_dir)
    end,
  })

  -- Ruff provides Python lint diagnostics; ty is the type checker.
  vim.lsp.config("ruff", {
    on_attach = function(client)
      client.server_capabilities.hoverProvider = false
    end,
  })

  -- Automatically enable all defined servers
  -- This will start the LSP when you open a matching file
  local servers = {
    "lua_ls",
    "ty",
    "ts_native",
    "ts_ls",
    "html",
    "cssls",
    "jsonls",
    "yamlls",
    "tombi",
    "ansiblels",
    "bashls",
    "marksman",
    "quarkdown",
    "texlab",
    "docker_language_server",
    "rust_analyzer",
    "gopls",
    "gradle_ls",
    "kotlin_lsp",
    "postgres_lsp",
    "clangd",
    "cl_lsp",
    "biome",
    "oxlint",
    "eslint",
    "ruff",
  }
  for _, server in ipairs(servers) do
    vim.lsp.enable(server)
  end
else
  vim.notify("vim.lsp.config is not available or nvim-lspconfig failed to load", vim.log.levels.WARN)
end
