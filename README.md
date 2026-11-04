# Lembar

Lembar is a design canvas for the Mac where an AI agent designs with you. Ask your agent for a landing page, a web app screen or a mobile screen. It builds the design in a `.lembar` file while you watch it appear on the canvas, then you move, retype and recolour anything by hand. A `.lembar` file is plain JSON, so designs can live in git and be reviewed like code.

## Install

```sh
curl -fsSL https://raw.githubusercontent.com/asrafilll/lembar.design/main/install.sh | bash
```

Run the same command again to update.

## What gets installed

- **Lembar.app**, in Applications (or `~/Applications` when Applications isn't writable).
- **Lembar's MCP server**, in `~/.lembar/mcp`. The installer connects it to Claude Code, Codex and Cursor when they're installed, so your agent can read, edit, screenshot and export `.lembar` files, with or without the app open.
- **The `lembar` command**, in `~/.local/bin`. It runs an agent on a file from a terminal, exports PNG or HTML, and has a shell for calling the tools by hand. Run `lembar --help` to see everything. If `~/.local/bin` isn't on your PATH, the installer says so and shows the line to add.

To skip a part, set `LEMBAR_SKIP_APP=1`, `LEMBAR_SKIP_MCP=1` or `LEMBAR_SKIP_CLI=1` before `bash`. To install a particular release, set `LEMBAR_VERSION=v0.3.0`.

## Requirements

- A Mac with Apple silicon.
- Node.js 18 or later, for the MCP server and the `lembar` command (`brew install node`).

## First steps

1. Open Lembar from Applications.
2. Open **Settings › Agents** (⌘,). Claude Code and Codex show up when they're installed on your Mac and signed in. To use a model with an API key, add a key for OpenAI, Google Gemini or Anthropic, or a custom OpenAI-compatible endpoint, then press **Test connection**. Keys are kept encrypted by macOS, never in your files. The same page sets where generated images and stock photos come from.
3. Type what you want in the **Create anything…** bar, or ask your agent, for example: "Use the lembar tools to create `~/designs/cafe.lembar` with a landing page for a coffee shop."

## Downloading by hand

Each [release](https://github.com/asrafilll/lembar.design/releases/latest) has `Lembar_<version>_aarch64.dmg`, the MCP server and CLI bundle `lembar-mcp-<version>.tgz`, `install.sh` and `SHA256SUMS`. The app isn't notarised, so the first time macOS blocks a copy downloaded in a browser, go to System Settings, then Privacy & Security, and click Open Anyway. The installer doesn't need this step.

## Licence

Lembar is released under the MIT License. Copyright (c) 2026 Asrafirrizal.
