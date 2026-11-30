# omarchy-macos — install steps. Each step is idempotent: re-running the installer repairs a
# broken install without duplicating anything. Sourced by bin/omarchy-macos (zsh).

# ================================================================ 1. preflight

step_preflight() {
  step "Checking this Mac"
  [[ $(uname -s) == Darwin ]] || die "omarchy-macos only runs on macOS."
  [[ $(uname -m) == arm64 ]] || die "Apple silicon (M1 or later) is required."
  local major="$(sw_vers -productVersion | cut -d. -f1)"
  (( major >= 14 )) || die "macOS 14 Sonoma or later is required (this Mac has $(sw_vers -productVersion))."
  [[ $EUID -ne 0 ]] || die "Run as your normal user, not with sudo."
  ok "macOS $(sw_vers -productVersion) on Apple silicon"

  if ! xcode-select -p >/dev/null 2>&1; then
    warn "Xcode Command Line Tools are needed (compilers for the native apps)."
    xcode-select --install 2>/dev/null || true
    info "Finish the installer window that just opened, then re-run: omarchy-macos install"
    exit 1
  fi
  ok "Command Line Tools"

  if [[ ! -x $BREW ]]; then
    info "Installing Homebrew (it will ask for your password)…"
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" || die "Homebrew install failed."
  fi
  eval "$($BREW shellenv)"
  ok "Homebrew"
}

# ================================================================ 2. packages

step_packages() {
  step "Installing packages (Brewfile)"
  $BREW bundle --file="$OM_REPO/Brewfile" || die "brew bundle failed — see the output above."
  ok "Rift, SketchyBar, Starship, media-control, Python, jq, btop, JetBrains Mono Nerd Font"

  if [[ -n $OM_WITH_APPS ]]; then
    $BREW bundle --file="$OM_REPO/Brewfile.apps" || warn "Some optional apps failed to install."
  fi

  # Alacritty: Homebrew disabled its cask (2026-09-01, Gatekeeper), so use the official release.
  if [[ ! -d /Applications/Alacritty.app ]]; then
    info "Downloading Alacritty (official GitHub release)…"
    local tag dmg mnt
    tag="$(curl -fsSL https://api.github.com/repos/alacritty/alacritty/releases/latest | /usr/bin/python3 -c 'import json,sys; print(json.load(sys.stdin)["tag_name"])')" \
      || die "Could not reach GitHub to download Alacritty."
    dmg="$(mktemp -d)/Alacritty.dmg"
    curl -fsSL -o "$dmg" "https://github.com/alacritty/alacritty/releases/download/$tag/Alacritty-$tag.dmg" || die "Alacritty download failed."
    mnt="$(hdiutil attach -nobrowse -readonly "$dmg" | awk -F'\t' '/\/Volumes\//{print $NF; exit}')"
    cp -R "$mnt/Alacritty.app" /Applications/ && hdiutil detach -quiet "$mnt"
    ok "Alacritty $tag"
    warn "Alacritty isn't notarized: the first time you open it, macOS blocks it. Allow it in"
    info "System Settings → Privacy & Security → \"Open Anyway\" (one time only)."
  else
    ok "Alacritty"
  fi

  # The Omarchy logo font (MIT, basecamp/omarchy) — used for the bar's logo and OmaCast.
  if [[ ! -f $HOME/Library/Fonts/omarchy.ttf ]]; then
    curl -fsSL -o "$HOME/Library/Fonts/omarchy.ttf" \
      https://raw.githubusercontent.com/basecamp/omarchy/quattro/default/fonts/omarchy/omarchy.ttf \
      && ok "Omarchy logo font" || warn "Could not download the Omarchy font (the bar logo will be blank)."
  else
    ok "Omarchy logo font"
  fi
}

# ================================================================ 3. build

step_build() {
  step "Building native apps"
  mkdir -p "$OM_BIN" "$HOME/Applications"

  # JankyBorders, patched so borders don't linger in Mission Control on macOS 27, and so they hug
  # the rounded corners of windows that don't report a corner radius (Alacritty).
  local jb="$HOME/.local/src/JankyBorders" pin="a7297ca"
  mkdir -p "$OM_STATE"
  if [[ ! -d $jb/.git ]]; then
    git clone --quiet https://github.com/FelixKratz/JankyBorders.git "$jb" || die "Could not clone JankyBorders."
  fi
  (
    cd "$jb"
    git fetch --quiet origin 2>/dev/null || true
    git reset --quiet --hard "$pin"
    git -c user.name=omarchy-macos -c user.email=omarchy-macos@localhost am --quiet \
      "$OM_REPO/patches/jankyborders-mission-control.patch" "$OM_REPO/patches/jankyborders-corner-radius.patch"
    make >"$OM_STATE/build-borders.log" 2>&1
  ) || die "JankyBorders build failed — see ${OM_STATE/#$HOME/~}/build-borders.log"
  install_file "$jb/bin/borders" "$OM_BIN/borders" 755
  ok "JankyBorders (window borders)"

  mkdir -p "$OM_STATE"
  zsh "$OM_REPO/src/barpanel/build.sh" >"$OM_STATE/build-barpanel.log" 2>&1 || die "BarPanel build failed — see ${OM_STATE/#$HOME/~}/build-barpanel.log"
  ok "BarPanel (panels: calendar, audio, Wi-Fi, Bluetooth, power, display, media, agents, menu)"

  zsh "$OM_REPO/src/omacast/build.sh" >"$OM_STATE/build-omacast.log" 2>&1 || die "OmaCast build failed — see ${OM_STATE/#$HOME/~}/build-omacast.log"
  ok "OmaCast (launcher on ⌘Space)"
}

