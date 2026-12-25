# craft-anything

Pinned, verified Linux installer for [Craft Anything](https://github.com/storytold/craft-anything) — *"understand how any software works, and craft your own."*

This repository is **not a fork** of the upstream project. All binaries, icons, docs and code come from the official [`storytold/craft-anything`](https://github.com/storytold/craft-anything) GitHub releases (dual-licensed MIT / Apache-2.0). This repo only holds the install script and notes that pin one tested version.

## Install

```bash
./install.sh
```

What it does:

1. Downloads the official Linux release for this machine's architecture from GitHub Releases (`0.7.0` by default; `aarch64` / `x86_64` `.deb`, `riscv64` tarball).
2. Verifies `SHA256SUMS.txt` and, when `gpg` is available, the detached signatures made with the ArtCraft Linux release signing key (`2B76741B414AAD6CD33E631213A005C0B9D7C3ED`).
3. On Debian/Ubuntu, installs the `.deb` with `apt-get`; elsewhere unpacks the tarball under `/usr/local` and links `craft-anything` and `craft-anything-cli` into `/usr/local/bin`.

Options:

| Option | Meaning |
| --- | --- |
| `--version X` | Install a specific upstream release (no leading `v`); default `0.7.0` |
| `--method deb\|tarball` | Force one packaging method (default `auto`) |
| `--prefix DIR` | Install prefix for `--method tarball` (default `/usr/local`) |

Environment variables `CRAFT_ANYTHING_VERSION` and `CRAFT_ANYTHING_PREFIX` do the same as the matching options.

## Installed layout (Debian/Ubuntu `.deb`)

| Path | What |
| --- | --- |
| `/usr/bin/craft-anything` | Desktop app (egui) |
| `/usr/bin/craft-anything-cli` | CLI, every tool, MCP server |
| `/usr/share/applications/ai.storyteller.craft-anything.desktop` | Desktop launcher entry |
| `/usr/share/icons/hicolor/*/apps/ai.storyteller.craft-anything.png` | App icons |

## Use

```bash
craft-anything                                  # desktop app
craft-anything-cli doctor                       # install, engine and agent check
craft-anything-cli commands                     # list every tool
craft-anything-cli mcp                          # MCP server on stdin/stdout
craft-anything-cli setup --client claude_code   # optional: register MCP + skill in a coding agent
craft-anything-cli rebuild https://example.com "Recreate this website"
```

Building a project needs a signed-in coding agent (Claude Code is supported first; other agents via ACP). Inspecting files and websites works without one. See the [upstream README](https://github.com/storytold/craft-anything#readme) for the full guide and the clean-room / Deep mode rules.

## Update

Bump `PINNED_VERSION` in [`install.sh`](./install.sh) (or pass `--version X`) and run `./install.sh` again.

## Uninstall

- **Debian/Ubuntu package:** `sudo apt-get remove craft-anything`
- **Tarball install:** remove `/usr/local/lib/craft-anything`, the `craft-anything` / `craft-anything-cli` symlinks in `/usr/local/bin`, and the matching desktop entry and icons.
