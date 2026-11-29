# omarchy-macos — shared helpers for the install steps (sourced by bin/omarchy-macos; zsh).

typeset -g OM_REPO="${OM_REPO:-$HOME/.local/share/omarchy-macos}"
typeset -g OM_STATE="$HOME/.local/state/omarchy-macos"
typeset -g OM_BIN="$HOME/.local/bin"
typeset -g OM_BACKUP="$OM_STATE/backups/$(date +%Y%m%d-%H%M%S)"
typeset -g BREW="/opt/homebrew/bin/brew"
export PATH="/opt/homebrew/bin:/opt/homebrew/sbin:$OM_BIN:$PATH"

# ---------------------------------------------------------------- output

if [[ -t 1 ]]; then
  _c_dim=$'\e[2m' _c_bold=$'\e[1m' _c_acc=$'\e[38;5;208m' _c_ok=$'\e[32m' _c_warn=$'\e[33m' _c_err=$'\e[31m' _c_off=$'\e[0m'
fi

step()  { print -r -- ""; print -r -- "${_c_acc}${_c_bold}==>${_c_off}${_c_bold} $*${_c_off}"; }
info()  { print -r -- "    $*"; }
ok()    { print -r -- "    ${_c_ok}✓${_c_off} $*"; }
warn()  { print -r -- "    ${_c_warn}!${_c_off} $*"; }
die()   { print -r -- "${_c_err}✗ $*${_c_off}" >&2; exit 1; }
dim()   { print -r -- "    ${_c_dim}$*${_c_off}"; }

# ask "Question?" → 0 for yes. Non-interactive or --yes answers the default (2nd arg: y|n).
ask() {
  local q="$1" def="${2:-y}" a
  if [[ -n $OM_YES || ! -t 0 ]]; then [[ $def == y ]]; return; fi
  local hint="[Y/n]"; [[ $def == n ]] && hint="[y/N]"
  read -r "a?    $q $hint " || true
  a="${a:-$def}"
  [[ $a == [yY]* ]]
}

# ---------------------------------------------------------------- files

# Back up an existing file/dir (once per run) before it is replaced.
backup() {
  local target="$1"
  [[ -e $target || -L $target ]] || return 0
  local rel="${target#$HOME/}"
  mkdir -p "$OM_BACKUP/${rel:h}"
  cp -RP "$target" "$OM_BACKUP/$rel" 2>/dev/null || true
}

# install_file <src> <dest> [mode]: copy, backing up a different existing file.
install_file() {
  local src="$1" dest="$2" mode="${3:-}"
  mkdir -p "${dest:h}"
  if [[ -e $dest ]] && cmp -s "$src" "$dest"; then return 0; fi
  backup "$dest"
  cp "$src" "$dest"
  [[ -n $mode ]] && chmod "$mode" "$dest"
  return 0
}

# Fill __HOME__ / __USER__ placeholders (LaunchAgent templates).
render() { sed -e "s|__HOME__|$HOME|g" -e "s|__USER__|$USER|g" "$1"; }

have() { command -v "$1" >/dev/null 2>&1; }

launch_agent() {   # launch_agent <label>: (re)load ~/Library/LaunchAgents/<label>.plist
  local plist="$HOME/Library/LaunchAgents/$1.plist"
  launchctl bootout "gui/$(id -u)/$1" 2>/dev/null || true
  launchctl bootstrap "gui/$(id -u)" "$plist" 2>/dev/null || launchctl load -w "$plist" 2>/dev/null || true
}
