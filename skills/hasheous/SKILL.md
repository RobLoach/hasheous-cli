---
name: hasheous
description: Identifies retro game ROMs by their file or hash (CRC32, MD5, SHA-1, SHA-256) and finds their game, platform, publisher, and IGDB, TheGamesDB, and other metadata IDs, using the hasheous command-line tool and the Hasheous database. Use when the user wants to identify, verify, or match a ROM, look up a ROM hash, or mentions Hasheous.
license: MIT
compatibility: Requires the hasheous CLI from https://github.com/robloach/hasheous-cli (Bash 4.2+, curl or GNU Wget 1.15+, and jq) and network access to hasheous.org.
metadata:
  author: Rob Loach
  version: "0.1.0"
allowed-tools: Bash(hasheous lookup:*) Bash(hasheous platforms:*) Bash(hasheous status:*) Bash(hasheous config show:*)
---

# Hasheous

`hasheous` is a command-line client for [Hasheous](https://hasheous.org), from [github.com/robloach/hasheous-cli](https://github.com/robloach/hasheous-cli). Run `hasheous --help` or `hasheous COMMAND --help` for every flag.

## Before you start

1. Run `command -v hasheous`. If it prints nothing, follow [Install hasheous](#install-hasheous) below.
2. It uses https://hasheous.org without any setup, and lookups need no API key. If a command fails with a config error, run `hasheous config show` and tell the user what it says. Never ask for, print, or read the API key or the config file.

## Rules

- **Ask before changing anything.** Get the user's go-ahead before `config set`, and `hasheous api` with POST to anything other than `/Lookup/ByHash`. Lookups are always fine.
- **Read with `--json`.** Add `--json` and parse with `jq` when you need data. Leave it off when the user just wants to see the result.
- **A 404 means no match.** Exit code 5 with "not found in any signature database" means Hasheous doesn't know that ROM; it's not an error to retry.
- `-u`, `-k`, and `-c` go before the command: `hasheous -c FILE lookup game.bin`.

## Commands

| Command | Does | Notable options |
|---|---|---|
| `lookup FILE\|HASH` | Identify a ROM. A file is hashed with MD5 and SHA-1, plus CRC32 when `crc32` or `gzip` is installed. With `unzip`, a `.zip` has each file inside looked up, under a `==> NAME <==` heading when there are several. A file that doesn't match is retried without its iNES or 512-byte copier header; a hash's type is told by its length (8 CRC32, 32 MD5, 40 SHA-1, 64 SHA-256). | `--sources TOSEC,NoIntros,...`, `--fields Platform,Metadata,...`, `--id IGDB` (print only that ID), `--description` (only the game's AI-written description, in Markdown), `--type file\|crc\|md5\|sha1\|sha256`, `--json` |
| `thumb FILE\|HASH` | Save the ROM's thumbnail (usually box art) as `ROM-NAME.jpg`, or `GAME-NAME.jpg` for a hash, in the current folder. Tell the user where it went. | `--source thegamesdb` with `--image boxart\|fanart\|screenshot\|clearlogo\|banner\|titlescreen`, `--target DIR` (folder for the default name, created if needed), `--output PATH\|-`, `--force` (replace), `--type` |
| `platforms [NAME]` | Platforms in the database, or those whose name contains `NAME` (fetches them all, then caches them for a day) | `--page`, `--take`, `--refresh` (with `NAME`, skip the cache), `--json` |
| `status` | Check the server is up | |
| `config show` | Settings in effect (API key masked) | |
| `api METHOD PATH` | Any [API](https://hasheous.org/swagger/index.html) endpoint, relative to `/api/v1` | `--data JSON\|@FILE\|-` |

## Useful JSON fields

From `hasheous lookup ... --json`:

- `.name`, `.platform.name`, `.publisher.name`: the game, its platform, and publisher.
- `.signature.rom`: the matched ROM's `name`, `size`, `crc`, `md5`, `sha1`, and `signatureSource` (the DAT it came from, such as TOSEC).
- `.metadata[]`: IDs in other databases. Keep entries with `.status == "Mapped"`; `.source` is the database (IGDB, TheGamesDb, RetroAchievements, ...), `.id` its ID, and `.link` its page.

## Install hasheous

Installing changes the user's machine, so ask first, and only continue with a yes.

1. Check the requirements: `bash --version` must show 4.2 or newer, and `command -v jq` plus `command -v curl` or `command -v wget` must each print a path (wget must be GNU Wget 1.15+, not BusyBox). If something is missing, tell the user what and how to get it. Don't run a package manager yourself.
2. Download the script into `~/.local/bin`:

   ```bash
   curl -fsSL --create-dirs -o ~/.local/bin/hasheous https://raw.githubusercontent.com/robloach/hasheous-cli/HEAD/hasheous
   chmod +x ~/.local/bin/hasheous
   ```

3. Run `hasheous --version`. If the command isn't found, use `~/.local/bin/hasheous` for now, and tell the user to add `~/.local/bin` to their `PATH`.
