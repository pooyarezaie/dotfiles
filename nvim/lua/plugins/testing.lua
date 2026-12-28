return {
  {
    "nvim-neotest/neotest",
    lazy = true,
    dependencies = {
      "nvim-neotest/nvim-nio",
      "nvim-lua/plenary.nvim",
      "nvim-neotest/neotest-python",
      "fredrikaverpil/neotest-golang",
    },
    config = function()
      require("neotest").setup({
        adapters = {
          require("neotest-golang")({ dap_go_enabled = true }),
          require("neotest-python")({}),
        },
      })
    end,
  },
  {
    "mfussenegger/nvim-dap",
    lazy = true,
    dependencies = {
      "leoluz/nvim-dap-go",
      "mfussenegger/nvim-dap-python",
      { "rcarriga/nvim-dap-ui", dependencies = { "nvim-neotest/nvim-nio" } },
    },
    config = function()
      local dap, ui = require("dap"), require("dapui")
      ui.setup()
      dap.listeners.after.event_initialized.layout = function()
        ui.open()
      end
      dap.listeners.before.event_terminated.layout = function()
        ui.close()
      end
      dap.listeners.before.event_exited.layout = function()
        ui.close()
      end
      require("dap-go").setup()
      require("dap-python").setup("debugpy-adapter")
      dap.adapters["pwa-node"] = {
        type = "server",
        host = "localhost",
        port = "${port}",
        executable = { command = "js-debug-adapter", args = { "${port}" } },
      }
      for _, ft in ipairs({ "javascript", "typescript", "javascriptreact", "typescriptreact" }) do
        dap.configurations[ft] = {
          {
            name = "Launch file",
            type = "pwa-node",
            request = "launch",
            program = "${file}",
            cwd = "${workspaceFolder}",
            sourceMaps = true,
          },
          {
            name = "Attach to Node",
            type = "pwa-node",
            request = "attach",
            processId = require("dap.utils").pick_process,
          },
        }
      end
    end,
  },
}