# ================================================================ 4. scripts + configs

step_files() {
  step "Installing commands"
  local f
  for f in "$OM_REPO"/bin/*(.); do install_file "$f" "$OM_BIN/${f:t}" 755; done
  mkdir -p "$HOME/.local/share/theme"
  for f in "$OM_REPO"/share/theme/*(.); do install_file "$f" "$HOME/.local/share/theme/${f:t}" 755; done
  mkdir -p "$HOME/.local/share/theme/templates"
  for f in "$OM_REPO"/share/theme/templates/*(.); do install_file "$f" "$HOME/.local/share/theme/templates/${f:t}" 644; done
  ok "theme, omarchy-macos, rift-ws, rift-autoback, rift-fullscreen, agent-usage → ~/.local/bin"
  if [[ ":$PATH:" != *":$OM_BIN:"* ]] || ! grep -qs '.local/bin' "$HOME/.zshrc"; then
    print -r -- 'export PATH="$HOME/.local/bin:$PATH"   # omarchy-macos' >> "$HOME/.zshrc"
    dim "added ~/.local/bin to PATH in ~/.zshrc"
  fi
  if ! grep -qs 'omarchy-macos/shell.zsh' "$HOME/.zshrc"; then
    # Omarchy's shell goes first, so the user's own settings further down override it
    { print -r -- 'source "$HOME/.config/omarchy-macos/shell.zsh"   # Omarchy shell (omarchy-macos)'
      cat "$HOME/.zshrc" 2>/dev/null; } > "$HOME/.zshrc.om-new" && mv "$HOME/.zshrc.om-new" "$HOME/.zshrc"
    dim "enabled Omarchy's shell in ~/.zshrc (history, completion, fzf, zoxide, aliases)"
  fi
  if ! grep -qs 'omarchy-macos/prompt.zsh' "$HOME/.zshrc"; then
    # replace a plain starship init with ours (adds the Omarchy spacing between commands)
    sed -i '' '/^eval "\$(starship init zsh)"/d' "$HOME/.zshrc" 2>/dev/null || true
    print -r -- 'source "$HOME/.config/omarchy-macos/prompt.zsh"   # Starship (Omarchy prompt)' >> "$HOME/.zshrc"
    dim "enabled the Starship prompt in ~/.zshrc"
  fi

  step "Installing themes"
  mkdir -p "$HOME/.config/themes"
  rsync -a "$OM_REPO/themes/" "$HOME/.config/themes/"
  ok "$(ls -d "$OM_REPO"/themes/*/ | wc -l | tr -d ' ') themes → ~/.config/themes"
  if [[ -z $OM_NO_WALLPAPERS ]]; then
    zsh "$OM_REPO/install/wallpapers.sh" || warn "Wallpapers download failed — themes still work (they draw a logo wallpaper)."
  fi
}

step_configs() {
  step "Installing configs"
  local src rel
  for src in "$OM_REPO"/config/**/*(.); do
    rel="${src#$OM_REPO/config/}"
    install_file "$src" "$HOME/.config/$rel"
  done
  chmod +x "$HOME/.config/sketchybar/sketchybarrc" "$HOME/.config/sketchybar/plugins/"*.sh
  ok "Rift, SketchyBar, Alacritty, Starship, shell, git → ~/.config"
  [[ -d $OM_BACKUP ]] && dim "your previous files were backed up to ${OM_BACKUP/#$HOME/~}"
}

# ================================================================ 5. services

