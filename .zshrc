# ==============================================================================
# Universal .zshrc without all the clutter.
# ==============================================================================
# Targets: macOS, WSL2, Kali Linux, hosted VPS
# Structure: shell behavior → display → tool integration → local overrides
#
# Optional dependencies (loaded if present, silently skipped if not):
#
#   zsh-syntax-highlighting — colors commands as you type (red = invalid)
#     macOS:  brew install zsh-syntax-highlighting
#     Debian: apt install zsh-syntax-highlighting
#
#   zsh-autosuggestions — ghost text suggestions from history
#     macOS:  brew install zsh-autosuggestions
#     Debian: apt install zsh-autosuggestions
#
#   asdf — universal version manager (replaces nvm, sdkman, etc.)
#     https://asdf-vm.com/guide/getting-started.html
#
#   keychain — persistent SSH agent across sessions (Linux only)
#     Debian: apt install keychain
#
# Machine-specific config (NVM, Android SDK, JAVA_HOME, etc.) goes in
# ~/.zshlocal which is sourced at the very end and should NOT be synced.
# ==============================================================================


# ┌────────────────────────────────────────────────────────────────────────────┐
# │ SHELL BEHAVIOR                                                             │
# │ How zsh interprets input. These are safe defaults with no side effects.    │
# └────────────────────────────────────────────────────────────────────────────┘

# ------------------------------------------------------------------------------
# Core options
# ------------------------------------------------------------------------------
setopt autocd              # type a directory name to cd into it
setopt interactivecomments # allow # comments in interactive shell
setopt promptsubst         # allow variable/command expansion in prompt string
setopt numericglobsort     # sort filenames with numbers naturally (1, 2, 10)
setopt nonomatch           # pass failed globs through as literals (like bash)
setopt globdots            # tab completion includes dotfiles without typing .

PROMPT_EOL_MARK=""         # suppress the trailing % on partial output lines
WORDCHARS='_-'             # ctrl+arrow treats - and _ as word boundaries

# ------------------------------------------------------------------------------
# History
# ------------------------------------------------------------------------------
# History file grows up to 1M entries. Duplicates are removed aggressively.
# Commands prefixed with a space are not recorded (useful for secrets).
HISTFILE=~/.zsh_history
HISTSIZE=1000000
SAVEHIST=1000000
setopt share_history            # sync history across all open terminals instantly
setopt hist_ignore_all_dups     # when adding a dupe, remove the older entry
setopt hist_expire_dups_first   # expire dupes first when trimming to SAVEHIST
setopt hist_ignore_space        # commands starting with space are private
setopt hist_verify              # show expanded history command before executing
setopt hist_reduce_blanks       # strip extra whitespace before saving
setopt hist_save_no_dups        # don't write duplicate entries to the file

alias history="history 0"       # show full history (default only shows last 16)

# Arrow up/down search history filtered by what you've already typed.
# Type "ssh" then press up — cycles through previous ssh commands only.
# Multiple keycodes are bound because terminals disagree on what arrow keys send:
#   ^[[A/^[[B  = normal mode (most terminals)
#   ^[OA/^[OB  = application mode (some terminals activate this automatically)
#   $terminfo  = whatever your terminal actually reports (most portable)
autoload -U up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
bindkey "^[[A" up-line-or-beginning-search
bindkey "^[[B" down-line-or-beginning-search
bindkey "^[OA" up-line-or-beginning-search
bindkey "^[OB" down-line-or-beginning-search
[[ -n "$terminfo[kcuu1]" ]] && bindkey "$terminfo[kcuu1]" up-line-or-beginning-search
[[ -n "$terminfo[kcud1]" ]] && bindkey "$terminfo[kcud1]" down-line-or-beginning-search

# ------------------------------------------------------------------------------
# Completion
# ------------------------------------------------------------------------------
# IMPORTANT: Anything that adds to fpath (completion directories) MUST go
# before the compinit call below. If you add a new tool with completions,
# add its fpath entry here, not after compinit — otherwise the completions
# won't be available until the next shell session.

[ -d ~/.cache ] || mkdir -p ~/.cache

# Register completion directories for tools that may be installed
[ -d "$HOME/.asdf/completions" ] && fpath=($HOME/.asdf/completions $fpath)
[ -d "/opt/homebrew/share/zsh/site-functions" ] && fpath=(/opt/homebrew/share/zsh/site-functions $fpath)

