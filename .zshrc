# ~/.zshrc — zsh configuration for this i3wm setup.
# Deliberately dependency free: no oh-my-zsh, no plugins to install.

# ---------------------------------------------------------------- environment
typeset -U path
path=("$HOME/.local/bin" $path)
export PATH

# vim is the default editor for `crontab -e`, `git commit`, `$EDITOR`, ...
# `vi` is already vim thanks to the Debian `vim` package alternatives.
: ${EDITOR:=vim}
: ${VISUAL:=$EDITOR}
: ${PAGER:=less}
export EDITOR VISUAL PAGER

# Debian ships dircolors with coreutils; use it for `ls` colors.
if command -v dircolors >/dev/null 2>&1; then
    eval "$(dircolors -b)"
fi

# -------------------------------------------------------------------- history
HISTFILE="$HOME/.zsh_history"
HISTSIZE=10000
SAVEHIST=10000
setopt append_history
setopt share_history
setopt hist_ignore_dups
setopt hist_ignore_space
setopt hist_reduce_blanks
setopt extended_history

# -------------------------------------------------------------------- options
setopt autocd
setopt interactive_comments
setopt no_beep
setopt complete_in_word
setopt always_to_end
setopt noclobber

# ---------------------------------------------------------------- completion
autoload -Uz compinit
if [[ -f "$HOME/.zcompdump" ]]; then
    compinit -C -i
else
    compinit -i
fi

zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' group-name ''
zstyle ':completion:*:descriptions' format '%F{yellow}%d%f'

# --------------------------------------------------------------------- prompt
# Starship draws the prompt using the layout in ~/.config/starship.toml.
# The env_var module prints STARSHIP_HOST; change it (or drop the export) if
# you do not want a fixed host label.
export STARSHIP_HOST="8.222.234.152"

if command -v starship >/dev/null 2>&1; then
    eval "$(starship init zsh)"
fi

# -------------------------------------------------------------------- aliases
alias ls='ls --color=auto'
alias ll='ls -lah'
alias la='ls -A'
alias l='ls -CF'
alias grep='grep --color=auto'
alias ip='ip --color=auto'
alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'
alias i3rc='$EDITOR ~/.config/i3/config'
alias m3rc='$EDITOR ~/.config/m3-colors/m3-colors.conf'
alias theme='m3wal'
alias dots='cd "${DOTFILES_DIR:-$HOME/dotfiles}"'
alias reload-i3='i3-msg reload'

# ---------------------------------------------------------------------- yazi
# `y` opens yazi and, on exit, changes the shell's directory to the one yazi
# was last in (yazi writes it to the file passed with --cwd-file).
function y() {
    local tmp cwd
    tmp=$(mktemp -t "yazi-cwd.XXXXXX") || return 1
    yazi "$@" --cwd-file="$tmp"
    if cwd=$(cat -- "$tmp" 2>/dev/null) && [[ -n "$cwd" && "$cwd" != "$PWD" ]]; then
        cd -- "$cwd" || echo "Failed to change directory" >&2
    fi
    rm -f -- "$tmp"
}

# ------------------------------------------------------------------- programs
# fastfetch only when it exists (it is an optional package).
if command -v fastfetch >/dev/null 2>&1 && [[ -o interactive ]] && [[ -z ${NO_FASTFETCH:-} ]]; then
    fastfetch
fi