step_services() {
  step "Starting services"
  local plist label
  mkdir -p "$HOME/Library/LaunchAgents"
  for plist in "$OM_REPO"/launchagents/*.plist; do
    label="${${plist:t}%.plist}"
    render "$plist" > "$HOME/Library/LaunchAgents/${plist:t}.tmp"
    if ! cmp -s "$HOME/Library/LaunchAgents/${plist:t}.tmp" "$HOME/Library/LaunchAgents/${plist:t}"; then
      mv "$HOME/Library/LaunchAgents/${plist:t}.tmp" "$HOME/Library/LaunchAgents/${plist:t}"
    else
      rm "$HOME/Library/LaunchAgents/${plist:t}.tmp"
    fi
    launch_agent "$label"
  done
  ok "BarPanel, OmaCast, borders (LaunchAgents, start at login)"

  $BREW services restart sketchybar >/dev/null 2>&1 || $BREW services start sketchybar >/dev/null 2>&1
  ok "SketchyBar"

  rift service install >/dev/null 2>&1 || true
  rift service restart >/dev/null 2>&1 || rift service start >/dev/null 2>&1 || true
  ok "Rift"
}

# ================================================================ 6. macOS settings

step_macos() {
  step "macOS settings"
  if ask "Hand ⌘Space to OmaCast (turns off Spotlight's ⌘Space shortcut)?" y; then
    defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add 64 \
      "<dict><key>enabled</key><false/><key>value</key><dict><key>parameters</key><array><integer>65535</integer><integer>49</integer><integer>1048576</integer></array><key>type</key><string>standard</string></dict></dict>"
    /System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u 2>/dev/null || true
    ok "⌘Space → OmaCast"
  fi
  if ask "Auto-hide the macOS menu bar and Dock (the top bar replaces them)?" y; then
    defaults write NSGlobalDomain _HIHideMenuBar -bool true
    defaults write com.apple.dock autohide -bool true
    # Never slide out (a 1000 s hover), and shrink to a sliver: Mission Control always shows the
    # Dock, and no setting can stop that without turning off SIP. Pinned apps are removed (OmaCast
    # launches apps); the old layout is saved first: `defaults import com.apple.dock <backup>` restores it.
    mkdir -p "$HOME/.local/state/omarchy-macos"
    local dockbak="$HOME/.local/state/omarchy-macos/dock-backup.plist"
    [[ -f $dockbak ]] || defaults export com.apple.dock "$dockbak"
    defaults write com.apple.dock autohide-delay -float 1000
    defaults write com.apple.dock autohide-time-modifier -float 0
    defaults write com.apple.dock tilesize -int 4
    defaults write com.apple.dock persistent-apps -array
    defaults write com.apple.dock persistent-others -array
    defaults write com.apple.dock magnification -bool false
    defaults write com.apple.dock show-recents -bool false
    # Tiling needs Spaces to stay in order (Mission Control would otherwise reshuffle them).
    defaults write com.apple.dock mru-spaces -bool false
    killall Dock 2>/dev/null || true
    ok "menu bar + Dock hidden, Spaces keep their order"
  fi
}

# ================================================================ 7. theme + chrome

step_theme() {
  step "Applying a theme"
  local t="${OM_THEME:-$(cat "$HOME/.local/state/theme/current" 2>/dev/null || echo tokyo-night)}"
  "$OM_BIN/theme" set "$t" | sed 's/^/    /'
  "$OM_BIN/theme" previews >/dev/null 2>&1 && dim "theme previews drawn for OmaCast"
  if [[ -d "/Applications/Google Chrome.app" && ! -x /usr/local/libexec/theme-chrome-policy ]]; then
    if ask "Let themes recolor Google Chrome too (one-time admin password)?" n; then
      "$OM_BIN/theme-setup-chrome"
    else
      dim "skipped — run theme-setup-chrome any time"
    fi
  fi
}

step_nvim() {
  step "Neovim (Omarchy's LazyVim)"
  OM_REPO="$OM_REPO" "$OM_BIN/omarchy-nvim-setup" || warn "Neovim setup failed (run: omarchy-nvim-setup)"
}

# ================================================================ 8. permissions

step_skills() {
  step "Agent skills"
  [[ -n $OM_NO_SKILLS ]] && { dim "skipped (--no-skills)"; return; }
  zsh "$OM_REPO/install/skills.sh" || warn "couldn't install the agent skills (run: omarchy-macos skills)"
}

step_permissions() {
  step "Permissions (one-time, in System Settings)"
  cat <<'EOF'
    macOS asks for these the first time each part is used. To grant them up front:

      Accessibility       Rift  (tiling, keybinds)          ← required
                          OmaCast (paste from clipboard history / emoji)
      Screen Recording    SketchyBar (only for app icons in the tray — optional)
      Location            BarPanel (weather + Wi-Fi network names — optional)
      Automation          BarPanel → System Events, Music, Spotify (asked when used)
EOF
  if ask "Open the Accessibility settings now?" y; then
    open "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
  fi
}

step_done() {
  step "Done"
  cat <<EOF
    omarchy-macos is installed. Try:

      ⌘Space            OmaCast launcher (apps, calculator, currency, clipboard, emoji, notes)
      ⌥1…9, ⌥B/E/M/N/P/T/V   switch workspace         ⌥⇧ + key   move window there
      ⌘↩                new terminal                   ⌥⇧F        fullscreen
      ⌘ʳY               theme picker                   theme set <name>

    Keybindings: docs/keybindings.md · Update later with: omarchy-macos update
EOF
}
