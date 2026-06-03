#!/usr/bin/env bash
#
# setup.sh — bootstrap a fresh Mac for web dev.
# Idempotent: safe to run more than once.
#
# Usage:
#   chmod +x setup.sh
#   ./setup.sh

set -euo pipefail

# --- helpers ----------------------------------------------------------------
log()  { printf "\033[1;34m==>\033[0m %s\n" "$1"; }
ok()   { printf "\033[1;32m  ok\033[0m %s\n" "$1"; }
warn() { printf "\033[1;33m  !!\033[0m %s\n" "$1"; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# --- 1. Xcode Command Line Tools --------------------------------------------
if ! xcode-select -p >/dev/null 2>&1; then
  log "Installing Xcode Command Line Tools..."
  xcode-select --install
  warn "Finish the GUI installer, then re-run this script."
  # Block until it's actually there in case the user wants to keep going.
  until xcode-select -p >/dev/null 2>&1; do sleep 10; done
  ok "Xcode Command Line Tools installed"
else
  ok "Xcode Command Line Tools present"
fi

# --- 2. Homebrew ------------------------------------------------------------
if ! command -v brew >/dev/null 2>&1; then
  log "Installing Homebrew..."
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi

# Load brew into THIS shell (Apple Silicon -> /opt/homebrew, Intel -> /usr/local)
if [[ -x /opt/homebrew/bin/brew ]]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
elif [[ -x /usr/local/bin/brew ]]; then
  eval "$(/usr/local/bin/brew shellenv)"
else
  warn "Could not find brew after install — check the Homebrew output above."
  exit 1
fi
ok "Homebrew ready ($(brew --version | head -n1))"

# --- 3. Install everything in the Brewfile ----------------------------------
log "Installing packages from Brewfile (this is the slow part)..."
brew bundle --file="$SCRIPT_DIR/Brewfile"
ok "Brewfile complete"

# fzf key bindings + completion
if [[ ! -f "$HOME/.fzf.zsh" ]]; then
  "$(brew --prefix)/opt/fzf/install" --key-bindings --completion --no-update-rc
  ok "fzf key bindings installed"
fi

# --- 3b. Xcode + iOS simulator ----------------------------------------------
# Xcode comes from the App Store (~15 GB+). You must be signed in to the
# App Store app for `mas install` to work.
if [[ ! -d "/Applications/Xcode.app" ]]; then
  log "Installing Xcode from the App Store (large download)..."
  if mas install 497799835; then
    ok "Xcode installed"
  else
    warn "Xcode install failed — open the App Store, sign in, then re-run this script."
  fi
fi

if [[ -d "/Applications/Xcode.app" ]]; then
  log "Configuring Xcode + iOS simulator (needs sudo)..."
  sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
  sudo xcodebuild -license accept
  sudo xcodebuild -runFirstLaunch
  # Download the iOS platform + simulator runtime (Xcode 15+).
  xcodebuild -downloadPlatform iOS \
    || warn "Couldn't auto-download iOS — grab it via Xcode > Settings > Components."
  ok "Xcode ready for iOS"
fi

# --- 4. Language runtimes via mise ------------------------------------------
if command -v mise >/dev/null 2>&1; then
  log "Setting up runtimes with mise..."
  mise use -g node@lts
  # mise use -g python@3.12   # uncomment if you want python too
  mise exec -- corepack enable   # gives you pnpm/yarn pinned per-project
  ok "node (LTS) installed; corepack enabled"
fi

# --- 5. SSH key for GitHub --------------------------------------------------
SSH_KEY="$HOME/.ssh/id_ed25519"
mkdir -p "$HOME/.ssh"
chmod 700 "$HOME/.ssh"

if [[ ! -f "$SSH_KEY" ]]; then
  log "Generating an SSH key..."
  read -rp "  Email for the SSH key: " ssh_email
  ssh-keygen -t ed25519 -C "$ssh_email" -f "$SSH_KEY"
  eval "$(ssh-agent -s)"
  ssh-add --apple-use-keychain "$SSH_KEY"
  ok "SSH key generated"
else
  ok "SSH key already exists"
fi

# ~/.ssh/config with macOS keychain integration (written once)
SSH_CONFIG="$HOME/.ssh/config"
if ! grep -q "UseKeychain yes" "$SSH_CONFIG" 2>/dev/null; then
  cat >> "$SSH_CONFIG" <<'EOF'

Host *
  AddKeysToAgent yes
  UseKeychain yes
  IdentityFile ~/.ssh/id_ed25519
EOF
  ok "~/.ssh/config configured"
fi

# --- 6. Shell config (zsh) --------------------------------------------------
ZSHRC="$HOME/.zshrc"
MARKER="# >>> mac-setup managed >>>"
if ! grep -q "$MARKER" "$ZSHRC" 2>/dev/null; then
  log "Adding shell integrations to ~/.zshrc..."
  cat >> "$ZSHRC" <<'EOF'

# >>> mac-setup managed >>>
# Homebrew
if [[ -x /opt/homebrew/bin/brew ]]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
fi
# mise — runtime versions
eval "$(mise activate zsh)"
# starship prompt
eval "$(starship init zsh)"
# zoxide — smarter cd (use `z <dir>`)
eval "$(zoxide init zsh)"
# fzf
[[ -f ~/.fzf.zsh ]] && source ~/.fzf.zsh
# aliases (interactive shells only)
alias ls='eza --icons --group-directories-first'
alias ll='eza -la --icons --group-directories-first'
alias lg='lazygit'
# <<< mac-setup managed <<<
EOF
  ok "Shell integrations added"
else
  ok "Shell integrations already in ~/.zshrc"
fi

# --- 7. Git identity --------------------------------------------------------
if [[ -z "$(git config --global user.email || true)" ]]; then
  read -rp "  Git user.name:  " git_name
  read -rp "  Git user.email: " git_email
  git config --global user.name  "$git_name"
  git config --global user.email "$git_email"
  git config --global init.defaultBranch main
  git config --global pull.rebase true
  ok "Git identity configured"
else
  ok "Git identity already set ($(git config --global user.email))"
fi

# --- 8. macOS system defaults (optional) ------------------------------------
if [[ -f "$SCRIPT_DIR/macos.sh" ]]; then
  read -rp "Apply macOS system defaults from macos.sh? [y/N] " apply_macos
  if [[ "$apply_macos" =~ ^[Yy]$ ]]; then
    bash "$SCRIPT_DIR/macos.sh"
  fi
fi

# --- done -------------------------------------------------------------------
echo
ok "Setup finished."
if [[ -f "$SSH_KEY.pub" ]]; then
  echo
  warn "Add this SSH key to GitHub (https://github.com/settings/keys):"
  echo
  cat "$SSH_KEY.pub"
  echo
fi
warn "Open a new terminal (or run: source ~/.zshrc) to load everything."
