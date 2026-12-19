# Hermes Agent — Cloud (Free) + WhatsApp

Hermes AI agent runs **in the cloud** (GitHub Codespaces) — **zero storage used on your phone**.
You talk to it directly from your normal WhatsApp.

## Setup (5 minutes, no card needed)

1. Green **<> Code** button → **Codespaces** tab → **Create codespace on main**
   (wait 3-5 min; Hermes auto-installs)
2. In the terminal run:
   ```
   hermes setup
   ```
   Choose **Nous Portal** (free model) when asked about the provider.
3. Then run:
   ```
   hermes whatsapp
   ```
   A **QR code** appears in the terminal → scan it from
   **WhatsApp → Settings → Linked Devices → Link a Device**
4. Done! Send any message to yourself on WhatsApp — Hermes replies.

## Live browser link (Webapp)

You can also chat with Hermes in a browser instead of WhatsApp.

Live link: https://scaling-space-halibut-5vx7g99wggp92j7q-9120.github.dev

- The link is private: GitHub asks you to sign in before it opens. Only you can use it.
- It works only while this Codespace is running. When the Codespace stops, the link stops with it; if you recreate it, run the script again for the new link.
- Turn it on (this restarts the gateway for a few seconds, so a chat in progress may pause):
  bash deploy/enable-webapp.sh
- Sign in: open the link, then run `hermes webapp --no-open` in the Codespace terminal and open the one-time link it prints. Alternatively, set a password with `hermes webapp password` and sign in with it.
- Keep the port private. Do not change it to public unless you want anyone with
  the link to reach your agent.
- If the link shows "404 Nothing found", you may be using the old
  `app.github.dev` URL, or port 9120 isn't forwarded yet. Rebuild the
  Codespace (Code → Rebuild Container) so `forwardPorts` applies, or forward
  9120 in the Ports tab and set it to private. The local webapp still works
  at http://127.0.0.1:9120.

## Staying connected (less reconnecting)

A Codespace is a temporary machine: it stops after inactivity, and anything
running inside stops with it. Your files and `~/.hermes` survive while the
codespace exists; deleting the codespace deletes them.

- Set a longer idle timeout for **new** codespaces: GitHub → Settings →
  Codespaces → **Default idle timeout** → **4 hours** → Save. (Allowed range:
  5 minutes to 4 hours.) This does not change codespaces that already exist.
- Codespaces that already exist keep the timeout they were created with
  (this one is 30 minutes), and GitHub doesn't allow changing it after
  creation. To get 4 hours on it, stop/delete it and create a new one with
  `gh codespace create -r bittubuilds/hermes-agent-cloud --idle-timeout 4h`
  (or the Code → Codespaces → New tab). Back up `~/.hermes` first if you want
  to keep memory/skills.
- Reopen anytime at https://github.com/codespaces (or VS Code Command Palette →
  "Codespaces: Reopen"). `.devcontainer/bot-start.sh` runs on attach and starts
  the Hermes gateway if it isn't already running. Check it with
  `hermes gateway status`; logs are in `/tmp/bot-start.log` and `~/gateway.log`.
- Free plan quota: 60 hours/month on a 2-core machine. Leaving it on 4 hours
  a day is over the quota (~15 days), so use it when you need it.

## Running 24/7 (no Codespace needed)

A stopped Codespace cannot run the gateway — the process lives inside it, and
autostart only runs when the codespace starts. For replies while the codespace
is closed, run the same Hermes install on a machine that stays on. Free option:
Oracle Cloud Always Free (an Ampere A1 VM; the card is only for account
verification).

The scripts in `deploy/` move your config, credentials, memory, skills and
sessions there:

1. In the Codespace: `bash deploy/backup-hermes.sh` -> note the tarball path.
2. Create an Ubuntu 24.04 Ampere A1 (4 OCPU / 24 GB) Always Free VM and note
   its public IP.
3. On your computer, get the tarball and the deploy script (download them from
   the Codespace editor, or clone the repo), then copy them to the VM:
   `scp hermes-backup.tar.gz deploy-hermes-alwayson.sh user@IP:~`
4. On the VM: `bash ~/deploy-hermes-alwayson.sh ~/hermes-backup.tar.gz`
5. Send a message to your Hermes bot. Check
   `sudo journalctl -u hermes-gateway -f` if there is no reply.

Any always-on Ubuntu/Debian box works (VPS, Raspberry Pi), not just Oracle.

Telegram needs no re-pairing. If you add WhatsApp later, scan a fresh QR code
on the VM. The Codespace can stay for coding; the gateway itself runs on the VM.
If you want the agent to edit the same repo, clone it on the VM (or use VS Code
Remote-SSH to the VM).

Don't commit the backup tarball: it contains API keys and session data.

## Important notes

- Free plan Codespace hours are limited (~60 hrs/month on 2-core). When the
  codespace stops, your Hermes bot pauses. Restart it anytime from
  https://github.com/codespaces
- Codespace data (Hermes memory/skills) persists while the codespace exists.
- The Codespace is not a 24/7 host. See "Running 24/7" above to move the
  gateway to an always-free VM.
