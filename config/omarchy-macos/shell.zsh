# omarchy-macos — Omarchy's shell for zsh. A port of basecamp/omarchy default/bash (MIT): its
# history, completion, aliases, functions, fzf and zoxide, with zsh's plugins for what bash's
# readline does there. ~/.zshrc sources this first, so anything set after it overrides it.
# Colors come from the terminal's 16 theme colors, so everything follows `theme set`.

typeset -U path fpath   # no duplicate PATH entries however often this is sourced

# Homebrew, for shells that aren't login shells (a login shell already has it from ~/.zprofile)
[[ -z $HOMEBREW_PREFIX && -x /opt/homebrew/bin/brew ]] && eval "$(/opt/homebrew/bin/brew shellenv zsh)"
path=("$HOME/.local/bin" $path)

# ---- History (Omarchy: 32768 entries, no duplicates, a leading space keeps a command out)
HISTFILE="$HOME/.zhistory"
HISTSIZE=32768
SAVEHIST=32768
setopt share_history hist_ignore_dups hist_ignore_space hist_expire_dups_first hist_verify

# ---- Environment
export BAT_THEME=ansi
export MANROFFOPT="-c"
export MANPAGER="sh -c 'col -bx | bat -l man -p'"   # man pages colored by bat
# fzf in the theme's 16 colors; files listed with fd (hidden ones too, never .git)
export FZF_DEFAULT_OPTS="--color=16 --height=50% --layout=reverse --border=sharp"
export FZF_DEFAULT_COMMAND="fd --type f --hidden --exclude .git"
export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
export FZF_ALT_C_COMMAND="fd --type d --hidden --exclude .git"

# ---- Cached init scripts (Omarchy caches starship's and zoxide's the same way): a tool's
# `init` output is saved once and sourced from disk, and made again when the tool is upgraded.
_om_init() {
  local name=$1 bin=${commands[$2]}
  [[ -n $bin ]] || return 1
  local cache="${XDG_CACHE_HOME:-$HOME/.cache}/omarchy-macos/$name.zsh"
  if [[ ! -s $cache || $bin -nt $cache ]]; then
    mkdir -p "${cache:h}"
    "${@:2}" >| "$cache.$$" 2>/dev/null && mv -f "$cache.$$" "$cache" || { rm -f "$cache.$$"; return 1; }
  fi
  source "$cache"
}

# ---- mise (Omarchy's version manager for node, python, ruby, go, …). With no mise.toml or
# `mise use`, it changes nothing: Homebrew's node and python stay the ones on PATH.
_om_init mise mise activate zsh

# ---- Completion: case-insensitive, with a menu (Omarchy's inputrc). The cache is rebuilt
# once a day so newly installed tools' completions show up.
_om_compinit() {
  setopt local_options extended_glob
  local dump="${ZDOTDIR:-$HOME}/.zcompdump"
  autoload -Uz compinit
  if [[ ! -s $dump || -n $dump(#qN.mh+24) ]]; then compinit -d "$dump"; touch "$dump"
  else compinit -C -d "$dump"; fi
}
_om_compinit
zmodload zsh/complist
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' 'r:|[._-]=* r:|=*' 'l:|=* r:|=*'
zstyle ':completion:*' menu select
zstyle ':completion:*' list-colors ''
zstyle ':completion:*' special-dirs ..
bindkey '^[[Z' reverse-menu-complete   # ⇧Tab steps back through the menu

# ---- Plugins: suggestions from history, syntax colors, ↑/↓ search history for what's typed
_om_share=${HOMEBREW_PREFIX:-/opt/homebrew}/share
ZSH_HIGHLIGHT_MAXLENGTH=512   # long pastes stay instant
[[ -r $_om_share/zsh-autosuggestions/zsh-autosuggestions.zsh ]] &&
  source "$_om_share/zsh-autosuggestions/zsh-autosuggestions.zsh"
[[ -r $_om_share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ]] &&
  source "$_om_share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
if [[ -r $_om_share/zsh-history-substring-search/zsh-history-substring-search.zsh ]]; then
  source "$_om_share/zsh-history-substring-search/zsh-history-substring-search.zsh"
  bindkey '^[[A' history-substring-search-up
  bindkey '^[[B' history-substring-search-down
fi
unset _om_share

# ---- fzf: only the key bindings, like Omarchy (⌃R history, ⌃T files, ⌥C folders)
[[ -r ${HOMEBREW_PREFIX:-/opt/homebrew}/opt/fzf/shell/key-bindings.zsh ]] &&
  source "${HOMEBREW_PREFIX:-/opt/homebrew}/opt/fzf/shell/key-bindings.zsh"

# ---- Window title: the running command, then the folder (Omarchy titles by command)
_om_title_cmd() { local c=${1%%[[:space:]]*}; print -n "\e]2;${c##*/}\a"; }
_om_title_dir() { print -Pn "\e]2;%~\a"; }
autoload -Uz add-zsh-hook
add-zsh-hook preexec _om_title_cmd
add-zsh-hook precmd _om_title_dir

# ---- File system (Omarchy's aliases)
if (( $+commands[eza] )); then
  alias ls='eza -lh --group-directories-first --icons=auto'
  alias lsa='ls -a'
  alias lt='eza --tree --level=2 --long --icons --git'
  alias lta='lt -a'
fi
alias ff="fzf --preview 'bat --style=numbers --color=always {}'"
eff() { local file; file=$(ff) && [[ -n $file ]] && ${=EDITOR:-nvim} "$file" "$@"; }

# cd: a real path goes there; anything else is a zoxide jump, and says where it landed
if _om_init zoxide zoxide init zsh; then
  zd() {
    if (( $# == 0 )); then builtin cd ~
    elif [[ -d $1 || $1 == - ]]; then builtin cd "$@"
    else
      z "$@" || { echo "Error: Directory not found"; return 1; }
      printf "\U000F17A9 "; pwd
    fi
  }
  alias cd=zd
fi

# ---- Directories
alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'

# ---- Tools
alias d='docker'
alias mup='MISE_MINIMUM_RELEASE_AGE=0 mise up'
alias cx='printf "\033[2J\033[3J\033[H" && claude --permission-mode auto'
n() { if (( $# == 0 )); then command nvim .; else command nvim "$@"; fi; }

# ---- Git
alias g='git'
alias gcm='git commit -m'
alias gcam='git commit -a -m'
alias gcad='git commit -a --amend'

# ---- Compression
compress() { tar -czf "${1%/}.tar.gz" "${1%/}"; }
alias decompress="tar -xzf"
