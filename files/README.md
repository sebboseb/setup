# mac-setup

Bootstrap a fresh Mac. Re-runnable — edit and run again whenever.

## Use it

```bash
git clone <your-repo-url> ~/mac-setup
cd ~/mac-setup
chmod +x setup.sh macos.sh
./setup.sh
```

On a brand-new machine without git yet, grab the files however you can
(AirDrop, USB, `curl` from your repo) and run `setup.sh`.

## What's here

- **`Brewfile`** — every CLI tool and app, declared in one place.
  Add/remove lines, then `brew bundle --file=./Brewfile` to sync.
- **`setup.sh`** — installs Homebrew, runs the Brewfile, sets up node via
  mise, generates an SSH key, configures git, and wires up your `.zshrc`.
- **`macos.sh`** — opt-in system preference tweaks (keyboard repeat, Finder,
  screenshots, Dock). `setup.sh` asks before running it.

## First things to customize

- **Editor / terminal** in `Brewfile` — VS Code + Ghostty are the defaults;
  Cursor and Zed are commented out.
- **Runtimes** in `setup.sh` step 4 — add `mise use -g python@3.12` etc.
- **Aliases** in the `.zshrc` block at the bottom of `setup.sh`.

## After running

1. Open a new terminal (or `source ~/.zshrc`).
2. Add the printed SSH key to https://github.com/settings/keys.
3. `gh auth login` to authenticate the GitHub CLI.