autoload -Uz compinit
# Performance: only rebuild the completion dump once per day.
# compinit -C skips the security check and reuses the cached dump.
# The (#qN.mh+24) glob matches if the file is older than 24 hours.
setopt extendedglob
if [[ -n ~/.cache/zcompdump(#qN.mh+24) ]]; then
    compinit -d ~/.cache/zcompdump
else
    compinit -C -d ~/.cache/zcompdump
fi
unsetopt extendedglob          # disable — extendedglob makes ^ and # special
                               # in patterns, which breaks things like git log HEAD^

zstyle ':completion:*' menu select                             # arrow-key menu
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'     # case-insensitive
zstyle ':completion:*' completer _expand _complete
zstyle ':completion:*' use-compctl false                       # disable legacy system
zstyle ':completion:*' rehash true                             # pick up new binaries

# ------------------------------------------------------------------------------
# Key bindings
# ------------------------------------------------------------------------------
# Uses emacs mode (ctrl+a = beginning, ctrl+e = end, ctrl+w = delete word, etc.)
# If you prefer vi mode, change -e to -v — but many bindings below assume emacs.
bindkey -e
bindkey ' ' magic-space                        # expand !! and !$ on space
bindkey '^[[3~' delete-char                    # delete key
bindkey '^[[1;5C' forward-word                 # ctrl + right arrow
bindkey '^[[1;5D' backward-word                # ctrl + left arrow
bindkey '^[[H' beginning-of-line               # home
bindkey '^[[F' end-of-line                     # end


# ┌────────────────────────────────────────────────────────────────────────────┐
# │ DISPLAY                                                                    │
# │ What the shell looks like — prompt, colors, aliases.                       │
# └────────────────────────────────────────────────────────────────────────────┘

# ------------------------------------------------------------------------------
# Prompt
# ------------------------------------------------------------------------------
# Format: 13:37:42 user@host ~/path (venv) (branch) $
#
# - Timestamp: always visible for retroactive pentest logging
# - user@host: identifies which machine you're on (important for remote sessions)
# - Virtualenv: shown in cyan when a Python venv is active
# - Git branch: yellow = clean, red = dirty (uncommitted changes)
# - $: green after successful command, red after failure
#
# Performance notes:
# - Git info is computed in a precmd hook (not a subshell in the prompt string)
# - GIT_OPTIONAL_LOCKS=0 prevents lock contention with concurrent git processes
# - git diff --quiet exits on first difference (faster than git status --porcelain
#   which scans the entire tree and formats output)

VIRTUAL_ENV_DISABLE_PROMPT=1   # we handle virtualenv display ourselves

_prompt_venv=""
_prompt_git=""

_prompt_precmd() {
    # Virtualenv
    if [ -n "$VIRTUAL_ENV" ]; then
        _prompt_venv=" %F{cyan}($(basename "$VIRTUAL_ENV"))%f"
    else
        _prompt_venv=""
    fi

    # Git branch + dirty state
    local branch
    branch=$(GIT_OPTIONAL_LOCKS=0 git symbolic-ref --short HEAD 2>/dev/null)
    if [ -n "$branch" ]; then
        if ! GIT_OPTIONAL_LOCKS=0 git diff --quiet 2>/dev/null \
            || ! GIT_OPTIONAL_LOCKS=0 git diff --cached --quiet 2>/dev/null \
            || [[ -n "$(GIT_OPTIONAL_LOCKS=0 git ls-files --others --exclude-standard -- ':/*' 2>/dev/null | head -1)" ]]; then
            _prompt_git=" %F{red}(${branch})%f"
        else
            _prompt_git=" %F{yellow}(${branch})%f"
        fi
    else
        _prompt_git=""
    fi
}

autoload -Uz add-zsh-hook
add-zsh-hook precmd _prompt_precmd

PROMPT='%F{245}%*%f %F{blue}%n@%m%f %F{green}%~%f${_prompt_venv}${_prompt_git} %(?.%F{green}.%F{red})$%f '

# ------------------------------------------------------------------------------
# Colors and aliases
# ------------------------------------------------------------------------------
# Detect GNU vs BSD ls for correct color flag
if ls --color=auto / &>/dev/null; then
    alias ls='ls --color=auto'             # GNU ls (Linux)
else
    alias ls='ls -G'                       # BSD ls (macOS)
fi

alias ll='ls -lh'
alias la='ls -lAh'
alias grep='grep --color=auto'

# Colored man pages via less escape codes
export LESS_TERMCAP_mb=$'\E[1;31m'         # begin blink
export LESS_TERMCAP_md=$'\E[1;36m'         # begin bold
export LESS_TERMCAP_me=$'\E[0m'            # end mode
export LESS_TERMCAP_so=$'\E[01;33m'        # begin standout (search highlight)
export LESS_TERMCAP_se=$'\E[0m'            # end standout
export LESS_TERMCAP_us=$'\E[1;32m'         # begin underline
export LESS_TERMCAP_ue=$'\E[0m'            # end underline

# Use LS_COLORS for completion menu coloring (Linux only — macOS uses LSCOLORS)
if command -v dircolors &>/dev/null; then
    eval "$(dircolors -b)"
    zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
fi


# ┌────────────────────────────────────────────────────────────────────────────┐
# │ ENVIRONMENT                                                                │
# │ Editor, locale, and other exported variables used by external programs.    │
# └────────────────────────────────────────────────────────────────────────────┘

export EDITOR='vim'
export LANG='en_US.UTF-8'

# Only force LC_ALL if the locale exists. On minimal VPS images where the
# locale hasn't been generated, setting LC_ALL causes warnings from many tools.
if locale -a 2>/dev/null | grep -qi 'en_US.utf-*8'; then
    export LC_ALL='en_US.UTF-8'
fi

# Fix GPG signing in Git (gpg needs to know the current tty)
export GPG_TTY=$(tty)


# ┌────────────────────────────────────────────────────────────────────────────┐
# │ TOOL INTEGRATION                                                           │
# │ SSH agent, version managers, PATH. All conditional — nothing breaks if     │
# │ the tool isn't installed.                                                  │
# └────────────────────────────────────────────────────────────────────────────┘

# ------------------------------------------------------------------------------
# SSH agent
# ------------------------------------------------------------------------------
# Goal: type your SSH key passphrase once per session, not on every git/ssh op.
#
# macOS:   system agent handles it — just load saved passphrases from keychain.
# Linux:   keychain (if installed) persists agent across logins and terminals.
# Fallback: manual ssh-agent with env file for cross-terminal persistence.
#           Keys expire after 1 hour for security on shared/remote hosts.

if [[ "$(uname)" == "Darwin" ]]; then
    ssh-add --apple-load-keychain 2>/dev/null
elif command -v keychain &>/dev/null; then
    _ssh_keys=()
    for _f in ~/.ssh/id_*(N); do
        [[ "$_f" == *.pub ]] && continue
        _ssh_keys+=("$_f")
    done
    if (( ${#_ssh_keys} )); then
        eval "$(keychain --eval --quiet --nogui "${_ssh_keys[@]}" 2>/dev/null)"
    fi
    unset _ssh_keys _f
else
    _ssh_agent_env="$HOME/.ssh/agent-env"
    if [ -f "$_ssh_agent_env" ]; then
        . "$_ssh_agent_env" >/dev/null
        kill -0 "$SSH_AGENT_PID" 2>/dev/null || unset SSH_AGENT_PID
    fi
    if [ -z "$SSH_AGENT_PID" ]; then
        eval "$(ssh-agent -s -t 3600)" >/dev/null
        echo "export SSH_AUTH_SOCK=$SSH_AUTH_SOCK" > "$_ssh_agent_env"
        echo "export SSH_AGENT_PID=$SSH_AGENT_PID" >> "$_ssh_agent_env"
        chmod 600 "$_ssh_agent_env"
        ssh-add 2>/dev/null
    fi
    unset _ssh_agent_env
fi

# ------------------------------------------------------------------------------
# asdf version manager
# ------------------------------------------------------------------------------
# Replaces nvm, sdkman, and language-specific version managers.
# Completions are registered in the Completion section above (before compinit).
# This block only sources the main asdf script to make the command available.
if [ -f "$HOME/.asdf/asdf.sh" ]; then
    . "$HOME/.asdf/asdf.sh"
elif [ -d "/opt/homebrew/opt/asdf" ]; then
    . /opt/homebrew/opt/asdf/libexec/asdf.sh
fi

# ------------------------------------------------------------------------------
# PATH
# ------------------------------------------------------------------------------
# Only adds directories that actually exist. Prepends to PATH so these take
# priority over system versions. Add machine-specific paths in ~/.zshlocal.
_add_to_path() { [ -d "$1" ] && PATH="$1:$PATH" }

_add_to_path "$HOME/.local/bin"

export PATH

unfunction _add_to_path


# ┌────────────────────────────────────────────────────────────────────────────┐
# │ OPTIONAL PLUGINS                                                           │
# │ Loaded if installed, silently skipped if not. Order matters:               │
# │ autosuggestions first, syntax highlighting MUST be last.                   │
# └────────────────────────────────────────────────────────────────────────────┘

_source_if_exists() { [ -f "$1" ] && source "$1" }

_source_if_exists /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh
_source_if_exists /opt/homebrew/share/zsh-autosuggestions/zsh-autosuggestions.zsh

# Syntax highlighting MUST be the last plugin sourced — it wraps zle widgets
# and will miss anything registered after it.
_source_if_exists /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
_source_if_exists /opt/homebrew/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh

unfunction _source_if_exists


# ┌────────────────────────────────────────────────────────────────────────────┐
# │ LOCAL OVERRIDES                                                            │
# │ Machine-specific config that should NOT be synced across hosts.            │
# │ Examples: NVM, JAVA_HOME, Android SDK, pnpm, SDKMAN, company VPN certs.    │
# │ This MUST be the last thing sourced so it can override anything above.     │
# └────────────────────────────────────────────────────────────────────────────┘

[ -f ~/.zshlocal ] && source ~/.zshlocal
