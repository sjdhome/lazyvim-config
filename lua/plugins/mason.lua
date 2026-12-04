-- WORKAROUND: drop duplicate `ensure_installed` entries, keeping the first.
--
-- Several LazyVim extras can request the same tool (e.g. codelldb from both
-- lang.clangd and lang.rust). LazyVim's Mason setup checks "installed" but not
-- "already installing", so a duplicate triggers a second install() and fails
-- with "Package is already installing.".
--
-- Remove once LazyVim or Mason handles duplicate entries or in-progress
-- installs on its own.
return {
  {
    "mason-org/mason.nvim",
    opts = function(_, opts)
      local seen = {}
      opts.ensure_installed = vim.tbl_filter(function(tool)
        if seen[tool] then
          return false
        end
        seen[tool] = true
        return true
      end, opts.ensure_installed or {})
    end,
  },
}
