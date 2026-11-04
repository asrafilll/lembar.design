#!/usr/bin/env bash
# Installs Lembar.app, the Lembar MCP server and the `lembar` CLI, then connects the server to
# Claude Code, Codex and Cursor when they are installed.
#   curl -fsSL https://raw.githubusercontent.com/asrafilll/lembar.design/main/install.sh | bash
# Options: LEMBAR_VERSION=v0.1.0 to pin a release, LEMBAR_SKIP_APP=1, LEMBAR_SKIP_MCP=1 or
# LEMBAR_SKIP_CLI=1 to skip a part, LEMBAR_BIN_DIR to put the CLI somewhere other than ~/.local/bin.
set -euo pipefail

REPO="asrafilll/lembar.design"
HOME_DIR="${LEMBAR_HOME:-$HOME/.lembar}"
MCP_DIR="$HOME_DIR/mcp"
BIN_DIR="${LEMBAR_BIN_DIR:-$HOME/.local/bin}"

say() { printf '\033[1m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[33m!\033[0m %s\n' "$*" >&2; }
die() { printf '\033[31mx\033[0m %s\n' "$*" >&2; exit 1; }

# Everything runs from main, so bash has read the whole script before a command can read stdin.
main() {
  [ "$(uname -s)" = "Darwin" ] || die "Lembar's app is macOS only for now."
  [ "$(uname -m)" = "arm64" ] || die "Lembar's app is built for Apple silicon Macs."

  tag="${LEMBAR_VERSION:-}"
  if [ -z "$tag" ]; then
    # The releases page redirects to the latest tag, with no rate limit; the API is the fallback.
    tag="$(curl -fsSLI -o /dev/null -w '%{url_effective}' "https://github.com/$REPO/releases/latest" 2>/dev/null | sed -n 's#.*/releases/tag/##p')"
    if [ -z "$tag" ]; then
      tag="$(curl -fsSL "https://api.github.com/repos/$REPO/releases/latest" 2>/dev/null | sed -n 's/.*"tag_name": *"\([^"]*\)".*/\1/p' | head -n1)"
    fi
    [ -n "$tag" ] || die "Couldn't find the latest release of $REPO. Set LEMBAR_VERSION=v<version> and run this again."
  fi
  version="${tag#v}"
  base="https://github.com/$REPO/releases/download/$tag"
  tmp="$(mktemp -d)"
  trap 'hdiutil detach "$tmp/mnt" -quiet >/dev/null 2>&1 || true; rm -rf "$tmp"' EXIT
  say "Installing Lembar $tag"

  if [ -z "${LEMBAR_SKIP_APP:-}" ]; then
    say "Downloading Lembar.app"
    curl -fL --progress-bar "$base/Lembar_${version}_aarch64.dmg" -o "$tmp/Lembar.dmg"
    hdiutil attach "$tmp/Lembar.dmg" -nobrowse -readonly -quiet -mountpoint "$tmp/mnt"
    apps="/Applications"
    [ -w "$apps" ] || { apps="$HOME/Applications"; mkdir -p "$apps"; }
    if pgrep -xq Lembar; then
      osascript -e 'quit app "Lembar"' >/dev/null 2>&1 || true
      sleep 1
    fi
    rm -rf "$apps/Lembar.app"
    ditto "$tmp/mnt/Lembar.app" "$apps/Lembar.app"
    hdiutil detach "$tmp/mnt" -quiet
    # The app is ad-hoc signed, not notarised. A download through curl isn't quarantined, but a
    # copy that came through a browser would be, so clear the flag to skip Gatekeeper's prompt.
    xattr -dr com.apple.quarantine "$apps/Lembar.app" 2>/dev/null || true
    say "Lembar.app is in $apps"
  fi

  if [ -z "${LEMBAR_SKIP_MCP:-}" ]; then
    command -v node >/dev/null 2>&1 || die "The MCP server needs Node.js 18 or later. Install it (brew install node), then run this again, or set LEMBAR_SKIP_MCP=1."
    node_major="$(node -p 'process.versions.node.split(".")[0]')"
    [ "$node_major" -ge 18 ] || die "The MCP server needs Node.js 18 or later; found $(node -v)."

    say "Installing the MCP server in $MCP_DIR"
    curl -fsSL "$base/lembar-mcp-${version}.tgz" -o "$tmp/mcp.tgz"
    rm -rf "$MCP_DIR"
    mkdir -p "$MCP_DIR"
    tar -xzf "$tmp/mcp.tgz" -C "$MCP_DIR" --strip-components=1
    (cd "$MCP_DIR" && npm install --omit=dev --no-audit --no-fund --loglevel=error >/dev/null </dev/null)
    server="$MCP_DIR/dist/lembar-mcp.js"
    node_bin="$(command -v node)"

    if command -v claude >/dev/null 2>&1; then
      claude mcp remove lembar -s user >/dev/null 2>&1 </dev/null || true
      claude mcp add lembar -s user -- "$node_bin" "$server" >/dev/null </dev/null && say "Connected to Claude Code"
    fi

    codex_config="${CODEX_HOME:-$HOME/.codex}/config.toml"
    if [ -f "$codex_config" ] || command -v codex >/dev/null 2>&1; then
      mkdir -p "$(dirname "$codex_config")"
      touch "$codex_config"
      if grep -q '^\[mcp_servers\.lembar\]' "$codex_config"; then
        warn "Codex already has [mcp_servers.lembar] in $codex_config; left it as it is"
      else
        printf '\n[mcp_servers.lembar]\ncommand = "%s"\nargs = ["%s"]\n' "$node_bin" "$server" >> "$codex_config"
        say "Connected to Codex"
      fi
    fi

    cursor_config="$HOME/.cursor/mcp.json"
    if [ -d "$HOME/.cursor" ]; then
      node - "$cursor_config" "$node_bin" "$server" <<'NODE'
const fs = require("fs");
const [file, command, server] = process.argv.slice(2);
let config = {};
try { config = JSON.parse(fs.readFileSync(file, "utf8")); } catch {}
config.mcpServers = { ...(config.mcpServers ?? {}), lembar: { command, args: [server] } };
fs.writeFileSync(file, JSON.stringify(config, null, 2) + "\n");
NODE
      say "Connected to Cursor"
    fi

    cat <<EOF

For any other MCP client, run the server with:
  $node_bin $server
EOF

    # The CLI ships in the same bundle; this launcher is the one Lembar's File › Install 'lembar' CLI… writes.
    if [ -z "${LEMBAR_SKIP_CLI:-}" ]; then
      mkdir -p "$BIN_DIR"
      printf '#!/bin/sh\n# Lembar CLI, installed by Lembar\nexec "%s" "%s" "$@"\n' "$node_bin" "$MCP_DIR/dist/lembar.js" > "$BIN_DIR/lembar"
      chmod +x "$BIN_DIR/lembar"
      say "Installed the lembar CLI in $BIN_DIR (lembar --help)"
      case ":$PATH:" in
        *":$BIN_DIR:"*) ;;
        *) warn "$BIN_DIR isn't on your PATH; add it in your shell profile: export PATH=\"$BIN_DIR:\$PATH\"" ;;
      esac
    fi
  fi

  say "Done. Open Lembar from Applications, and ask your agent to call the lembar guide tool first."
}

main "$@"
