#!/usr/bin/env bash
# Turn on the Hermes Webapp (browser chat) and print its live link.
#
# Run in the Codespace:  bash deploy/enable-webapp.sh
#
# The Webapp is served by the gateway on port 9120. The gateway reads that
# setting only when it starts, so this script restarts it. A chat in progress
# may pause for a few seconds while that happens.
set -euo pipefail

PORT=9120

hermes config set webapp.enabled true
hermes config set webapp.host 0.0.0.0
hermes config set webapp.port "$PORT"

# Build the browser UI if the installed Hermes does not have it yet.
if ! hermes webapp --status 2>&1 | grep -q 'serving'; then
  hermes webapp --build-only
fi

echo "Restarting the gateway to switch on the Webapp (a chat in progress may pause)..."
hermes gateway restart --yes

# Wait for the Webapp listener to accept connections.
for _ in $(seq 1 30); do
  if curl -s -o /dev/null "http://127.0.0.1:${PORT}/"; then
    break
  fi
  sleep 1
done

CODESPACE_NAME="${CODESPACE_NAME:-}"
DOMAIN="${GITHUB_CODESPACES_PORT_FORWARDING_DOMAIN:-app.github.dev}"
if [ -n "${CODESPACE_NAME:-}" ]; then
  # GitHub's forwarding domain for this Codespace is app.github.dev;
  # github.dev can 404 when the port isn't forwarded.
  CODE=$(curl -s -o /dev/null -w '%{http_code}' --max-time 5 "https://${CODESPACE_NAME}-${PORT}.${DOMAIN}/" 2>/dev/null || echo 000)
  case "$CODE" in
    200|302|401|403) ;;
    *) DOMAIN="github.dev" ;;
  esac
  echo "Live link: https://${CODESPACE_NAME}-${PORT}.${DOMAIN}"
else
  echo "Live link: http://localhost:${PORT} (forward this port in Codespaces)"
fi

echo
echo "If the browser asks Hermes to sign in, run:"
echo "  hermes webapp --no-open"
echo "and open the one-time link it prints. You can also set a password:"
echo "  hermes webapp password"
echo
echo "Keep the port private. Do not set it to public unless you want anyone"
echo "with the link to reach your agent."