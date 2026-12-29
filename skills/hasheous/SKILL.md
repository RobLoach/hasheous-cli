---
name: hasheous
description: Identifies retro game ROMs by their file or hash (CRC32, MD5, SHA-1, SHA-256), finds their game, platform, publisher, description, and IGDB, TheGamesDB, RetroAchievements, and other metadata IDs, and downloads their box art, screenshots, logos, and other thumbnails, using the hasheous command-line tool and the Hasheous database. Use when the user wants to identify, verify, or match a ROM, look up a ROM hash, get game info from a ROM, download cover art, box art, or a thumbnail for a game, or mentions Hasheous.
license: MIT
compatibility: Requires the hasheous CLI from https://github.com/robloach/hasheous-cli (Bash 4.3+, curl or GNU Wget 1.15+, and jq; on macOS, Bash from Homebrew) and network access to hasheous.org.
metadata:
  author: Rob Loach
  version: "0.3.0"
allowed-tools: Bash(hasheous lookup:*) Bash(hasheous search:*) Bash(hasheous thumb:*) Bash(hasheous platforms:*) Bash(hasheous status:*) Bash(hasheous config show:*)
---

# Hasheous

`hasheous` is a command-line client for [Hasheous](https://hasheous.org), from [github.com/robloach/hasheous-cli](https://github.com/robloach/hasheous-cli). Run `hasheous --help` or `hasheous COMMAND --help` for every flag.

## Before you start

1. Run `command -v hasheous`. If it prints nothing, the CLI wasn't installed with this skill; follow [Install hasheous](#install-hasheous) below.
2. It uses https://hasheous.org without any setup, and lookups need no API key. If a command fails with a config error, or something seems wrong, run `hasheous status` and tell the user what it says: it shows the server, the settings, and any missing tools. Never ask for, print, or read the API keys, the config file, or the `HASHEOUS_*` variables in mise's `[env]` (`mise env` prints them).

## Rules

- **Ask before changing anything.** Get the user's go-ahead before `config set`, `thumb --force` (it replaces an existing file), and `hasheous api` with POST to anything other than `/Lookup/ByHash`. Lookups, and `thumb` without `--force`, are always fine; `thumb` only creates new files.
- **Read with `--json`.** Add `--json` and parse with `jq` when you need data. Leave it off when the user just wants to see the result.
- **A 404 means no match.** Exit code 5 with "not found in any signature database" means Hasheous doesn't know that ROM; it's not an error to retry.
- **Lookups are cached.** `lookup` and `thumb` reuse what Hasheous said about a ROM in the last week (a day for no match), so looking again is quick. Add `--refresh` only when the user says Hasheous has changed, or asks for fresh results.
- **Exit code 7 means slow down.** Hasheous limits requests, and `hasheous` has already waited and retried. When looking up many files, pause before carrying on (the error says how long), and don't run several `hasheous` commands at once.
- `-u`, `-k`, and `-c` go before the command: `hasheous -c FILE lookup game.bin`.

## Workflows

### Identify ROMs

1. Run `hasheous lookup FILE` on the ROM or its `.zip`. Show the user the result as it prints.
2. For several files, pass them all to one `lookup`, e.g. `hasheous lookup roms/*.zip`. It prints one row per file (per file inside a zip holding several), with `not found` for ROMs Hasheous doesn't know, and carries on past failures. It exits 5 if any didn't match. Add `--json` for an array of `{target, result}` objects, or `{target, error, status}` for failures.
3. For a ROM's ID in one database, such as to link it to RetroAchievements, use `--id SOURCE`, e.g. `hasheous lookup FILE --id RetroAchievements`.

### Get box art or other images

1. Run `hasheous thumb FILE -t DIR` to save the image Hasheous has, usually box art, into `DIR`. Tell the user the path it printed. For several ROMs, pass them all, e.g. `hasheous thumb roms/*.zip -t DIR`: ROMs without an image are reported and skipped, and images saved before are skipped, so running it again fills in what's missing.
2. If it exits 5 with "no thumbnail", or the user wants a different image, try TheGamesDB: `hasheous thumb FILE -t DIR --source thegamesdb --image boxart`. `--image` also takes `fanart`, `screenshot`, `clearlogo`, `banner`, and `titlescreen`.
3. If the file exists already, `thumb` stops with exit 2. Ask the user before adding `--force`, or pick another folder.
4. With no ROM file or hash, but a TheGamesDB ID (for example from `hasheous search`), run `hasheous thumb --thegamesdb-id ID -t DIR`, adding `--image` for a kind other than box art.
5. A `.zip` holding several files can't be used with `thumb`; ask the user which file inside it they mean, and pass its hash from `unzip -v ZIP` with `--type crc`.

### Find a game by title

Hasheous identifies ROMs by hash, so a ROM file or hash gives the best answer: look for the file first, e.g. in the user's ROM folders. Without one, run `hasheous search "TITLE"`, adding `--platform NAME` to narrow it, and ask the user which result they mean. The IDs it lists are TheGamesDB's.

### Find a platform

Run `hasheous platforms "NAME"` with words from the platform's full name, e.g. `hasheous platforms "mega drive"`. If nothing matches, try other words from the name before telling the user it isn't there.

## Commands

| Command | Does | Notable options |
|---|---|---|
| `lookup FILE\|HASH` | Identify a ROM. A file is hashed with MD5 and SHA-1, plus CRC32 when `crc32` or `gzip` is installed. With `unzip`, a `.zip` has each file inside looked up, under a `==> NAME <==` heading when there are several. A file that doesn't match is retried without its iNES or 512-byte copier header; a hash's type is told by its length (8 CRC32, 32 MD5, 40 SHA-1, 64 SHA-256). | `--sources TOSEC,NoIntros,...`, `--fields Platform,Metadata,...`, `--id IGDB` (print only that ID), `--description` (only the game's AI-written description, in Markdown), `--type file\|crc\|md5\|sha1\|sha256`, `--json` |
| `search TITLE` | Find games by title in TheGamesDB, with their TheGamesDB IDs. Needs a Hasheous client API key (from an app registered on hasheous.org, not a TheGamesDB key); when it exits 3 saying so, ask the user to run `hasheous config set client_api_key` themselves. | `--platform NAME`, `--page`, `--json` |
| `thumb FILE\|HASH` | Save the ROM's thumbnail (usually box art) as `ROM-NAME.jpg`, or `GAME-NAME.jpg` for a hash, in the current folder; TheGamesDB images add their kind, e.g. `ROM-NAME-screenshot.jpg`. Tell the user where it went. | `--source thegamesdb` with `--image boxart\|fanart\|screenshot\|clearlogo\|banner\|titlescreen`, `--thegamesdb-id ID` (instead of a ROM), `--target DIR` (folder for the default name, created if needed), `--output PATH\|-`, `--force` (replace), `--type` |
| `platforms [NAME]` | Platforms in the database, or those whose name contains `NAME`, ignoring case (fetches them all, then caches them for a day). Names are spelled out, so search for words, not abbreviations: `"super nintendo"`, not `snes`. | `--page`, `--take`, `--refresh` (with `NAME`, skip the cache), `--json` |
| `status` | Whether the server is up, the settings in effect (API keys only shown as set or not), and which tools are installed, with what each is for. Exits 6 if the server can't be reached, or 3 if the config file has a problem. | |
| `cache show`, `cache clear` | Show the cache folder, its lookups, and size; or clear it. Only clear it when the user asks. | `--lookups`, `--platforms` (with `clear`) |
| `update` | Replace the installed `hasheous` with the latest from GitHub. Only run it when the user asks to update the CLI. When mise installed it, it exits 1 saying so; run `mise upgrade` instead. | |
| `config show` | Settings in effect (API keys masked). `hasheous config set --help` says what each setting is, including the difference between `api_key` and `client_api_key`. | |
| `api METHOD PATH` | Any [API](https://hasheous.org/swagger/index.html) endpoint, relative to `/api/v1` | `--data JSON\|@FILE\|-` |

## Useful JSON fields

From `hasheous lookup ... --json`:

- `.name`, `.platform.name`, `.publisher.name`: the game, its platform, and publisher.
- `.signature.rom`: the matched ROM's `name`, `size`, `crc`, `md5`, `sha1`, and `signatureSource` (the DAT it came from, such as TOSEC).
- `.metadata[]`: IDs in other databases. Keep entries with `.status == "Mapped"`; `.source` is the database (IGDB, TheGamesDb, RetroAchievements, ...), `.id` its ID, and `.link` its page.
- `.attributes[]`: extra details, by `.attributeName`. `AIDescription` has the game's description in `.value` (Markdown, written by AI), and `Logo` has the thumbnail's API path in `.link` (`thumb` downloads it). Leaving `Attributes` out of `--fields` drops them.

## Install hasheous

This skill runs the `hasheous` CLI, which isn't part of the skill. **When you install this skill, make sure the CLI is installed in the same step**, so the skill works the first time it's used. If you find the CLI missing later, while using the skill, installing it changes the user's machine, so ask first, and only continue with a yes.

1. Run `hasheous --version`. If it prints a version, the CLI is already installed: stop here, and leave it as it is. Only reinstall it when the user asks to update it.
2. Check the requirements: `bash --version` must show 4.3 or newer (macOS comes with 3.2; the user needs `brew install bash`), and `command -v jq` plus `command -v curl` or `command -v wget` must each print a path (wget must be GNU Wget 1.15+, not BusyBox). If something is missing, tell the user what and how to get it. Don't run a package manager yourself.
3. If `command -v mise` prints a path, ask the user whether to install it with mise instead. On a yes, run `mise use -g 'github:robloach/hasheous-cli[asset_pattern=hasheous]'` and skip to step 5.
4. Otherwise, download the script into `~/.local/bin`:

   ```bash
   mkdir -p ~/.local/bin
   curl -fsSL -o ~/.local/bin/hasheous https://raw.githubusercontent.com/robloach/hasheous-cli/HEAD/hasheous
   ```

   Without curl, use `wget -qO ~/.local/bin/hasheous` with the same URL. If the download fails with a 404, the repository may be private; when `gh auth status` shows a GitHub login, download it with that instead:

   ```bash
   gh api -H 'Accept: application/vnd.github.raw' repos/robloach/hasheous-cli/contents/hasheous >~/.local/bin/hasheous
   ```

   Then make it runnable: `chmod +x ~/.local/bin/hasheous`.
5. Run `hasheous --version`. If the command isn't found, use `~/.local/bin/hasheous` for now, and tell the user to add `~/.local/bin` to their `PATH`. After a mise install, use `mise exec -- hasheous` instead, and tell the user to activate mise in their shell.
6. To update the CLI when the user asks, run `hasheous update`, or `mise upgrade` if mise installed it. If `update` doesn't exist yet, repeat steps 4 and 5.
