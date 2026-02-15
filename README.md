# Dotfiles (or rather, just .zshrc)

Lean, cross-platform zsh config. No oh-my-zsh, no frameworks.

## What it does

- Prefix history search (type `docker`, press up, get last `docker` command)
- Shared history across terminals, 1M entries, aggressive dedup
- Tab completion with case-insensitive matching and once-a-day cache
- Git branch + dirty state in prompt (optimized — no full tree scan)
- SSH agent persistence (macOS keychain / keychain / manual fallback)
- Python virtualenv display

## Targets

I use this on macOS, WSL2, Kali Linux, and various VPSs. Missing tools are skipped silently.

## Install

```sh
cp zshrc ~/.zshrc
source ~/.zshrc
```

Machine-specific config (NVM, JAVA_HOME, Android SDK, etc.) goes in `~/.zshlocal`.

## Optional dependencies

| Tool | What it adds |
|---|---|
| [zsh-syntax-highlighting](https://github.com/zsh-users/zsh-syntax-highlighting) | Colors commands as you type (red = invalid) |
| [zsh-autosuggestions](https://github.com/zsh-users/zsh-autosuggestions) | Ghost text from history |
| [keychain](https://www.funtoo.org/Funtoo:Keychain) | Persistent SSH agent on Linux |
| [asdf](https://asdf-vm.com) | Universal version manager |

## Prompt

```
13:37:42 user@host ~/project (venv) (main) $
│        │         │        │       │      └ green = ok, red = last command failed
│        │         │        │       └ yellow = clean, red = dirty
│        │         │        └ cyan, shown when active
│        │         └ green
│        └ blue
└ gray timestamp (pentest logging)
```
