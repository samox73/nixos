{ config, pkgs, pkgs-unstable, nvim-config, ... }:
let
  androidBuildToolsVersion = "34.0.0";
  androidPlatformVersion = "34";
  androidNdkVersion = "26.1.10909125";
  androidComposition = pkgs.androidenv.composeAndroidPackages {
    platformVersions = [ androidPlatformVersion ];
    buildToolsVersions = [ androidBuildToolsVersion ];
    includeNDK = true;
    ndkVersions = [ androidNdkVersion ];
    includeEmulator = true;
    includeSystemImages = true;
    systemImageTypes = [ "google_apis" ];
    abiVersions = [ "x86_64" ];
  };
  rustToolchain = pkgs.rust-bin.stable.latest.default.override {
    extensions = [ "rust-src" "rustfmt" "clippy" ];
    targets = [ "aarch64-linux-android" "x86_64-linux-android" "wasm32-unknown-unknown" ];
  };
  # `phy`: a physics scratchpad — euporie-notebook (a rich terminal Jupyter
  # notebook editor) preloaded with numpy/scipy/matplotlib + physical
  # constants. Real notebook semantics (independent cells, Shift+Enter runs
  # and advances natively — unlike euporie-console, which shares one input
  # history across cells, so up-arrow in a fresh cell recalls the previous
  # one). Opens a throwaway .ipynb path that's never written unless you
  # explicitly save, so it stays a no-clutter scratchpad. Self-contained: own
  # python, kernel, kernelspec.
  phyPython = pkgs.python3.withPackages (ps: with ps; [
    euporie
    ipykernel     # the python kernel euporie drives
    numpy
    scipy
    matplotlib    # inline by default; `%matplotlib tk` = popup fallback (Tk is on by default)
  ]);
  # A dedicated kernelspec whose kernel preloads phy_startup.py at boot. euporie
  # can't print at kernel start, so the constants table is exposed as `consts`.
  phyKernel = pkgs.writeTextDir "share/jupyter/kernels/phy/kernel.json" (builtins.toJSON {
    argv = [
      "${phyPython}/bin/python" "-m" "ipykernel_launcher" "-f" "{connection_file}"
      "--IPKernelApp.exec_files=[\"${./configs/python/phy_startup.py}\"]"
    ];
    display_name = "phy";
    language = "python";
  });
  phy = pkgs.writeShellScriptBin "phy" ''
    if [ $# -eq 0 ]; then echo "usage: phy <notebook.ipynb> [...]" >&2; exit 1; fi
    export JUPYTER_PATH="${phyKernel}/share/jupyter''${JUPYTER_PATH:+:$JUPYTER_PATH}"
    exec ${phyPython}/bin/euporie-notebook --kernel-name phy \
      --edit-mode vi \
      --set-cursor-shape \
      --color-scheme custom \
      --custom-background-color "#2d353b" \
      --custom-foreground-color "#d3c6aa" \
      --accent-color "#a7c080" \
      --syntax-theme zenburn \
      --custom-styles '{"cell input prompt":"fg:#7fbbb3 bold","cell output prompt":"fg:#e69875 bold"}' \
      "$@"
  '';
in {
  imports = [
    ./modules/git.nix
    ./modules/neovim.nix
    ./modules/yazi.nix
    ./modules/nushell.nix
    ./modules/kitty.nix
    ./modules/hyprland.nix
    ./modules/rofi.nix
    ./modules/mako.nix
    ./modules/ai.nix
    ./modules/jupyter-kernels.nix
  ];

  home.stateVersion = "25.11";
  services.copyq = {
    enable = true;
    forceXWayland = false;
  };

  home.pointerCursor = {
    name = "everforest-cursors";
    package = pkgs.everforest-cursors;
    size = 24;
    gtk.enable = true;
  };

  home.packages = with pkgs; [
    tree
    melonds
    prismlauncher        # Minecraft launcher; wrapped with jdk25/21/17 (26.3 needs 25)
    pkgs-unstable.quickshell
    translate-shell
    chromium
    thunderbird
    (spotify.overrideAttrs (old: {
      postInstall = (old.postInstall or "") + ''
        wrapProgram $out/bin/spotify \
          --add-flags "--enable-features=UseOzonePlatform --ozone-platform=wayland"
      '';
    }))
    xournalpp
    krita
    gimp
    rnote
    libwacom
    libinput
    glib
    whatsapp-electron
    signal-desktop
    discord
    grim
    gh
    rofi

    # pdf viewers
    sioyek
    tdf

    kdePackages.okular
    kdePackages.konsole
    slurp
    hyprshot
    wl-clipboard
    mako   # notification daemon; dunst 1.13 didn't repaint its Wayland surface while Hyprland was idle
    libnotify
    kanshi
    pamixer
    playerctl
    brightnessctl
    imagemagick
    loupe
    mpv
    mcp-nixos

    texliveFull
    pympress

    networkmanagerapplet  # nm-connection-editor GUI for WPA-Enterprise (eduroam)
    pavucontrol
    ueberzugpp            # for image previews in yazi file browser
    wl-color-picker
    hyprpicker
    obs-studio
    audacity             # audio recording from mic and system audio
    slack
    zoom-us
    pkgs-unstable.everforest-gtk-theme
    everforest-cursors
    jq                   # JSON processing
    bind.dnsutils        # dig and nslookup
    bitwarden-cli
    oath-toolkit
    litecli
    bat                  # syntax-highlighted cat
    fzf                  # fuzzy finder
    darktable            # RAW photo editor with Nikon NEF support
    gphoto2              # transfer photos from Nikon camera via USB
    nautilus              # GTK file manager
    rclone                # mount Google Drive as local directory
    sshfs                 # mount VSC output directories over SSH
    vscode               # code editor
    obsidian             # markdown editor
    pandoc               # conversion between document formats
    doxygen              # source code documentation generator
    openmpi              # MPI implementation for parallel computing
    openmpi.dev          # MPI headers, mpicc, and pkg-config files for building
    poppler-utils        # PDF command-line tools (pdftotext, pdfinfo, pdftoppm)
    ghostscript          # gs: PDF to PDF/A conversion
    ntfsprogs            # mkfs.ntfs and other NTFS tools
    gitui
    lazygit
    delta
    git-extras
    dyff
    glow
    nix-search-cli
    pkgs-unstable.rtk
    pkgs-unstable.zapp  # ZSA keyboard flashing CLI

    # Android development
    androidComposition.androidsdk  # sdkmanager, adb, platform-tools, cmdline-tools
    gradle
    cargo-ndk
    jdk17                          # Android Gradle Plugin 8.x requires JDK 17

    # Screensharing dependencies
    pipewire
    wireplumber

    # Neovim dependencies
    ripgrep      # for telescope live_grep
    fd           # for telescope find_files
    gcc          # for treesitter compilation
    tree-sitter  # treesitter CLI
    nodejs       # for some LSP servers
    curl         # for mason package downloads
    wget         # for mason package downloads
    zip          # for mason package extraction
    unzip        # for mason package extraction
    gzip         # for mason package extraction
    texpresso    # live rendering latex

    # Go development
    go
    gopls        # Go LSP server
    delve        # Go debugger
    gotools      # goimports, etc.

    # Python development
    (python3.withPackages (ps: with ps; [ jupyterlab numpy matplotlib scipy tensorly ]))
    python3Packages.pip
    python3Packages.virtualenv
    python3Packages.jupytext
    pyright      # Python LSP server
    ruff         # Python formatter, linter, and import sorter
    pkgs-unstable.uv

    # Rust development
    rustToolchain
    rust-analyzer  # Rust LSP server
    wasm-bindgen-cli  # JS bindings for Rust→WASM (version must match the wasm-bindgen crate)

    # C++ development tools
    cmake        # build system
    gnumake      # make command
    pkg-config   # for finding libraries
    clang-tools  # clangd LSP, clang-format, clang-tidy
    gdb          # debugger

    # OpenGL/Graphics libraries
    libGL        # OpenGL library
    libGLU       # OpenGL utility library
    freeglut     # GLUT library
    glew         # GLEW library
    opencv       # OpenCV library
    libx11       # X11 library
    libxi        # X11 input extension
    libxmu       # X11 miscellaneous utilities
    wayland
    libxkbcommon
    libxcursor
    libxrandr

    # Vulkan development
    vulkan-tools             # vulkaninfo, vkcube
    vulkan-validation-layers # validation layers for debugging
    vulkan-loader            # Vulkan ICD loader
    vulkan-headers           # Vulkan headers for compilation
    #glslang                  # glslangValidator: GLSL/HLSL → SPIR-V
    shaderc                  # glslc: GLSL/HLSL → SPIR-V
    #spirv-tools              # SPIR-V assembler, disassembler, validator
    renderdoc                # GPU frame debugger

    #protobuf
    grpc-tools

    kotlin

    font-awesome
    nerd-fonts.commit-mono
    nerd-fonts.symbols-only
    nerd-fonts.jetbrains-mono

    # vhs (terminal-recorder) dependencies
    vhs
    ffmpeg
    ttyd

    # obs keypress display
    showmethekey

    # physics stuff
    quantum-espresso # alternative to VASP, ab-initio simulations
    phy          # euporie-notebook physics scratchpad in kitty (np/scipy/plt + constants)
  ];

  programs.firefox = {
    enable = true;
    configPath = ".config/mozilla/firefox";
    profiles = {
      uni = {
        id = 0;
        path = "7irvrn36.uni";
        isDefault = true;
      };
      private = {
        id = 1;
        settings."browser.privatebrowsing.autostart" = true;
      };
    };
  };

  # Greek via Compose (Caps Lock), g, <letter>; TeX-like mnemonics
  home.file.".XCompose".text = ''
    include "%L"
    <Multi_key> <g> <a> : "α"
    <Multi_key> <g> <A> : "Α"
    <Multi_key> <g> <b> : "β"
    <Multi_key> <g> <B> : "Β"
    <Multi_key> <g> <g> : "γ"
    <Multi_key> <g> <G> : "Γ"
    <Multi_key> <g> <d> : "δ"
    <Multi_key> <g> <D> : "Δ"
    <Multi_key> <g> <e> : "ε"
    <Multi_key> <g> <E> : "Ε"
    <Multi_key> <g> <z> : "ζ"
    <Multi_key> <g> <Z> : "Ζ"
    <Multi_key> <g> <h> : "η"
    <Multi_key> <g> <H> : "Η"
    <Multi_key> <g> <q> : "θ"
    <Multi_key> <g> <Q> : "Θ"
    <Multi_key> <g> <i> : "ι"
    <Multi_key> <g> <I> : "Ι"
    <Multi_key> <g> <k> : "κ"
    <Multi_key> <g> <K> : "Κ"
    <Multi_key> <g> <l> : "λ"
    <Multi_key> <g> <L> : "Λ"
    <Multi_key> <g> <m> : "μ"
    <Multi_key> <g> <M> : "Μ"
    <Multi_key> <g> <n> : "ν"
    <Multi_key> <g> <N> : "Ν"
    <Multi_key> <g> <x> : "ξ"
    <Multi_key> <g> <X> : "Ξ"
    <Multi_key> <g> <o> : "ο"
    <Multi_key> <g> <O> : "Ο"
    <Multi_key> <g> <p> : "π"
    <Multi_key> <g> <P> : "Π"
    <Multi_key> <g> <r> : "ρ"
    <Multi_key> <g> <R> : "Ρ"
    <Multi_key> <g> <s> : "σ"
    <Multi_key> <g> <S> : "Σ"
    <Multi_key> <g> <t> : "τ"
    <Multi_key> <g> <T> : "Τ"
    <Multi_key> <g> <u> : "υ"
    <Multi_key> <g> <U> : "Υ"
    <Multi_key> <g> <f> : "φ"
    <Multi_key> <g> <F> : "Φ"
    <Multi_key> <g> <c> : "χ"
    <Multi_key> <g> <C> : "Χ"
    <Multi_key> <g> <y> : "ψ"
    <Multi_key> <g> <Y> : "Ψ"
    <Multi_key> <g> <w> : "ω"
    <Multi_key> <g> <W> : "Ω"
  '';

  home.file.".config/mozilla/firefox/profiles.ini".force = true;

  xdg.configFile."nvim" = {
    source = nvim-config;
    force = true;
  };

  xdg.configFile."input-remapper-2/config.json" = {
    source = ./configs/input-remapper/config.json;
    force = true;
  };

  xdg.configFile."input-remapper-2/presets/Wacom Intuos Pro M Pad/custom.json" = {
    source = ./configs/input-remapper/wacom-intuos-pro-m-pad.json;
    force = true;
  };

  xdg.configFile."quickshell/samox" = {
    source = ./configs/quickshell;
    recursive = true;
  };

  xdg.mimeApps = {
    enable = true;
    defaultApplications = {
      "text/html" = "firefox.desktop";
      "x-scheme-handler/http" = "firefox.desktop";
      "x-scheme-handler/https" = "firefox.desktop";
      "x-scheme-handler/about" = "firefox.desktop";
      "x-scheme-handler/unknown" = "firefox.desktop";
      "application/pdf" = "firefox.desktop";
    } // builtins.listToAttrs (map (name: {
      inherit name;
      value = "org.gnome.Loupe.desktop";
    }) [
      "image/jpeg" "image/png" "image/gif" "image/webp" "image/tiff" "image/x-tga"
      "image/vnd-ms.dds" "image/x-dds" "image/bmp" "image/vnd.microsoft.icon"
      "image/vnd.radiance" "image/x-exr" "image/x-portable-bitmap" "image/x-portable-graymap"
      "image/x-portable-pixmap" "image/x-portable-anymap" "image/x-qoi" "image/qoi"
      "image/svg+xml" "image/svg+xml-compressed" "image/avif" "image/heic" "image/jxl"
    ]);
  };

  xdg.configFile."hypr/move-windows.nu" = {
    executable = true;
    text = ''
      #!/usr/bin/env nu

      def main [] {
        let current_ws = (hyprctl activeworkspace -j | from json | get id)
        let options = (1..10 | where { $in != $current_ws } | each { $in | into string } | str join "\n")
        let target = (try { $options | rofi -dmenu -p $"Move WS ($current_ws) →" -i | str trim } catch { "" })
        if $target == "" { return }

        hyprctl dispatch hy3:changefocus top
        hyprctl dispatch hy3:movetoworkspace $target

        # Move non-hy3 clients such as floating windows left behind by the tree move.
        for win in (hyprctl clients -j | from json | where { $in.workspace.id == $current_ws }) {
          hyprctl dispatch movetoworkspacesilent $"($target),address:($win.address)"
        }
      }
    '';
  };

  xdg.configFile."hypr/window-picker.nu" = {
    executable = true;
    text = ''
      #!/usr/bin/env nu

      def "main name" [] {
        let window = (hyprctl activewindow -j | from json)
        if ($window.address | is-empty) { return }

        let result = ("" | rofi -dmenu -p "Window name" | complete)
        if $result.exit_code != 0 { return }

        for tag in ($window.tags | where { str starts-with "picker:" }) {
          hyprctl dispatch tagwindow $"-($tag)" $"address:($window.address)"
        }

        let name = ($result.stdout | str trim)
        if ($name | is-not-empty) {
          hyprctl dispatch tagwindow $"+picker:($name | encode base64)" $"address:($window.address)"
        }
      }

      def main [] {
        hyprctl clients -j
        | from json
        | where mapped
        | each { |window|
            let name = (try {
              $window.tags
              | where { str starts-with "picker:" }
              | first
              | str substring 7..
              | decode base64
              | decode utf-8
            } catch { "" })

            [
              $window.address
              $"[($window.workspace.name)]"
              ([$name $window.class] | where { is-not-empty } | str join " · ")
              ($window.title | str replace -a "\n" " ")
            ] | str join (char tab)
          }
        | str join "\n"
        | rofi -dmenu -i -no-custom -p Windows -display-columns 2,3,4 -display-column-separator (char tab)
        | str trim
        | split row (char tab)
        | first
        | if ($in | is-not-empty) { hyprctl dispatch focuswindow $"address:($in)" }
      }
    '';
  };

  xdg.configFile."hypr/rules.conf".text = ''
    windowrule {
      name = android-emulator-class
      match:class = .*[Ee]mulator.*

      float = true
      allows_input = true
    }

    windowrule {
      name = android-emulator-title
      match:title = .*[Ee]mulator.*

      float = true
      allows_input = true
    }

    # Float matplotlib (phy) plot windows from `%matplotlib tk`.
    # The Tk backend sets WM_CLASS to "matplotlib".
    windowrule {
      name = matplotlib-float
      match:class = [Mm]atplotlib

      float = true
    }
  '';

  xdg.configFile."sioyek/prefs_user.config".text = ''
    # Everforest dark colors
    custom_background_color 0.176 0.208 0.231
    custom_text_color 0.827 0.776 0.667
    dark_mode_background_color 0.176 0.208 0.231
    dark_mode_contrast 0.827
    background_color 0.176 0.208 0.231
    startup_commands toggle_custom_color

    # Ctrl+click: SyncTeX inverse search (jump to the LaTeX source in nvim) instead of a Scholar search
    control_click_command synctex_under_cursor

    # Open the current PDF in Firefox (bound in keys_user.config; type `:_f` in the palette: custom commands only list when the typed text starts with `_`)
    new_command _firefox firefox %{file_path}

    # Search engines
    search_url_l https://libgen.li/index.php?req=
    search_url_g https://www.google.com/search?q=
    search_url_s https://scholar.google.com/scholar?q=
  '';

  xdg.configFile."sioyek/keys_user.config".text = ''
    toggle_custom_color <C-<f8>>
    _firefox <C-A-O>
  '';

  xdg.configFile."xournalpp/palette.gpl".text = ''
    GIMP Palette
    Name: Everforest
    #
    45  53  59   bg
    211 198 170  fg
    71  82  88   black
    230 126 128  red
    167 192 128  green
    219 188 127  yellow
    127 187 179  blue
    214 153 182  magenta
    131 192 146  cyan
    232 213 183  bright fg
  '';

  fonts.fontconfig = {
    enable = true;
    antialiasing = true;
  };

  gtk = {
    enable = true;

    theme = {
      name = "Everforest-Dark";
      package = pkgs-unstable.everforest-gtk-theme;
    };

    gtk3.extraConfig.gtk-application-prefer-dark-theme = 1;
    gtk4 = {
      extraConfig.gtk-application-prefer-dark-theme = 1;
      theme = config.gtk.theme;
    };
    # gtk4.extraCss = builtins.readFile "${pkgs-unstable.everforest-gtk-theme}/share/themes/Everforest-Dark/gtk-4.0/gtk.css";
  };

  home.sessionVariables = {
    GTK_THEME = "Everforest-Dark";
    # Make the phy kernelspec discoverable outside the phy wrapper (jututui etc.)
    JUPYTER_PATH = "${phyKernel}/share/jupyter";
    _ZO_FZF_OPTS = "--exact --no-sort --bind=ctrl-z:ignore,btab:up,tab:down --cycle --keep-right --border=sharp --height=20% --info=inline --layout=reverse --tabstop=1 --exit-0 --color=fg:#d3c6aa,bg:#2d353b,hl:#dbbc7f,fg+:#d3c6aa,bg+:#475258,hl+:#dbbc7f,info:#859289,prompt:#a7c080,pointer:#a7c080,marker:#d699b6,spinner:#83c092,header:#7fbbb3,border:#475258";
    ANDROID_HOME = "${androidComposition.androidsdk}/libexec/android-sdk";
    ANDROID_SDK_ROOT = "${androidComposition.androidsdk}/libexec/android-sdk";
    ANDROID_NDK_ROOT = "${androidComposition.androidsdk}/libexec/android-sdk/ndk/${androidNdkVersion}";
    ANDROID_NDK_HOME = "${androidComposition.androidsdk}/libexec/android-sdk/ndk/${androidNdkVersion}";
    # avdmanager writes AVDs under $XDG_CONFIG_HOME/.android while the emulator
    # only searches $HOME/.android by default. Pin both to one explicit path.
    # Absolute (not $HOME) so it's also valid as a literal in nushell's load-env.
    ANDROID_AVD_HOME = "${config.home.homeDirectory}/.android/avd";
    JAVA_HOME = "${pkgs.jdk17}/lib/openjdk";
    GRADLE_OPTS = "-Dorg.gradle.project.android.aapt2FromMavenOverride=${androidComposition.androidsdk}/libexec/android-sdk/build-tools/${androidBuildToolsVersion}/aapt2";
  };
}
