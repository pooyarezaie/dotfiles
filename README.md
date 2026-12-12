# Dotfiles

Personal tools for setting up and maintaining a secure workstation.

## Fresh machine

The setup targets Ubuntu 26.04 LTS on x86-64. Clone the repo to the exact path `zsh/zshrc` hardcodes, then run the bootstrap script:

```bash
git clone https://github.com/pooyarezaie/dotfiles.git ~/workspace/github.com/pooyarezaie/dotfiles
cd ~/workspace/github.com/pooyarezaie/dotfiles
./setup/bootstrap.sh
```

`bootstrap.sh` installs Ansible and runs the playbook in [`setup/`](setup/), which installs everything: apps (official apt repos, snaps, and release binaries), the shell environment (Oh My Zsh with the honukai theme and plugins, nvm with Node LTS, pnpm), Vim/Neovim with vim-plug and a shared plugin configuration, and the `~/.zshrc` / `~/.vimrc` symlinks. It is idempotent — re-running converges without changes. Categories can be run individually:

```bash
./setup/bootstrap.sh --tags containers   # browsers ai containers devcli security desktop preferences shell
./setup/bootstrap.sh --check --diff      # dry run
```

### Security settings

Every run sets `~/.ssh` to `0700` and existing regular files `~/.ssh/config` and `~/.gitconfig` to `0600`. The permission tasks skip symlinks. Restore SSH files with private permissions if you copy them back after setup.

CIS hardening is optional. Review [the hardening tasks](setup/tasks/80-hardening.yml) before running `./setup/bootstrap.sh --tags hardening`, which changes password policies, PAM, kernel settings and desktop defaults.

### Workstation applications

The `ai` category includes Cursor and Pi. The `security` category installs Yubico Authenticator alongside KeePassXC. The `desktop` category includes GIMP, Gaupol and Gedit.

For missing installations, the playbook downloads stable Linux x86-64 releases of Pi, Yubico Authenticator, Coder and the isolated Neovim client. It verifies each archive against GitHub’s published SHA-256 digest. Existing installations are retained. For Yubico it searches the 20 most recent releases because some releases target Windows only.

### Workstation preferences

Run `./setup/bootstrap.sh --tags preferences` in your GNOME session to set English (US) and Persian (Iran) input sources, configure your global Git identity and install VS Code with extensions. This category also runs during the default setup.

Existing Git values are preserved unless you provide `DOTFILES_GIT_NAME` or `DOTFILES_GIT_EMAIL`. On a fresh machine the playbook prompts for missing values. Set both variables before an unattended setup.

### Divar

Set `CODER_URL` to your deployment URL before installation to match its server version. Without it the playbook selects the latest stable Coder CLI.

Run this separately to install the Coder CLI, the Coder Neovim launcher and Mattermost Desktop. The default setup skips these tools.

```bash
./setup/bootstrap.sh --tags divar
```

Sign in to Coder and Mattermost after installation. Account credentials and connection profiles stay outside this repository.

For the Neovim dashboard shortcut, run `coder login <deployment-url>` and `coder config-ssh` so SSH can resolve `coder.<workspace>`. The launcher uses its own Neovim client under `~/.local/share/coder-neovim`.

### Vim and Neovim

Both editors use [`vim/vimrc`](vim/vimrc), with Neovim linked through `~/.config/nvim/init.vim`. The shell setup installs vim-plug and any missing plugins separately for each editor:

```bash
./setup/bootstrap.sh --tags shell
```

The starter plugins are fzf.vim, NERDTree, vim-fugitive, vim-gitgutter, and lightline.vim. Use `:PlugUpdate` inside either editor to update its plugins and `:PlugClean` to remove plugins no longer declared in `vim/vimrc`.

