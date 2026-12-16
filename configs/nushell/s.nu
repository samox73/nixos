# Search CopyQ history with Rofi.
export module clipboard {
  export def pick [] {
    let selection = (
      ^copyq eval 'for (i = 0; i < size(); ++i) { var text = str(read(i)).split(String.fromCharCode(10)).join(" ").trim(); if (text) print(i + String.fromCharCode(9) + text + String.fromCharCode(10)); }'
      | ^rofi -dmenu -i -p Clipboard -display-columns 2 -display-column-separator (char tab)
      | str trim
    )
    if $selection != "" {
      ^copyq select ($selection | split row (char tab) | first)
    }
  }
}

# Manage the current NixOS configuration.
export module nix {
  # Rebuild NixOS and activate it live, unless systemd itself changed:
  # re-executing it under the running uwsm session tears the session down
  # (back to greetd), so then the new system only becomes the boot default.
  export def rebuild [] {
    let flake = ($env.HOME | path join .config/nixos)
    let new = (^nix build --no-link --print-out-paths $"($flake)#nixosConfigurations.(sys host | get hostname).config.system.build.toplevel" | str trim)
    let live = (($new | path join systemd | path expand) == ('/run/current-system/systemd' | path expand))
    nixos-rebuild (if $live { 'switch' } else { 'boot' }) --flake $flake --sudo --no-reexec
    if not $live { print 'systemd changed: reboot to use the new system' }
  }

  # Update every flake input, then rebuild and activate NixOS.
  export def update [] {
    ^nix flake update --flake ~/.config/nixos
    rebuild
  }
}

# Manage the editable Neovim configuration.
export module nvim {
  use nix

  export def --wrapped main [...args] {
    ^nvim ...$args
  }

  # Launch Neovim with the editable configuration for testing.
  export def test [...args] {
    with-env { XDG_CONFIG_HOME: ($env.HOME | path join repos) } { ^nvim ...$args }
  }

  # Clone the repository used by `s nvim update`.
  export def init [] {
    let repo = ($env.HOME | path join repos nvim)
    mkdir ($repo | path dirname)
    ^git clone https://github.com/samox73/nvim $repo
  }

  # Commit and push changes, then update Neovim in NixOS.
  export def update [
    --update-plugins # Update all Neovim plugins first.
  ] {
    let repo = ($env.HOME | path join repos nvim)
    if $update_plugins {
      with-env { XDG_CONFIG_HOME: ($env.HOME | path join repos) } {
        ^nvim --headless '+Lazy! update' +qa
      }
    }

    ^git -C $repo add .
    let unchanged = ((^git -C $repo diff --cached --quiet | complete).exit_code == 0)
    if not $unchanged {
      ^git -C $repo commit -m 'Update'
    } else {
      print 'Nvim already up to date'
    }

    ^git -C $repo push
    ^nix flake update nvim-config --flake ~/.config/nixos
    nix rebuild
  }
}

# Manage PhD files.
export module phd {
  # Sync the local directory with Google Drive in both directions.
  export def sync [
    --resync # Rebuild the baseline; needed on first run and after editing .rcloneignore.
  ] {
    let extra = if $resync { [--resync] } else { [] }
    ^rclone bisync ~/studies/phd gdrive:studies/phd --filters-file ~/studies/phd/.rcloneignore --progress --transfers 8 --checkers 16 --drive-chunk-size 64M --resilient --recover ...$extra
  }
}

# Manage Quickshell.
export module quickshell {
  # Restart Quickshell with the samox configuration.
  export def reload [] {
    try { ^pkill quickshell }
    ^qs --daemonize -c samox
  }
}

# Transform strings in files.
export module string {
  # Replace regex matches in one file or recursively across all files.
  export def replace [
    --all (-a)
    --exclude (-e): string
    src: string
    dst: string
    file?: path
  ] {
    # rg lists only text files that match, skipping gitignored and hidden ones.
    let files = if $all {
      ^rg -l -e $src . | complete | get stdout | lines
    } else if $file != null {
      [$file]
    } else {
      error make { msg: "pass a file or --all" }
    }
    let files = if ($exclude | is-not-empty) { $files | where { |f| not ($f =~ $exclude) } } else { $files }
    for f in $files {
      open --raw $f | str replace -a -r $src $dst | save -f $f
    }
  }
}

# Query zoxide paths.
export module zoxide {
  # Interactively select a directory and copy its path to the clipboard.
  export def copy-path [] {
    ^zoxide query -i | str trim | wl-copy
  }
}

# Reload the NixOS configuration and Quickshell together.
export module system {
  use nix
  use quickshell

  # Rebuild NixOS, then restart Quickshell.
  export def reload [] {
    nix rebuild
    quickshell reload
  }
}
