return {
  {
    "folke/tokyonight.nvim",
    priority = 1000,
    config = function()
      vim.cmd.colorscheme("tokyonight-moon")
    end,
  },
  { "nvim-mini/mini.icons", main = "mini.icons", opts = {} },
  {
    "nvim-lualine/lualine.nvim",
    opts = {
      options = { theme = "tokyonight", globalstatus = true, icons_enabled = false },
      sections = {
        lualine_c = { { "filename", path = 1 } },
        lualine_x = {
          function()
            return vim.g.agent_status or ""
          end,
          "filetype",
        },
      },
    },
  },
  {
    "folke/snacks.nvim",
    priority = 900,
    opts = {
      picker = { enabled = true },
      explorer = { enabled = true },
      input = { enabled = true },
      indent = { enabled = true },
      terminal = { enabled = true },
      bigfile = { enabled = true },
    },
  },
  {
    "folke/which-key.nvim",
    opts = {
      delay = 300,
      spec = {
        { "<leader>a", group = "Agents" },
        { "<leader>c", group = "Code" },
        { "<leader>d", group = "Debug" },
        { "<leader>f", group = "Files" },
        { "<leader>g", group = "Git" },
        { "<leader>s", group = "Search" },
        { "<leader>t", group = "Tests" },
        { "<leader>u", group = "Toggle" },
      },
    },
  },
  { "lewis6991/gitsigns.nvim", opts = {} },
  { "nvim-mini/mini.pairs", main = "mini.pairs", event = "InsertEnter", opts = {} },
  { "saghen/blink.cmp", version = "1.*", opts = { keymap = { preset = "enter" } } },
  {
    "nvim-treesitter/nvim-treesitter",
    branch = "main",
    commit = "7caec274fd19c12b55902a5b795100d21531391f",
  },
  { "mason-org/mason.nvim", opts = {} },
  { "neovim/nvim-lspconfig" },
  { "linux-cultist/venv-selector.nvim", ft = "python", cmd = "VenvSelect", opts = {} },
  { "qvalentin/helm-ls.nvim", ft = "helm", opts = {} },
  { "mfussenegger/nvim-ansible", ft = "yaml.ansible" },
  {
    "stevearc/conform.nvim",
    opts = {
      default_format_opts = { lsp_format = "fallback", timeout_ms = 3000 },
      formatters_by_ft = {
        go = { "goimports", "gofumpt" },
        python = { "ruff_format" },
        lua = { "stylua" },
        sh = { "shfmt" },
        bash = { "shfmt" },
      },
      format_on_save = function()
        if vim.g.autoformat then
          return {}
        end
      end,
    },
  },
}
