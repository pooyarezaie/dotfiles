vim.g.mapleader = " "
vim.g.maplocalleader = "\\"
vim.g.autoformat = false
local o = vim.opt
o.number = true
o.relativenumber = true
o.signcolumn = "yes"
o.cursorline = true
o.scrolloff = 6
o.splitright = true
o.splitbelow = true
o.wrap = false
o.ignorecase = true
o.smartcase = true
o.termguicolors = true
o.laststatus = 3
o.undofile = true
o.autoread = true
o.updatetime = 300
o.timeoutlen = 600
o.expandtab = true
o.shiftwidth = 2
o.tabstop = 2
o.completeopt = "menu,menuone,noselect"
if not vim.env.SSH_CONNECTION then
  o.clipboard = "unnamedplus"
end

vim.api.nvim_create_autocmd("TextYankPost", {
  callback = function()
    vim.hl.on_yank()
  end,
})
vim.api.nvim_create_autocmd("FileType", {
  pattern = { "markdown", "text", "gitcommit" },
  callback = function()
    vim.wo.wrap, vim.wo.linebreak = true, true
  end,
})
-- Reload clean files modified by agents, keeping unsaved buffers intact.
vim.api.nvim_create_autocmd({ "FocusGained", "BufEnter", "CursorHold", "TermLeave" }, {
  callback = function()
    if vim.fn.getcmdwintype() == "" and vim.bo.buftype == "" and not vim.bo.modified then
      vim.cmd("checktime " .. vim.api.nvim_get_current_buf())
    end
  end,
})
