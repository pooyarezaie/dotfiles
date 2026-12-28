vim.diagnostic.config({ severity_sort = true, virtual_text = false, float = { border = "rounded" } })
vim.filetype.add({
  pattern = {
    [".*/roles/[^/]+/tasks/.*%.ya?ml"] = "yaml.ansible",
    [".*/playbooks/.*%.ya?ml"] = "yaml.ansible",
    [".*/setup/playbook%.yml"] = "yaml.ansible",
    [".*/setup/tasks/.*%.yml"] = "yaml.ansible",
  },
})
vim.api.nvim_create_autocmd("FileType", {
  callback = function(ev)
    if vim.bo[ev.buf].buftype == "" and vim.api.nvim_buf_line_count(ev.buf) < 50000 then
      pcall(vim.treesitter.start, ev.buf)
    end
  end,
})

vim.lsp.config("*", { capabilities = require("blink.cmp").get_lsp_capabilities() })
vim.lsp.config("gopls", { settings = { gopls = { gofumpt = true, staticcheck = true } } })
vim.lsp.config("ansiblels", { settings = { ansible = { python = { interpreterPath = "python3" } } } })
vim.lsp.config("lua_ls", { settings = { Lua = { diagnostics = { globals = { "vim", "Snacks" } } } } })
for _, name in ipairs({
  "gopls",
  "pyright",
  "ruff",
  "vtsls",
  "bashls",
  "yamlls",
  "jsonls",
  "ansiblels",
  "dockerls",
  "docker_compose_language_service",
  "helm_ls",
  "terraformls",
  "lua_ls",
}) do
  local config = vim.lsp.config[name]
  if config and (type(config.cmd) == "function" or vim.fn.executable(config.cmd[1]) == 1) then
    vim.lsp.enable(name)
  end
end

-- Explicit provisioning keeps downloads out of ordinary editor startup.
vim.api.nvim_create_user_command("DevInstall", function()
  local tools = {
    "pyright",
    "ruff",
    "vtsls",
    "bash-language-server",
    "yaml-language-server",
    "json-lsp",
    "ansible-language-server",
    "ansible-lint",
    "dockerfile-language-server",
    "docker-compose-language-service",
    "helm-ls",
    "terraform-ls",
    "lua-language-server",
    "gofumpt",
    "goimports",
    "stylua",
    "shfmt",
    "delve",
    "debugpy",
    "js-debug-adapter",
  }
  if vim.fn.executable("gopls") == 0 then
    table.insert(tools, "gopls")
  end
  local registry = require("mason-registry")
  local missing = vim.tbl_filter(function(tool)
    return not registry.is_installed(tool)
  end, tools)
  if #missing > 0 then
    vim.cmd("MasonInstall " .. table.concat(missing, " "))
  end
  local ts = require("nvim-treesitter")
  local parsers = {
    "bash",
    "c",
    "diff",
    "dockerfile",
    "go",
    "gomod",
    "gosum",
    "gowork",
    "hcl",
    "helm",
    "html",
    "javascript",
    "json",
    "json5",
    "lua",
    "markdown",
    "markdown_inline",
    "python",
    "query",
    "regex",
    "terraform",
    "toml",
    "tsx",
    "typescript",
    "vim",
    "vimdoc",
    "yaml",
  }
  local task = ts.install(parsers)
  if #vim.api.nvim_list_uis() == 0 then
    task:wait(300000)
  end
end, { desc = "Install language tools and syntax parsers" })
