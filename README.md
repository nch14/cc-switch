# cc-switch

A small shell helper that toggles Claude Code environment variables (`ANTHROPIC_AUTH_TOKEN`, `ANTHROPIC_BASE_URL`, `ANTHROPIC_MODEL`) in the current terminal. No file modifications, no `settings.json` replacement — just `export` / `unset` scoped to your shell session.

Works on macOS and Linux, in bash and zsh.

## Why

Claude Code reads `ANTHROPIC_*` env vars from the shell environment. Previously, switching between API endpoints / keys required editing `settings.json` — too coarse-grained and error-prone. cc-switch uses a unified INI-style config and exports env vars directly to the current shell, so each terminal tab can use a different profile independently.

## Install

```sh
./install.sh
```

This copies `cc-switch.sh` to `~/.local/bin/cc-switch.sh`, drops a default config at `~/.cc-switchrc`, and appends a source block to your shell rc file (`~/.zshrc` or `~/.bashrc`, auto-detected from `$SHELL`).

Open a new terminal — or `source` your rc file — and the `cc-switch` command is available.

Custom paths:

```sh
./install.sh --rc ~/.bashrc
./install.sh --install-dir ~/.bin
```

## Usage

```
cc-switch on [profile]     Apply profile to current shell (default if omitted)
cc-switch off              Clear Claude Code env vars from current shell
cc-switch status           Show current env vars
cc-switch list             List configured profiles
cc-switch switch <name>    Make <name> the config default and apply to current shell
cc-switch test             Quick connectivity test against current endpoint
cc-switch help             Show help
```

Each `cc-switch on` exports three required variables plus three optional ones:

| Env var | Required | Source |
|---------|----------|--------|
| `ANTHROPIC_AUTH_TOKEN` | yes | `token` |
| `ANTHROPIC_BASE_URL` | no | `base_url` |
| `ANTHROPIC_MODEL` | no | `model` (default model) |
| `ANTHROPIC_DEFAULT_OPUS_MODEL` | no | `opus` |
| `ANTHROPIC_DEFAULT_SONNET_MODEL` | no | `sonnet` |
| `ANTHROPIC_DEFAULT_HAIKU_MODEL` | no | `haiku` |

`cc-switch off` unsets them all.

## Configuration

`~/.cc-switchrc` is an INI-style file. `[name]` headers define profiles.

```ini
default = zenmux

[zenmux]
token      = sk-ss-v1-your-token-here
base_url   = https://zenmux.ai/api/anthropic
model      = anthropic/claude-sonnet-4.6[1m]
opus       = anthropic/claude-opus-4.7[1m]
sonnet     = anthropic/claude-sonnet-4.6[1m]
haiku      = anthropic/claude-haiku-4.5-20251001
```

Recognized keys per profile (aliases accepted):

| Key | Aliases | Env var set |
|-----|---------|-------------|
| `token` | `auth_token`, `api_key`, `api_token` | `ANTHROPIC_AUTH_TOKEN` |
| `base_url` | `endpoint` | `ANTHROPIC_BASE_URL` |
| `model` | `anthropic_model` | `ANTHROPIC_MODEL` (default) |
| `opus` | `anthropic_default_opus_model` | `ANTHROPIC_DEFAULT_OPUS_MODEL` |
| `sonnet` | `anthropic_default_sonnet_model` | `ANTHROPIC_DEFAULT_SONNET_MODEL` |
| `haiku` | `anthropic_default_haiku_model` | `ANTHROPIC_DEFAULT_HAIKU_MODEL` |

`token` is required; all others are optional.

Claude Code uses internal aliases (`opus`/`sonnet`/`haiku`) when you switch models via `/model` in the CLI. These env vars override what actual model ID each alias maps to, so you can pin versions or route to third-party providers per-role.

Override paths with environment variables:

- `CCSWITCH_CONFIG` — config file path (default `~/.cc-switchrc`)
- `CCSWITCH_INSTALL_DIR` — same as `--install-dir`

## Uninstall

```sh
./install.sh --uninstall
```

Removes the source block from your rc file and deletes `~/.local/bin/cc-switch.sh`. Your `~/.cc-switchrc` is kept; delete it by hand if you want it gone.
