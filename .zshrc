# Universal .zshrc for macOS, Linux and WSL2. Optional tools are listed in README.md.
# Machine-specific config belongs in ~/.zshlocal, which is sourced last.

setopt autocd               # type a directory name to cd into it
setopt interactivecomments  # allow comments on the command line
setopt nonomatch            # pass unmatched globs through as-is, like bash
setopt numericglobsort      # sort file2 before file10

PROMPT_EOL_MARK=''          # no trailing % after output without a newline
WORDCHARS='_-'              # keep foo-bar_baz as one word for ctrl+arrow/ctrl+w

HISTFILE=~/.zsh_history
HISTSIZE=1000000
SAVEHIST=1000000
setopt share_history        # sync across open terminals
setopt extended_history     # keep timestamps when the file is rewritten
setopt hist_ignore_all_dups # keep only the latest copy of a command
setopt hist_save_no_dups
setopt hist_ignore_space    # leading space = don't record (secrets!)
setopt hist_reduce_blanks
setopt hist_verify          # show the expanded !! before running it

alias history='history -i 0'  # everything, with timestamps

bindkey -e  # emacs mode. Must come first: with EDITOR=vim, zsh starts in vi mode.

autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search

# Terminals disagree on what these keys send, so bind every common variant.
_bind_keys() {
    local widget=$1 key
    for key in "${@:2}"; do bindkey "$key" "$widget"; done
}
_bind_keys up-line-or-beginning-search   '^[[A' '^[OA'          # up: history by prefix
_bind_keys down-line-or-beginning-search '^[[B' '^[OB'          # down
_bind_keys beginning-of-line             '^[[H' '^[OH' '^[[1~'  # home
_bind_keys end-of-line                   '^[[F' '^[OF' '^[[4~'  # end
_bind_keys delete-char                   '^[[3~'                # delete
_bind_keys forward-word                  '^[[1;5C'              # ctrl+right
_bind_keys backward-word                 '^[[1;5D'              # ctrl+left
_bind_keys magic-space                   ' '                    # expand !! on space
_bind_keys reverse-menu-complete         '^[[Z'                 # shift+tab: previous match
unfunction _bind_keys

# (N/) drops directories that don't exist. Later lines take priority.
typeset -U path fpath  # no duplicates

path=(${ASDF_DATA_DIR:-$HOME/.asdf}/shims(N/) $path)
path=(~/.local/bin(N/) $path)

# Must be set before compinit.
fpath=(
    /opt/homebrew/share/zsh/site-functions(N/)
    ${ASDF_DATA_DIR:-$HOME/.asdf}/completions(N/)
    $fpath
)

# A full compinit is slow, so run it once a day and trust the cache (-C) otherwise.
autoload -Uz compinit
mkdir -p ~/.cache
_zcompdump=~/.cache/zcompdump
_stale_zcompdump=($_zcompdump(N.mh+24))  # empty unless older than 24 hours
if (( $#_stale_zcompdump )); then
    compinit -d $_zcompdump
    touch $_zcompdump  # compinit doesn't, if nothing changed
else
    compinit -C -d $_zcompdump
fi
unset _zcompdump _stale_zcompdump

_comp_options+=(globdots)  # complete dotfiles, without making `rm *` match them
zstyle ':completion:*' completer _expand _complete
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'  # case-insensitive
zstyle ':completion:*' menu select
zstyle ':completion:*' rehash true                         # find new binaries
zstyle ':completion:*' use-compctl false

# Prompt: 13:37:42 user@host ~/path (venv) (branch) $
setopt promptsubst
VIRTUAL_ENV_DISABLE_PROMPT=1  # we show it ourselves

_update_prompt() {
    # :gs/%/%%/ escapes %, which is special in prompts.
    _prompt_venv=${VIRTUAL_ENV:+" %F{cyan}(${VIRTUAL_ENV:t:gs/%/%%/})%f"}
    _prompt_git=''

    local -x GIT_OPTIONAL_LOCKS=0  # don't get in the way of other git processes
    local ref color=yellow
    ref=$(git symbolic-ref --short HEAD 2>/dev/null) ||
        ref=$(git log -1 --no-show-signature --format=@%h 2>/dev/null) ||
        return 0
    [[ -n $(git status --porcelain 2>/dev/null | head -1) ]] && color=red
    _prompt_git=" %F{$color}(${ref:gs/%/%%/})%f"
}
autoload -Uz add-zsh-hook
add-zsh-hook precmd _update_prompt

PROMPT='%F{245}%*%f %F{blue}%n@%m%f %F{green}%~%f'
PROMPT+='${_prompt_venv}${_prompt_git} %(?.%F{green}.%F{red})$%f '

if ls --color=auto / &>/dev/null; then
    alias ls='ls --color=auto'
else
    alias ls='ls -G'  # older macOS
fi
alias ll='ls -lh'
alias la='ls -lAh'
alias grep='grep --color=auto'

if (( $+commands[dircolors] )); then
    eval "$(dircolors -b)"
    zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS}
fi

# Man page colors
export GROFF_NO_SGR=1  # groff 1.23+ ignores the rest without this
export LESS_TERMCAP_md=$'\e[1;36m'  # bold
export LESS_TERMCAP_me=$'\e[0m'
export LESS_TERMCAP_so=$'\e[1;33m'  # standout (search matches)
export LESS_TERMCAP_se=$'\e[0m'
export LESS_TERMCAP_us=$'\e[1;32m'  # underline
export LESS_TERMCAP_ue=$'\e[0m'

export EDITOR=vim
export GPG_TTY=$TTY  # lets gpg ask for the passphrase when signing commits

# Minimal servers often lack en_US, and setting a missing locale causes warnings.
if locale -a 2>/dev/null | grep -qi 'en_US.utf-*8'; then
    export LANG=en_US.UTF-8
else
    export LANG=C.UTF-8
fi

# Fuzzy ctrl+r (history), ctrl+t (files) and alt+c (cd). Needs fzf 0.48+.
# Errors are hidden because it complains in shells without a terminal.
(( $+commands[fzf] )) && source <(fzf --zsh 2>/dev/null) 2>/dev/null

# Order matters: syntax highlighting must come last.
for _plugin in zsh-autosuggestions zsh-syntax-highlighting; do
    for _dir in /opt/homebrew/share /usr/local/share /usr/share; do
        [[ -f $_dir/$_plugin/$_plugin.zsh ]] || continue
        source $_dir/$_plugin/$_plugin.zsh
        break
    done
done
unset _plugin _dir

# `if` rather than &&, so a missing file doesn't turn the first prompt red.
if [[ -f ~/.zshlocal ]]; then source ~/.zshlocal; fi
