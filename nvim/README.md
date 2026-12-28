# Neovim workflow

Run `nvim .` from your project. Escape returns to Normal mode. Tap Space
and pause to see the menu. Read `Space f G` as three keys in a row, with
Shift on the G. That's the shortcut for this guide. Press Ctrl-o to return
to the previous location.

## Two agents, two checkouts

Open Neovim in the repository root. Start each independent task from
the same original tab. The first tab is usually your main checkout.

1. Run `:AgentNew pi trace-login`. Neovim creates branch `agent/trace-login`
   from the current HEAD and opens Pi in a new Git worktree and tab.
   Give Pi a task. Press Ctrl-g to hide its terminal while it works.
2. Press `1gt` to return to the first tab. Run
   `:AgentNew codex add-tests`. Codex gets its own branch and directory.
   Give it a task, then press Ctrl-g.
3. Use `Space a l` to return to a running agent, or `gt` and `gT` to
   change tabs. The tab names identify the checkouts. The status line
   counts running agents. Inside a terminal, Ctrl-\ then Ctrl-n enters
   Normal mode for scrolling and copying. Use `i` to resume typing.
4. To point an agent at code, open a file in its worktree and select
   lines with V. Press `Space a y` to copy a reference like
   `internal/auth.go:42-58`. Escape, reopen the agent, and paste with
   your terminal's paste shortcut (usually Ctrl-Shift-v). Add your
   instructions and submit yourself. No source text is sent by the mapping.
5. To review, hide the agent. `Space a d` shows tracked changes since
   task creation, including commits on the branch. `Space g s` also shows
   new untracked files. Run tests and review the diff before integrating.

| Keys | Action |
| --- | --- |
| Space a n | Choose Pi or Codex, then name a new task |
| Space a p / Space a c | Start or show Pi / Codex **in this checkout** |
| Space a w | Switch to any existing worktree of this repository |
| Space a l | Show running agents across all open projects |
| Space a y | Copy the current line or selected range as a file reference |
| Space a d | Review this task's changes |
| Ctrl-g in an agent | Hide the split, keeping the process alive |

A worktree starts from committed files. Uncommitted edits, ignored files,
local dependencies and environment files stay in the original checkout.
Worktrees share Git history and machine access. They do not isolate credentials
or prevent agents from accessing other directories. Use a separate worktree
for each writer. Two agents opened with `Space a p` and `Space a c` in the
same tab can change the same files.

**Finishing a task.** Save and commit the work you want to keep. Exit the
agent normally, close the task tab with `:tabclose`, and return to the target
branch. Review and merge the topic branch using your usual Git workflow.
Use `git worktree list` to find the checkout. After integration, run
`git worktree remove <path>` from the original checkout. Avoid forcing removal.
The branch remains until you delete it.

**Restarting.** Closing Neovim ends its terminal jobs. The worktrees and
branches remain on disk under the Neovim data directory. From the repository,
use `Space a w` and then `Space a p` or `Space a c` to start another process.
After restart, `Space a d` compares against HEAD. Use Git to compare committed
changes with your target branch.

## First five minutes

1. **Find a file.** Press Space twice. Type a few letters of a filename.
   Ctrl-n and Ctrl-p move between results. Enter opens the file, Ctrl-v
   opens it in a vertical split, and Escape cancels.
2. **Trace a change.** Use `Space /` to search across the project. Open a
   match and put the cursor on a function call. Press `gd` to jump to its
   definition, `K` for documentation, and `gr` to find references. Use
   Ctrl-o to retrace your steps and Ctrl-i to go forward.
3. **Edit a symbol.** Use `Space c r` for a language-aware rename. It can
   change multiple files. Use `ciw` for a single word instead. In the
   completion menu, Ctrl-n and Ctrl-p select, Enter accepts a selection,
   and Ctrl-e closes the menu. Ctrl-s saves.
4. **Check your work.** Jump to the next diagnostic with `]d`, read it
   with `Space c d`, and inspect fixes with `Space c a`. In a Go or Python
   test, `Space t r` runs the nearest test. Open its output with `Space t o`.
5. **Review the diff.** In a tracked file, `]h` and `[h` move between Git
   changes. Preview a change with `Space g h p`. Open LazyGit with
   `Space g g` to review the repository and press q to return.

## Keep context while reading code

| Keys | Action |
| --- | --- |
| Space e | Toggle the project explorer |
| Space , | Switch between open files |
| Space f r | Reopen a recent file |
| Space s s / Space s S | Find a symbol in this file / workspace |
| Space - / Space followed by the pipe key | Split below / right |
| Ctrl-h, Ctrl-j, Ctrl-k, Ctrl-l | Move left, down, up, right |
| Space b d | Close this buffer while keeping the layout |
| Space f t | Open a terminal at the project root |
| Space s k | Search all shortcuts |
| Space q q | Quit all windows |

## Language tools

- **Go** uses gopls. Open a file inside a module or workspace. Use
  `Space c f` to format and organize imports.
- **Python** uses Pyright and Ruff. Use `Space c v` to choose the project's
  virtual environment. Install the project's test dependencies there.
- **TypeScript** uses vtsls. Open the package containing tsconfig.json.
  Use the project test script in `Space f t` for JavaScript and TypeScript.
- **Infrastructure** includes YAML, JSON, Bash, Ansible, Helm, Terraform,
  Dockerfile and Compose. Use `:set filetype?` to check detection. For a
  playbook outside a recognized path, run `:setfiletype yaml.ansible`
  or `:set ft=yaml.ansible` if it is already detected as plain YAML.

Formatting is manual by default. `Space c f` formats once and `Space u f`
toggles automatic formatting for the session.

## Tests and debugging

In Go and Python, `Space t t` runs the test file and `Space t s` toggles
the test tree. Put a breakpoint on an executable line with `Space d b`,
then use `Space t d` inside a test to debug it. For a program, use
`Space d c` to start or continue. Step into with `Space d i`, step over
with `Space d O`, and terminate with `Space d t`. Project-specific runtimes,
dependencies and launch configurations still apply.

## Maintain the setup

- `:checkhealth vim.lsp` shows attached servers. `:Mason` manages external
  tools. `:ConformInfo` shows the formatter chosen for this file.
- `:DevInstall` installs missing Mason tools and Tree-sitter parsers. Restart
  after installation. `:Lazy` shows plugins. Use `:Lazy update`
  to upgrade deliberately and review changes in lazy-lock.json. Restore
  the desired lockfile before running `:Lazy restore` to roll back.
- `vim` opens classic Vim. `nvim --clean` starts without this configuration.

## Where to customize

Start with `init.lua`. It loads options, the lazy.nvim plugin manager,
languages, shortcuts and agent terminals. There is no distribution layer.

- `lua/config/agents.lua` owns tabs, worktrees and terminal jobs.
- `lua/config/keymaps.lua` defines the editing workflow.
- `lua/config/languages.lua` connects native LSP and manages the tool list.
- `lua/plugins/editor.lua` and `lua/plugins/testing.lua` declare plugins.
- `lua/config/options.lua` contains editor settings and external file reloads.
