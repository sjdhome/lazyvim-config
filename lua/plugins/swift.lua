-- Swift support for SwiftPM packages and standalone .swift files, shaped like a
-- LazyVim lang extra. Xcode app projects are out of scope: sourcekit-lsp would
-- need xcode-build-server and a per-project buildServer.json to index them.
--
-- Delete this file once LazyVim ships an official `lang.swift` extra (upstream
-- PRs #3123 and #3131 were closed waiting for Mason packages); compare the
-- choices below before switching.
--
-- Nothing here comes from Mason: sourcekit-lsp, `swift format` and lldb-dap ship
-- with Xcode, swiftlint comes from Homebrew. Without Xcode this spec does nothing
-- useful. The treesitter parser is generated from its grammar on install, which
-- needs Mason's tree-sitter CLI and Node.js.
--
-- Known gaps: swiftlint lints the saved file, so diagnostics lag unsaved edits;
-- the debug launch shows a picker even when there is only one executable.

local swiftlint_config_name = ".swiftlint.yml"

---@param dir string
---@return string?
local function find_swiftlint_config(dir)
  return vim.fs.find(swiftlint_config_name, {
    path = dir,
    upward = true,
    stop = vim.fs.dirname(vim.uv.os_homedir()),
  })[1]
end

local function current_swiftlint_config()
  return find_swiftlint_config(vim.fs.dirname(vim.api.nvim_buf_get_name(0)))
end

return {
  {
    "nvim-treesitter/nvim-treesitter",
    opts = { ensure_installed = { "swift" } },
  },

  -- sourcekit-lsp comes from the Xcode toolchain, not Mason.
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        sourcekit = {
          -- The lspconfig default also claims c, cpp, objc and objcpp, which clangd already serves.
          filetypes = { "swift" },
        },
      },
    },
  },

  -- `swift format` from the Xcode toolchain. It reads the nearest .swift-format and uses its
  -- default style (2 spaces, 100 columns) when there is none. That is acceptable only because
  -- format on save is off globally (vim.g.autoformat); if it is turned on, projects without a
  -- .swift-format would be rewritten on save. Having a conform formatter also means LazyVim
  -- never falls back to sourcekit-lsp formatting.
  {
    "stevearc/conform.nvim",
    optional = true,
    opts = {
      formatters_by_ft = { swift = { "swift" } },
    },
  },

  -- SwiftLint from Homebrew, only in projects with a .swiftlint.yml.
  {
    "mfussenegger/nvim-lint",
    optional = true,
    opts = function(_, opts)
      opts.linters_by_ft = opts.linters_by_ft or {}
      opts.linters_by_ft.swift = { "swiftlint" }
      opts.linters = opts.linters or {}
      -- Replaces the nvim-lint builtin, which caches the first config it finds for the whole session.
      -- Being a table (not a function) is also what lets LazyVim's `condition` apply.
      opts.linters.swiftlint = {
        condition = function(ctx)
          return find_swiftlint_config(ctx.dirname) ~= nil
        end,
        cmd = "swiftlint",
        stdin = false,
        -- SwiftLint resolves `included`/`excluded` relative to the config file, so no cwd is needed.
        args = { "lint", "--force-exclude", "--use-alternative-excluding", "--config", current_swiftlint_config },
        stream = "stdout",
        ignore_exitcode = true,
        -- Same output format as the nvim-lint builtin.
        parser = require("lint.parser").from_pattern("[^:]+:(%d+):(%d+): (%w+): (.+)", {
          "lnum",
          "col",
          "severity",
          "message",
        }, {
          error = vim.diagnostic.severity.ERROR,
          warning = vim.diagnostic.severity.WARN,
        }, { source = "swiftlint" }),
      }
    end,
  },

  -- lldb-dap from the Xcode toolchain. Not codelldb: its bundled LLDB lacks the Swift-specific extensions.
  {
    "mfussenegger/nvim-dap",
    optional = true,
    opts = function()
      local dap = require("dap")
      if not dap.adapters["lldb-dap"] then
        dap.adapters["lldb-dap"] = {
          type = "executable",
          command = "xcrun",
          args = { "lldb-dap" },
        }
      end
      dap.configurations.swift = {
        {
          type = "lldb-dap",
          request = "launch",
          name = "Launch SwiftPM executable (debug build)",
          -- Run `swift build` first, with Neovim's cwd at the package root; this only locates the
          -- output. The bin path is asked from SwiftPM
          -- because its layout changes between versions (`.build/debug` is now a symlink).
          program = function()
            local bin = vim.trim(vim.fn.system({ "swift", "build", "--show-bin-path" }))
            if vim.v.shell_error ~= 0 then
              vim.notify(
                "swift build --show-bin-path failed in " .. vim.fn.getcwd() .. ":\n" .. bin,
                vim.log.levels.ERROR
              )
              return require("dap").ABORT
            end
            return require("dap.utils").pick_file({ path = bin, executables = true })
          end,
          cwd = "${workspaceFolder}",
          stopOnEntry = false,
        },
      }
    end,
  },
}
