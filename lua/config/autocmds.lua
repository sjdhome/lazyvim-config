-- Autocmds are automatically loaded on the VeryLazy event
-- Default autocmds that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua
--
-- Add any additional autocmds here
-- with `vim.api.nvim_create_autocmd`
--
-- Or remove existing autocmds by their group name (which is prefixed with `lazyvim_` for the defaults)
-- e.g. vim.api.nvim_del_augroup_by_name("lazyvim_wrap_spell")

vim.api.nvim_create_autocmd("FileType", {
  pattern = { "markdown", "text" },
  callback = function()
    vim.opt_local.spell = false
  end,
})

-- Conjure's Racket client enters the module before a new file exists.
-- Defer entry to the first save; remove once Conjure handles new files.
vim.api.nvim_create_autocmd("BufNewFile", {
  pattern = "*.rkt",
  callback = function(event)
    local auto_enter = "conjure#client#racket#stdio#auto_enter"
    if vim.b[event.buf][auto_enter] ~= nil then
      return
    end
    vim.b[event.buf][auto_enter] = false
    vim.api.nvim_create_autocmd("BufWritePost", {
      buf = event.buf,
      once = true,
      callback = function()
        vim.b[event.buf][auto_enter] = nil
        local racket = package.loaded["conjure.client.racket.stdio"]
        if racket then
          racket.enter()
        end
      end,
    })
  end,
})

-- Prevent wide tables and long lines from soft wrapping.
vim.api.nvim_create_autocmd("FileType", {
  pattern = "markdown",
  callback = function()
    vim.opt_local.wrap = false
  end,
})
