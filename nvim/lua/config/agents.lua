-- A worktree owns its terminal buffers. Closing a split only hides the job.
local M = {}
local api = vim.api
local sessions, bases = {}, {}
local agents = { pi = true, codex = true }
local function warn(message)
  vim.notify(message, vim.log.levels.WARN)
end

local function git(root, ...)
  local argv = { "git", "-C", root, ... }
  local result = vim.system(argv):wait()
  if result.code ~= 0 then
    warn(vim.trim(result.stderr))
    return
  end
  return (result.stdout:gsub("\n$", ""))
end

local function root()
  if vim.b.agent_root then
    return vim.b.agent_root
  end
  if vim.t.agent_root then
    return vim.t.agent_root
  end
  local dir = vim.fn.getcwd()
  if vim.bo.buftype == "" and api.nvim_buf_get_name(0) ~= "" then
    dir = vim.fn.expand("%:p:h")
  end
  return vim.fs.root(dir, ".git") or vim.fs.root(vim.fn.getcwd(), ".git")
end

local function refresh()
  vim.g.agent_status = next(sessions) and ("Agents: " .. vim.tbl_count(sessions)) or ""
  vim.cmd.redrawstatus()
end

-- Keep the task name visible even when every tab is editing the same filename.
function _G.WorktreeTabs()
  local labels = {}
  for index, tab in ipairs(api.nvim_list_tabpages()) do
    local active = tab == api.nvim_get_current_tabpage()
    local path = vim.t[tab].agent_root or vim.fn.getcwd(-1, index)
    local label = vim.fs.basename(path):gsub("%%", "%%%%")
    local style = active and "%#TabLineSel#" or "%#TabLine#"
    labels[index] = style .. "%" .. index .. "T " .. index .. " " .. label .. " %T"
  end
  return table.concat(labels) .. "%#TabLineFill#"
end
vim.o.tabline = "%!v:lua.WorktreeTabs()"

local function open_tab(dir)
  for _, tab in ipairs(api.nvim_list_tabpages()) do
    if vim.t[tab].agent_root == dir or vim.fn.getcwd(-1, api.nvim_tabpage_get_number(tab)) == dir then
      api.nvim_set_current_tabpage(tab)
      return
    end
  end
  vim.cmd.tabnew()
  vim.cmd.tcd(vim.fn.fnameescape(dir))
  vim.t.agent_root = dir
end

local function show(session)
  local win = vim.fn.bufwinid(session.buf)
  if win ~= -1 then
    api.nvim_set_current_win(win)
  else
    local vertical = vim.o.columns >= 135
    vim.cmd(vertical and "botright vsplit" or "botright split")
    api.nvim_win_set_buf(0, session.buf)
    if vertical then
      vim.cmd("vertical resize 65")
    else
      vim.cmd("resize 16")
    end
  end
  vim.wo.number, vim.wo.relativenumber, vim.wo.signcolumn = false, false, "no"
  vim.wo.winbar = " " .. session.tool .. "  " .. session.dir:gsub("%%", "%%%%")
  vim.cmd.startinsert()
end

function M.open(tool, dir)
  dir = dir or root()
  if not dir then
    return warn("Open a Git project first")
  end
  if not agents[tool] or vim.fn.executable(tool) ~= 1 then
    return warn("Unavailable agent: " .. tool)
  end
  local id = tool .. ":" .. dir
  if sessions[id] then
    return show(sessions[id])
  end
  local session = { tool = tool, dir = dir, buf = api.nvim_create_buf(false, true) }
  local buf = session.buf
  vim.b[buf].agent_root = dir
  vim.bo[buf].bufhidden = "hide"
  show(session)
  local job = vim.fn.jobstart({ tool }, {
    term = true,
    cwd = dir,
    on_exit = function(_, code)
      vim.schedule(function()
        if sessions[id] == session then
          sessions[id] = nil
        end
        refresh()
        if code ~= 0 then
          warn(tool .. " exited with status " .. code)
        end
      end)
    end,
  })
  if job <= 0 then
    api.nvim_buf_delete(buf, { force = true })
    return warn("Could not start " .. tool)
  end
  session.job = job
  sessions[id] = session
  refresh()
  vim.keymap.set({ "t", "n" }, "<C-g>", function()
    vim.cmd.stopinsert()
    if vim.fn.winnr("$") > 1 then
      vim.cmd.hide()
    else
      vim.cmd.enew()
    end
  end, { buffer = buf, desc = "Hide agent" })
