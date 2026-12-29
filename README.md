# hasheous-cli

[hasheous-cli](https://github.com/robloach/hasheous-cli) is a command-line client for [Hasheous](https://hasheous.org), the database of ROM hashes and game metadata. Identify ROMs by their file or hash, directly from your terminal.

```console
$ hasheous lookup JumpmanJunior.bin
Name:         Jumpman Junior
Platform:     Commodore 64
Publisher:    Epyx
Year:         1983
ROM:          Jumpman Junior (1983)(Epyx).bin
Size:         16384
Signature:    TOSEC
Hasheous ID:  13633

SOURCE       ID       LINK
IGDB         12296    https://www.igdb.com/games/jumpman-junior
TheGamesDb   24326    https://thegamesdb.net/game.php?id=24326
```

## Requirements

- [Bash](https://www.gnu.org/software/bash/) 4.3+
- [curl](https://curl.se), or [wget](https://www.gnu.org/software/wget/) 1.15+
- [jq](https://jqlang.org)

Needed to look up ROM files:

- `md5sum`, or `md5` on macOS
- `sha1sum`, or `shasum` on macOS

Optional:

- `crc32` or `gzip`, to send a file's CRC32 as well
- `unzip`, to look up the files inside a `.zip`

## Installation

Download [`hasheous`](https://github.com/robloach/hasheous-cli/blob/HEAD/hasheous) into a folder on your `PATH`, such as `~/.local/bin`:

```bash
curl -fsSL --create-dirs -o ~/.local/bin/hasheous https://raw.githubusercontent.com/robloach/hasheous-cli/HEAD/hasheous
chmod +x ~/.local/bin/hasheous
```

Later, `hasheous update` replaces it with the latest version.

Or by cloning the repository:

```bash
$ git clone https://github.com/robloach/hasheous-cli.git
$ install -m 755 hasheous-cli/hasheous ~/.local/bin/hasheous
```

Or with [mise](https://mise.jdx.dev), which needs to be told which release file to use:

```bash
mise use -g 'github:robloach/hasheous-cli[asset_pattern=hasheous]'
```

mise can install jq as well, with `mise use -g jq`. Update a mise install with `mise upgrade`, rather than `hasheous update`.

Run `hasheous status` to ensure dependencies are met:

```bash
$ hasheous status
Dependencies:
bash found (5.2.15)
curl found (7.88.1)
wget found
```

### Platforms

`hasheous` is tested on Ubuntu, Alpine (with BusyBox's tools), macOS, and Windows (Git Bash).

- **macOS** comes with Bash 3.2, so install a newer one, and jq, with [Homebrew](https://brew.sh):
   ```
   brew install bash jq
   ```
- **Alpine** and other BusyBox systems:
   ```
   apk add bash curl jq unzip
   ```
- **Windows**: Use [WSL](https://learn.microsoft.com/windows/wsl/), or Git Bash from [Git for Windows](https://gitforwindows.org) with [jq](https://jqlang.org/download/) on your `PATH`. Git Bash doesn't come with `unzip`, so without it, a `.zip` is looked up as it is, rather than the files inside it, which rarely matches.

## Configuration

`hasheous` works out of the box against [hasheous.org](https://hasheous.org), and lookups need no API key. To use another server, or set an API key, create `~/.config/hasheous-cli.yaml`, following the example in [`.hasheous-cli.example.yaml`](.hasheous-cli.example.yaml):

```yaml
url: https://hasheous.org
api_key: YOUR_API_KEY
```

Alternatively, you can set it by using hasheous yourself:

```bash
hasheous config set url https://hasheous.org
hasheous config set api_key
```

The configuration can be found in the following paths:

1. `~/.config/hasheous/hasheous-cli.yaml`
2. `~/.config/hasheous-cli.yaml`
3. `~/.hasheous-cli.yaml`

`XDG_CONFIG_HOME` is also considered above.

### Environment Variables

| Config key | Flag | Environment variable | What it is |
|---|---|---|---|
| `url` | `-u`, `--url` | `HASHEOUS_URL` | Hasheous server URL. Default: `https://hasheous.org` |
| `api_key` | `-k`, `--api-key` | `HASHEOUS_API_KEY` | Your own Hasheous API key, sent as `X-API-Key`, which hasheous.org calls your Submission API Key. It says who you are, for submitting to Hasheous, such as voting on a match. Lookups, `thumb`, and `search` don't need it. |
| `client_api_key` | `--client-api-key` | `HASHEOUS_CLIENT_API_KEY` | An app's Hasheous client API key, sent as `X-Client-API-Key`. It says which program is asking, and `search` needs it. Create one on hasheous.org, under an app's Client API Keys. It isn't the same as `api_key`, and a TheGamesDB or IGDB key won't work. |
| `timeout` | | `HASHEOUS_TIMEOUT` | Seconds to wait for each request. Default: 30 |
| `http_client` | | `HASHEOUS_HTTP_CLIENT` | `curl` or `wget`. Default: `curl`, if it's installed |
| | `-c`, `--config` | `HASHEOUS_CONFIG` | Config file to read instead of the default locations |

`hasheous config set --help` lists these too.

The `--url`, `--api-key`, and `--config` flags go before the command:

```bash
hasheous -u https://hasheous.example.com status
```

With mise, the environment variables can go in its `[env]`. Keep keys in a file that isn't committed, such as `mise.local.toml` or `~/.config/mise/config.toml`:

```toml
[env]
HASHEOUS_API_KEY = { value = "YOUR_API_KEY", redact = true }
```

Verify configuration with `hasheous config show`, or `hasheous status`, which also checks the server and the tools `hasheous` uses.

## Usage

Run `hasheous --help`, or `hasheous COMMAND --help` for any command, to see all options.

```bash
hasheous lookup game.bin                                   # hash a ROM file and look it up
hasheous lookup game.zip                                   # look up each file in a zip
hasheous lookup roms/*.zip                                 # look up several, as a table
hasheous lookup 6e89d59c                                   # CRC32
hasheous lookup 5d7550788a4d1b47ad81fbbbf5c615a9           # MD5
hasheous lookup 274ed5c2ea2ddc855f67d4c4e61c9d9b7eb68403   # SHA-1
hasheous lookup game.bin --sources TOSEC,NoIntros          # only match these DATs
hasheous lookup game.bin --id IGDB                         # print only the IGDB ID
hasheous lookup game.bin --description                     # print only its description
hasheous lookup game.bin --fields Platform,Metadata --json # only return these fields
hasheous lookup deadbeef --type crc                        # a hash, even if a file has that name
hasheous thumb game.bin                                    # save its thumbnail as game.jpg
hasheous thumb b19ed489 -o smw.jpg                         # a hash's thumbnail, to a file you name
hasheous thumb game.bin -t thumbnails                      # save it in the thumbnails folder
hasheous thumb roms/*.zip -t thumbnails                    # save them all, skipping any saved before
hasheous thumb game.bin -s thegamesdb -i screenshot        # a screenshot from TheGamesDB
hasheous thumb --thegamesdb-id 136                         # box art by TheGamesDB ID, e.g. from search
hasheous search "super mario world"                        # find games by title (needs a client API key)
hasheous search zelda --platform "super nintendo"
hasheous platforms                                         # platforms Hasheous knows about
hasheous platforms --take 100 --page 2
hasheous platforms nintendo                                # platforms whose name contains this
hasheous status                                            # server, settings, and installed tools
hasheous update                                            # update hasheous to the latest version
```

### Lookup

`lookup` takes a file, which it hashes with MD5 and SHA-1 (and CRC32, when `crc32` or `gzip` is installed), or a hash, whose type it tells by its length. With `unzip` installed, a `.zip` has each file inside it looked up instead. When a file doesn't match, and it has a 16-byte iNES header or a 512-byte copier header (common on SNES `.smc` dumps), it's looked up again without the header.

### Thumb

`thumb` saves the image Hasheous has for a ROM, usually its box art. It's named after the ROM file, or the game's name for a hash, with the image's extension, in the current folder, or the folder given with `--target` (created if needed). It won't replace a file unless you add `--force`, and `--output -` writes it to stdout. `--thegamesdb-id ID` gets an image for a TheGamesDB game ID, such as one `search` lists, without a ROM, and saves it as `ID-KIND`, e.g. `136-boxart.jpg`. `--source thegamesdb` gets an image from TheGamesDB instead, picked with `--image`: `boxart` (the front, by default), `fanart`, `screenshot`, `clearlogo`, `banner`, or `titlescreen`. Its name adds the kind, e.g. `game-screenshot.jpg`, so it doesn't clash with Hasheous's own `game.jpg`, or other kinds.

### Search
`search TITLE` finds games by title in TheGamesDB, through Hasheous, and lists their TheGamesDB IDs. `--platform NAME` keeps games on the platforms whose name contains `NAME`. Hasheous only allows searches from registered apps, so it needs a Hasheous client API key, sent as `X-Client-API-Key`. It's the key Hasheous gives apps such as Gaseous and RomM, not a key from TheGamesDB or IGDB, which Hasheous wouldn't accept: create one on hasheous.org, under an app's Client API Keys, then save it with `hasheous config set client_api_key`.

### Platforms

`platforms NAME` lists the platforms whose name contains `NAME`, ignoring case. Hasheous can't search platforms itself, so this fetches all of them, which takes a few seconds, and keeps them in `~/.cache/hasheous` (or `$XDG_CACHE_HOME/hasheous`) for a day. `--refresh` fetches them again. `--sources` takes any of `TOSEC`, `MAMEArcade`, `MAMEMess`, `NoIntros`, `Redump`, `WHDLoad`, `RetroAchievements`, and `FBNeo`.

### Multiple Arguments

Give `lookup` or `thumb` several files or hashes to work through them all.

```bash
$ hasheous lookup ~/Games/snes/*.zip
$ hasheous lookup ~/Games/**/*.zip
$ hasheous thumb ~/Games/snes/*.zip -t ~/Games/snes/thumbnails
```

### API

The [Hasheous API](https://hasheous.org/swagger/index.html) has more endpoints. `hasheous api` allows querying them and responding with JSON:

```bash
$ hasheous api GET /Lookup/ByHash/sha1/274ed5c2ea2ddc855f67d4c4e61c9d9b7eb68403
$ hasheous api GET "/Lookup/Platforms?PageSize=5"
$ hasheous api POST "/Lookup/ByHash?returnFields=Platform" --data '{"crc": "6e89d59c"}'
$ echo '{"crc": "6e89d59c"}' | hasheous api POST /Lookup/ByHash --data -
```

### JSON

Commands print aligned tables. Add `--json` (or `-j`) to get JSON, for use with `jq`:

```bash
# Every metadata ID of a ROM.
hasheous lookup game.bin --fields Metadata --json | jq -r '.metadata[] | select(.status == "Mapped") | "\(.source) \(.id)"'
```

### Cache

`lookup` and `thumb` keep what Hasheous says about each ROM in `~/.cache/hasheous` (or `$XDG_CACHE_HOME/hasheous`): a match for a week, and no match for a day, as Hasheous adds ROMs over time. Looking through a collection again, or getting thumbnails after a lookup, doesn't ask Hasheous again. Add `--refresh` to ask anyway. `platforms NAME` keeps the platform list for a day.

```bash
hasheous cache show                # the folder, how many lookups it holds, and its size
hasheous cache clear               # clear it all, for the server in use
hasheous cache clear --lookups     # or only the lookups, or --platforms
```

### Rate limits

Hasheous limits how many requests can be made in a minute. When it says to slow down, `hasheous` waits as long as Hasheous asks, up to a minute, and tries again, up to 3 times, saying so on stderr. If that isn't enough, it exits 7.

### Exit codes

`hasheous` exits with a code that says what went wrong, with the message on stderr:

| Code | Meaning |
| --- | --- |
| 0 | Success |
| 1 | Any other error, such as a server error or a response that isn't JSON |
| 2 | Usage error, such as something that is neither a file nor a hash |
| 3 | Configuration error: a config file that is missing, unreadable, or has a bad value |
| 4 | Authentication failed (HTTP 401 or 403) |
| 5 | Not found (HTTP 404), such as a hash that matches nothing |
| 6 | Could not reach the server, or it timed out |
| 7 | Hasheous is limiting how many requests can be made (HTTP 429), and still was after waiting and trying again 3 times |

Errors that Bashly catches while reading the command line, such as an unknown option, a missing argument, or a bad `HASHEOUS_*` environment variable, exit 1.

## AI agents

[`skills/hasheous`](skills/hasheous/SKILL.md) is an [Agent Skill](https://agentskills.io) that teaches AI agents how to use `hasheous`. The skill doesn't include the CLI, so ask your agent to install both:

```
Install the Agent SKILL in this repository, and the hasheous CLI it uses if it isn't installed yet: https://github.com/robloach/hasheous-cli
```

The skill's [Install hasheous](skills/hasheous/SKILL.md#install-hasheous) section has the steps the agent follows for the CLI.

### Tab completion (Optional)

To get tab completion, add one of these lines to your shell's startup file:

```bash
source <(hasheous completions bash)  # ~/.bashrc
source <(hasheous completions zsh)   # ~/.zshrc, after compinit
```

## Development

`hasheous` is generated by [Bashly](https://bashly.dev). Don't edit the `hasheous` script directly; edit the files in `src/` and regenerate it:

```bash
bashly generate   # settings.yml makes this the production build
shellcheck hasheous test/approve
test/approve
```

With [mise](https://mise.jdx.dev), `mise install` gets the Ruby, Bashly, and ShellCheck that CI uses, and `mise run generate`, `mise run lint`, and `mise run test` run the same three steps.

## License

[MIT](LICENSE)
