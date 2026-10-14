# Security TODO

Remaining findings from the 2026-10 workstation audit, with reasons. The
firewall enable, vendored installers, kubectl checksum and v2ray config mode
are already handled by the setup playbook; everything below is not.

## Needs a decision / manual action

1. **Rotate the GitLab OAuth client secret** that sits in plaintext in
   `~/.gitconfig` under `[credential "https://git.divar.cloud"]`. Reason: the
   file was mode 755 and the secret must be treated as disclosed; rotation is
   the only fix. Afterwards keep the new one in a 0600 include:
   `git config --global include.path ~/.gitconfig-secret`.
2. **3x-ui container**: the firewall now blocks LAN access to it, but it still
   binds `*:2053/2096/10808/10809` with host networking and `restart=always`.
   Reason: defense shouldn't rest on the firewall alone — re-create it with
   bridge networking, port binds on `127.0.0.1` (or the NetBird IP), and
   `restart=unless-stopped`, so a future firewall change can't re-expose the
   panel/proxy on an untrusted network.
3. **File modes** (no sudo needed): `chmod 600 ~/.gitconfig ~/.ssh/config
   ~/.aws/cli/cache/session.db`. Reason: plaintext configs/tokens readable
   beyond the owner violate the tier-1 posture; the AWS CLI may recreate its
   cache with its own umask, so re-check it occasionally.

## Privileged checks

Results from 2026-10-15 in brackets where already run:

- [x] `lsblk -fs` — LUKS confirmed (`nvme0n1p3` crypto_LUKS, root on
  LVM-over-dm_crypt); tier-1 at-rest assumption holds.
- [x] `sudo aa-status` — 97 enforcing profiles; normal for a snap desktop.
- [x] `mokutil --sb-state; sysctl kernel.kptr_restrict
  kernel.unprivileged_bpf_disabled` — kernel values good (`1` / `2`), but
  **Secure Boot is disabled** — see below.
- [x] `sudo usg audit cis_level2_workstation` — done 2026-10-15; full report at
  `/var/lib/usg/usg-report-20261015.0151.html`. Triage below.

## CIS level-2 audit triage (2026-10-15)

**Fixed by the playbook** — `./setup/bootstrap.sh --tags hardening` (new,
opt-in tag): network sysctls, exotic module blacklist, pwquality policy,
pwhistory, nullok removal, password aging + umask, core dumps, /dev/shm
mount options, cron/at restrictions, journald→rsyslog, timesyncd NTP, apport
off, apparmor-utils + kernel args, auditd, ftp/tnftp/ldap-utils removal,
sudo logfile, GNOME screensaver/automount/user-list/banner, XDMCP off, sshd
AllowUsers, wheel-for-su, ufw loopback rules.

**Fix via `usg fix` on this machine** (risky to hand-roll — the common-auth
stack has jump-offset module lines that faillock insertion must recalculate;
a mistake means console-recovery lockout). Keep a second root shell open:

```bash
sudo usg fix xccdf_org.ssgproject.content_rule_accounts_passwords_pam_faillock_enabled
sudo usg fix xccdf_org.ssgproject.content_rule_accounts_passwords_pam_faillock_deny
sudo usg fix xccdf_org.ssgproject.content_rule_accounts_passwords_pam_faillock_unlock_time
sudo usg fix xccdf_org.ssgproject.content_rule_accounts_passwords_pam_faillock_root_unlock_time
sudo usg fix xccdf_org.ssgproject.content_rule_file_permissions_crontab
```
Then re-run the audit and verify login + sudo still work before closing the
root shell.

**Waived deliberately** (reasons):

- Separate partitions for /home /tmp /var /var/log /var/tmp — everything is
  on one LUKS-encrypted volume; partitioning adds no security for this
  threat model and requires a reinstall.
- AIDE (install/build/check) — high maintenance churn on a desktop that
  updates daily; tier-1 is disk theft (LUKS), tier-2 malware runs as root
  and can tamper AIDE's database anyway.
- `net.ipv4.ip_forward` / IPv6 forwarding — Docker and NetBird require
  forwarding; the firewall scopes who can reach us.