end

function M.new(tool, task)
  local dir = root()
  if not dir then
    return warn("Open a Git project first")
  end
  if not agents[tool] or vim.fn.executable(tool) ~= 1 then
    return warn("Choose an installed pi or codex")
  end
  if not task or not task:match("^[%w][%w_-]*$") then
    return warn("Use letters, digits, - or _ for the task")
  end
  local common = git(dir, "rev-parse", "--path-format=absolute", "--git-common-dir")
  if not common then
    return
  end
  local parent = vim.fn.stdpath("data") .. "/worktrees/" .. vim.fn.sha256(common):sub(1, 12)
  local dest = parent .. "/" .. task
  if vim.uv.fs_stat(dest) then
    return warn("Task exists. Use Space a w to reopen it.")
  end
  vim.fn.mkdir(parent, "p", 448)
  if git(dir, "worktree", "add", "-b", "agent/" .. task, dest, "HEAD") then
    bases[dest] = git(dest, "rev-parse", "HEAD")
    open_tab(dest)
    M.open(tool, dest)
  end
end

function M.worktrees()
  local dir = root()
  if not dir then
    return warn("Open a Git project first")
  end
  local list = git(dir, "worktree", "list", "--porcelain", "-z")
  if not list then
    return
  end
  local items = {}
  for record in list:gmatch("(.-)%z%z") do
    local path = record:match("^worktree ([^%z]+)")
    if path and vim.uv.fs_stat(path) then
      table.insert(items, { dir = path, branch = record:match("branch refs/heads/([^%z]+)") or "detached" })
    end
  end
  vim.ui.select(items, {
    prompt = "Worktree",
    format_item = function(item)
      return item.branch .. "  " .. item.dir
    end,
  }, function(item)
    if item then
      open_tab(item.dir)
    end
  end)
end

function M.list()
  local items = vim.tbl_keys(sessions)
  table.sort(items)
  if #items == 0 then
    return vim.notify("No running agents")
  end
  vim.ui.select(items, { prompt = "Running agents" }, function(id)
    local session = sessions[id]
    if session then
      open_tab(session.dir)
      show(session)
    end
  end)
end

function M.reference(visual)
  local file = api.nvim_buf_get_name(0)
  local dir = vim.fs.root(file, ".git")
  if not dir or vim.bo.buftype ~= "" then
    return warn("Choose a file in a Git project")
  end
  local first, last = vim.fn.line("."), vim.fn.line(".")
  if visual then
    first = vim.fn.line("v")
    if first > last then
      first, last = last, first
    end
  end
  local ref = vim.fs.relpath(dir, file) .. ":" .. first .. (last > first and "-" .. last or "")
  local register = vim.fn.has("clipboard") == 1 and "+" or '"'
  vim.fn.setreg(register, ref)
  vim.notify("Copied " .. ref)
end

api.nvim_create_user_command("AgentNew", function(opts)
  M.new(opts.fargs[1], opts.fargs[2])
end, { nargs = "+", desc = "AgentNew pi|codex task-name" })
local function map(key, fn, desc)
  vim.keymap.set("n", "<leader>a" .. key, fn, { desc = desc })
end
map("n", function()
  vim.ui.select({ "pi", "codex" }, { prompt = "New worktree from HEAD" }, function(tool)
    if tool then
      vim.ui.input({ prompt = "Task name: " }, function(task)
        if task then
          M.new(tool, task)
        end
      end)
    end
  end)
end, "New worktree and agent")
map("p", function()
  M.open("pi")
end, "Pi here")
map("c", function()
  M.open("codex")
end, "Codex here")
map("d", function()
  local dir = root()
  if not dir then
    return warn("Open a Git project first")
  end
  Snacks.picker.git_diff({ cwd = dir, base = bases[dir] or "HEAD" })
end, "Review task diff")
map("l", M.list, "Running agents")
map("w", M.worktrees, "Git worktrees")
map("y", function()
  M.reference(false)
end, "Copy file and line")
vim.keymap.set("x", "<leader>ay", function()
  M.reference(true)
end, { desc = "Copy file and line range" })
return M
