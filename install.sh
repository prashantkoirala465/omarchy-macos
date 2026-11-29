#!/bin/zsh
# omarchy-macos bootstrap.
#
#   From a clone:   ./install.sh
#   One line:       zsh -c "$(curl -fsSL https://raw.githubusercontent.com/prashantkoirala465/omarchy-macos/main/install.sh)"
#
# Clones the repo to ~/.local/share/omarchy-macos (if it isn't there yet) and runs
# `omarchy-macos install`. Any options are passed through (see `omarchy-macos help`).
set -e
REPO_URL="${OM_REPO_URL:-https://github.com/prashantkoirala465/omarchy-macos.git}"
DEST="$HOME/.local/share/omarchy-macos"
here="${0:A:h}"

if [[ -f $here/install/lib.sh && -f $here/bin/omarchy-macos ]]; then
  # running from a checkout: use it where it is, or link it into place
  if [[ $here != "$DEST" && ! -e $DEST ]]; then
    mkdir -p "${DEST:h}" && ln -s "$here" "$DEST"
  fi
  export OM_REPO="$here"
else
  if ! xcode-select -p >/dev/null 2>&1; then
    print "omarchy-macos needs the Xcode Command Line Tools (for git and the compilers)."
    xcode-select --install 2>/dev/null || true
    print "Finish that installer, then run this command again."
    exit 1
  fi
  if [[ -d $DEST/.git ]]; then
    git -C "$DEST" pull --ff-only --quiet
  else
    mkdir -p "${DEST:h}"
    git clone --quiet "$REPO_URL" "$DEST"
  fi
  export OM_REPO="$DEST"
fi

exec zsh "$OM_REPO/bin/omarchy-macos" install "$@"
