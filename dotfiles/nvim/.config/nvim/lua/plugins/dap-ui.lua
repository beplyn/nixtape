local dap, dapui = require("dap"), require("dapui")

dapui.setup({})

-- the panels open with a debug session and close with it
dap.listeners.after.event_initialized.dapui = dapui.open
dap.listeners.before.event_terminated.dapui = dapui.close
dap.listeners.before.event_exited.dapui = dapui.close