Secrets are deliberately not automated; see [Secrets Management](#secrets-management) below and [`DESIGN.md`](DESIGN.md).

### After a fresh install

- Log out and back in (group memberships, zsh login shell).
- Restore `~/.ssh` from backup.
- Restore `zsh/secrets.age` from backup and run `load_secrets`.
- Restore `/usr/local/etc/v2ray/config.json` (contains server credentials; the v2ray service is left disabled).
- App logins: Chrome, ChatGPT, Spotify, VS Code (settings sync), `ngrok config add-authtoken`, `netbird up`.
- Cluster access: `load_secrets && kube_unlock`.
- Password safe: restore the `.psafe3` file and run `rclone config`.
- Optional: `sudo pro attach`; switch origin to SSH now that keys exist (`git remote set-url origin git@github.com:pooyarezaie/dotfiles.git`).

## Functions

### `random_password [length]`

Generates a random password using `/dev/urandom`. Default length is 32 characters. Characters include uppercase, lowercase, digits, and underscores.

```bash
random_password      # 32 characters
random_password 64   # 64 characters
```

### `load_secrets`

Decrypts `zsh/secrets.age` and exports the variables into the current shell session. Prompts for your age password each time.

```bash
load_secrets
```

### `edit_secrets`

Decrypts `zsh/secrets.age` into a temp file, opens it in `$EDITOR` (defaults to `vim`), and re-encrypts with a passphrase on close. The plaintext temp file is shredded on exit, even if the editor is interrupted. Skips re-encryption if the contents are unchanged.

```bash
edit_secrets
```

### `export_claude`

Sets `HTTP_PROXY` and `HTTPS_PROXY` using `CLAUDE_PROXY_IP` and `CLAUDE_PROXY_PORT` from secrets. Requires `load_secrets` to be run first.

```bash
load_secrets      # enter password
export_claude     # proxy is now active
```

### `kube_unlock`

Renders `kube/config.template` into `$XDG_RUNTIME_DIR/kube/config` (tmpfs, 0600) by substituting the `KUBE_*` and `OIDC_*` env vars, then exports `KUBECONFIG` so `kubectl` uses the rendered file in this shell only. `kubelogin`'s short-lived OIDC token cache is pinned to `$XDG_RUNTIME_DIR/kube/oidc-cache` (also tmpfs) via `--token-cache-dir`, so refresh/access tokens share the same per-session lifetime. Requires `load_secrets` first and `envsubst` (from `gettext-base`).

```bash
load_secrets      # enter passphrase
kube_unlock       # kubectl now works in this terminal
kubectl get pods
```

Another terminal running kubectl won't have `KUBECONFIG` set and will fall through to whatever (if anything) is at `~/.kube/config`.

See [`DESIGN.md`](DESIGN.md) for why the workflow is structured this way and what alternatives were considered.

### `claude_wipe`

Shreds Claude Code's local state under `~/.claude` (conversation transcripts, per-session file history, session env state, etc.) while keeping `.credentials.json`, `settings.json`, and `plugins/`. Useful after a session in which secrets were pasted or read into Claude's context.

```bash
claude_wipe                  # wipes the most recent session
claude_wipe <session-uuid>   # wipes a specific session
claude_wipe --all            # wipes everything transient (prompts to confirm)
claude_wipe --with-memory    # --all plus per-project memory/ and downloads/
claude_wipe --all --dry-run  # list what would be shredded; modifies nothing
```

Per-project `memory/` and `downloads/` are preserved by default on `--all` because they're deliberate long-term state (curated memory, files you explicitly fetched), not session spillover. Pass `--with-memory` to wipe them too.

`--dry-run` composes with any mode (bare, `<sid>`, `--all`, `--with-memory`) and prints the targets without touching anything.

If Claude Code is actively running, the transcript file can be recreated mid-wipe; the function prints a reminder. Close Claude first for a clean sweep.

## Secrets Management

Secrets are stored encrypted with `age` and are never committed to the repository.

### Initial setup

```bash
cd dotfiles/zsh
cp secrets.env.example secrets.env
```

Edit `secrets.env` with your actual values, then encrypt and delete the plaintext:

```bash
age -p -o secrets.age secrets.env
rm secrets.env
```

### Updating secrets

Use `edit_secrets` — it handles decryption, editing, re-encryption, and secure cleanup in one step.

### Format

`secrets.env` should contain one `export` statement per line:

```bash
export MY_TOKEN=value
export ANOTHER_SECRET=value
```

See `secrets.env.example` for the full list of expected variables.
