# Dotfiles (or rather, just .zshrc)

Lean, cross-platform zsh config. No oh-my-zsh, no frameworks. I use it on macOS, Kali Linux and various VPSs; WSL2 should work too.

- History search by prefix: type `docker`, press up, get the last `docker` command
- 1M history entries, deduplicated and shared across terminals
- Case-insensitive tab completion, cached for fast startup
- Prompt with git branch, dirty state and Python virtualenv

## Install

```sh
ln -s "$PWD/.zshrc" ~/.zshrc   # or copy it, if you don't keep the checkout
exec zsh
```

Machine-specific config (extra `PATH` entries, NVM, `JAVA_HOME`, ...) goes in `~/.zshlocal`.

## Optional tools

Used if installed, skipped if not. The two plugins are available from both `brew` and `apt`.

| Tool | What it adds |
|---|---|
| [zsh-syntax-highlighting](https://github.com/zsh-users/zsh-syntax-highlighting) | Colors commands as you type (red = invalid) |
| [zsh-autosuggestions](https://github.com/zsh-users/zsh-autosuggestions) | Ghost text from history |
| [fzf](https://github.com/junegunn/fzf) (0.48+) | Fuzzy search for history (ctrl+r), files (ctrl+t) and directories (alt+c) |
| [asdf](https://asdf-vm.com) (0.16+) | Universal version manager |

## Prompt

```
13:37:42 user@host ~/project (venv) (main) $
│        │         │        │       │      └ green = ok, red = last command failed
│        │         │        │       └ yellow = clean, red = dirty, @hash = detached HEAD
│        │         │        └ cyan, shown when active
│        │         └ green
│        └ blue
└ gray timestamp (pentest logging)
```