- `accept_ra` (IPv6 router advertisements) — disabling breaks IPv6
  autoconfiguration on normal networks.
- overlayfs module blacklist — docker's overlay2 storage driver needs it.
- usb-storage blacklist — would disable USB sticks/phones entirely; the
  physical-attacker scenario is covered by LUKS + lockscreen.
- telnet removal — deliberate install (network debugging client, item 27).
- TMOUT idle session logout — kills long-running foreground work in
  terminals; lockscreen + disk encryption cover the same exposure.
- nftables rules + "remove ufw" — profile conflict: ufw is the chosen
  firewall; those rules belong to the nftables/iptables variants.
- rsync kept installed (services disabled) — used ad hoc for transfers.

**Decide**:

- Bluetooth service (CIS wants it off) — off unless you use BT peripherals.
- CUPS (printing) — CIS wants it gone; keep if you ever print.
- avahi (mDNS/.local discovery) — CIS wants it gone; GNOME printer/device
  discovery breaks.
- `sudo timestamp_timeout=0` (CIS re-auth rule) — every sudo prompts again;
  currently waived in favor of usability.
- UEFI/grub password — alternative: enable Secure Boot (see above), which
  also covers boot-chain integrity; pick one.

**Triage with data** (run, read, decide — likely docker/flatpak artifacts):

```bash
sudo find / -xdev -perm -0002 -type f 2>/dev/null | grep -v '^/var/lib/docker' | head
sudo find / -xdev -nouser -o -xdev -nogroup 2>/dev/null | grep -v /var/lib/docker | head
sudo find /var/log \! -user root \! -group root -type f | head   # ownership fails
```

## Additional finding from the privileged checks

- **Secure Boot disabled** (`mokutil --sb-state`). Reason to consider enabling:
  an unsigned bootloader/kernel can be modified by anything with disk write
  access (including the root-equivalent docker group), and kernel lockdown
  stays inactive. Trade-off: signing setup via MOK, and any out-of-tree
  kernel modules (VPN drivers etc.) would need enrolling. Decide deliberately
  rather than by default.

## Apt trust hygiene (sudo)

- Remove stale global anchors: `sudo rm /etc/apt/trusted.gpg.d/spotify*.gpg
  /etc/apt/trusted.gpg.d/ngrok.asc`. Reason: those repos are gone, and keys in
  `trusted.gpg.d` can vouch for **any** package source, not just their own.
- Move `warpdotdev.gpg` from `trusted.gpg.d` to `/etc/apt/keyrings/` and point
  `warpdotdev.list`'s `signed-by` at it. Reason: scoped trust — a vendor key
  should only answer for the vendor's repo.

## Code-level nits

- `export_claude` echoes the proxy address to the terminal. Reason: DESIGN.md
  says functions never print secret values; print "proxy set" instead.
- The vendored keys `setup/files/{chatgpt,netbird}.asc` are TOFU. Reason:
  verify once against vendor docs — NetBird `EFE3 7DF0 47DF 7CCD F1FC 54FA
  83F7 9AD0 2977 8355` (uid "Wiretrustee", their pre-rename name), ChatGPT
  `3BFA 0E4A E8B8 CC16 A2D9 BA68 4A3B 4A56 6C46 60E4` (uid "Codex Linux
  Repository") — and record the verification in a comment in the tasks files.
- AWS CLI zip and GCM .deb downloads are version-pinned but not checksummed.
  Reason: neither vendor publishes checksums for those artifacts; TLS-only
  TOFU is the accepted trade-off — revisit if hashes appear.
- Vendored installer scripts in `setup/files/` are pinned at vendor time.
  Reason: that is the point (no unpinned `curl | bash`), but refresh them
  deliberately when updating the tools they install.
- Legacy RSA-2048 `~/.ssh/id_rsa` alongside the FIDO2 `id_ed25519_sk`.
  Reason: old key type widens attack surface; retire once nothing depends on it.
- `kvm` group membership. Reason: `/dev/kvm` access widens kernel attack
  surface; drop it if no non-root VMs/emulators are used.
- `gnome-remote-desktop.service` runs with RDP disabled and no credentials.
  Reason: unused listener surface; disable the unit if never planned.
