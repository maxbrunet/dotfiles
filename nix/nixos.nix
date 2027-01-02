{ lib, pkgs, ... }:

let
  common = import ./common.nix { inherit pkgs; };
in
{
  boot.kernel.sysctl = {
    "net.ipv4.ip_forward" = 1; # needed by k3d's svclb-traefik DaemonSet
  };
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.efi.efiSysMountPoint = "/boot/efi";
  boot.loader.grub = {
    enable = true;
    device = "nodev";
    efiSupport = true;
    enableCryptodisk = true;
  };
  boot.initrd = {
    luks.devices."cryptroot" = {
      allowDiscards = true;
      bypassWorkqueues = true;
      keyFile = "/keyfile.bin";
    };
    secrets = {
      "/keyfile.bin" = "/boot/initrd/keyfile.bin";
    };
  };
  boot.plymouth.enable = true;
  boot.tmp.useTmpfs = true;
  boot.tmp.tmpfsSize = "25%";

  environment.defaultPackages = lib.mkForce [ ];

  environment.loginShellInit = ''
    if [ -z $DISPLAY ] && [ "$(tty)" = "/dev/tty1" ]; then
      exec systemd-cat --identifier=sway sway
    fi
  '';

  environment.pathsToLink = [
    "/share/fzf-tab"
    "/share/zsh-autosuggestions"
    "/share/zsh-syntax-highlighting"
  ];

  environment.sessionVariables = rec {
    # https://k3d.io/stable/usage/advanced/podman/#using-rootless-podman
    DOCKER_HOST = "unix://${DOCKER_SOCK}";
    DOCKER_SOCK = "\${XDG_RUNTIME_DIR}/podman/podman.sock";
    GTK_THEME = ""; # For GTK 4
    NIXOS_OZONE_WL = "1";
    # To ensure ruff and uv are always built from source (e.g. pre-commit)
    # https://github.com/NixOS/nixpkgs/issues/142383#issuecomment-1481800175
    PIP_NO_BINARY = "ruff,ty,uv";
    POETRY_INSTALLER_NO_BINARY = "ruff,ty,uv";
    SSH_AUTH_SOCK = "\${XDG_RUNTIME_DIR}/gcr/ssh";
    XDG_CURRENT_DESKTOP = "sway";
  };

  environment.shells = [ pkgs.zsh ];

  environment.systemPackages =
    common.packages
    ++ (with pkgs; [
      appimage-run
      aspellDicts.en
      bind.dnsutils
      brightnessctl
      ungoogled-chromium
      emote
      engrampa
      evince
      file
      librewolf
      gcc
      gimp
      gnome-calculator
      gnumake
      libreoffice
      libsecret
      lsof
      mousepad
      pavucontrol
      playerctl
      polkit_gnome
      powertop
      psmisc
      pulseaudio
      simple-scan
      system-config-printer
      (thunar.override {
        thunarPlugins = [
          thunar-volman
          thunar-archive-plugin
          thunar-media-tags-plugin
        ];
      })
      thunderbird
      traceroute
      unzip
      vlc
      xdg-terminal-exec
      xdg-utils
      xfce4-exo
      xfconf
      zip
    ]);

  fonts.fontconfig = {
    defaultFonts = {
      emoji = [
        "Noto Color Emoji"
      ];
      monospace = [
        "SauceCodePro Nerd Font"
        "emoji"
      ];
      sansSerif = [
        "Noto Sans"
        "emoji"
      ];
      serif = [
        "Noto Serif"
        "emoji"
      ];
    };
  };
  fonts.enableDefaultPackages = false;
  fonts.packages = with pkgs; [
    noto-fonts
    noto-fonts-cjk-sans
    noto-fonts-cjk-serif
    noto-fonts-color-emoji
    font-awesome
    nerd-fonts.sauce-code-pro
  ];

  gtk.iconCache.enable = true;

  hardware.bluetooth.enable = true;
  hardware.bluetooth.package = pkgs.bluez;
  hardware.bluetooth.powerOnBoot = false;

  hardware.sane.enable = true;
  hardware.sane.extraBackends = [ pkgs.hplip ];

  i18n.defaultLocale = "en_US.UTF-8";
  i18n.extraLocaleSettings = {
    LC_MESSAGES = "en_US.UTF-8";
    LC_TIME = "en_DK.UTF-8"; # ISO 8601 format
  };
  console = {
    font = "Lat2-Terminus16";
    keyMap = "us";
  };

  location.provider = "geoclue2";
  services.geoclue2.appConfig = {
    gammastep = {
      isAllowed = true;
      isSystem = false;
    };
  };
  # Ensure DNS is available.
  systemd.services.geoclue.serviceConfig = {
    ExecStartPre = "${lib.getExe pkgs.getent} hosts api.beacondb.net";
    Restart = "on-failure";
    RestartSec = 3;
    RestartSteps = 4;
    RestartMaxDelaySec = "24s";
  };

  networking.firewall.extraInputRules = ''
    # LocalSend
    meta nfproto ipv4 tcp dport 53317 accept
    meta nfproto ipv4 udp dport 53317 accept
    ip6 saddr { fe80::/10, fc00::/7 } tcp dport 53317 accept
    ip6 saddr { fe80::/10, fc00::/7 } udp dport 53317 accept
  '';

  networking.nftables.enable = true;

  networking.wireless.iwd.enable = true;

  nix.channel.enable = false;
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };
  nix.optimise.automatic = true;
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

  programs.direnv.enable = true;

  programs.git.enable = true;

  programs.gnupg.agent.enable = true;

  programs.localsend.enable = true;
  # LocalSend opens 53317 on all interfaces by default, including public IPv6.
  programs.localsend.openFirewall = false;

  programs.seahorse.enable = true;

  programs.sway = {
    enable = true;
    wrapperFeatures.gtk = true;
    extraPackages =
      with pkgs;
      let
        schema = gsettings-desktop-schemas;
        dataDir = "${schema}/share/gsettings-schemas/${schema.name}";
        gsettings-wrapped = writeScriptBin "gsettings" ''
          export XDG_DATA_DIRS=${dataDir}:$XDG_DATA_DIRS

          ${glib}/bin/gsettings "$@"
        '';
      in
      [
        arc-theme
        alacritty-graphics
        dunst
        gammastep
        gsettings-wrapped
        imv
        libappindicator
        nordic
        numix-icon-theme
        numix-icon-theme-circle
        sway-contrib.grimshot
        swayidle
        swaylock
        waybar
        wdisplays
        wl-clipboard
        wofi
      ];
  };

  programs.wireshark.enable = true;
  programs.wireshark.package = pkgs.wireshark;

  programs.xwayland.enable = false;

  programs.zsh.enable = true;

  security.rtkit.enable = true;

  services.automatic-timezoned.enable = true;
  # Always running unstable as maintainer
  services.automatic-timezoned.package = pkgs.unstable.automatic-timezoned;
  # https://github.com/NixOS/nixpkgs/pull/470359
  systemd.services = {
    automatic-timezoned = {
      after = [ "multi-user.target" ];
      wantedBy = lib.mkForce [ "multi-user.target" ];
    };
    automatic-timezoned-geoclue-agent = {
      wantedBy = lib.mkForce [ ];
    };
  };

  systemd.packages = [ pkgs.gammastep ];

  systemd.user.services = {
    blueman-applet = {
      wantedBy = [ "sway-session.target" ];
      partOf = [ "sway-session.target" ];
      unitConfig = {
        StartLimitIntervalSec = 30;
        StartLimitBurst = 3;
      };
      serviceConfig = {
        Restart = "always";
        RestartSec = 2;
      };
    };
    gammastep.wantedBy = [ "graphical-session.target" ];
  };

  services.avahi.enable = true;

  services.blueman.enable = true;

  services.connman.enable = true;
  services.connman.extraFlags = [ "--nodnsproxy" ]; # For dnscrypt-proxy
  services.connman.wifi.backend = "iwd";
  # For dnscrypt-proxy: https://wiki.archlinux.org/title/ConnMan#/etc/resolv.conf
  systemd.services.connman.serviceConfig.RuntimeDirectory = "connman";

  services.dnscrypt-proxy.enable = true;

  services.fwupd.enable = true;
  services.fwupd.package = pkgs.fwupd;

  # Require authentication for fwupd updates that are otherwise allowed without it.
  security.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
      if ((action.id == "org.freedesktop.fwupd.update-internal" ||
           action.id == "org.freedesktop.fwupd.update-internal-trusted" ||
           action.id == "org.freedesktop.fwupd.update-hotplug-trusted") &&
          subject.local && subject.active) {
        return polkit.Result.AUTH_ADMIN_KEEP;
      }
    });
  '';

  services.gnome.gcr-ssh-agent.enable = true;
  services.gnome.gnome-keyring.enable = true;

  services.gvfs.enable = true;

  services.logind.settings.Login = {
    RuntimeDirectorySize = "20%";
  };

  services.printing.enable = true;
  services.printing.drivers = [ pkgs.hplip ];

  services.pipewire.enable = true;
  services.pipewire.pulse.enable = true;
  services.pipewire.wireplumber.extraConfig = {
    # https://nixos.wiki/wiki/PipeWire#Bluetooth_Configuration
    "monitor.bluez.properties" = {
      "bluez5.enable-sbc-xq" = true;
      "bluez5.enable-msbc" = true;
      "bluez5.enable-hw-volume" = true;
      "bluez5.roles" = [
        "hsp_hs"
        "hsp_ag"
        "hfp_hf"
        "hfp_ag"
      ];
    };
  };

  services.tlp.settings = {
    START_CHARGE_THRESH_BAT0 = 75;
    STOP_CHARGE_THRESH_BAT0 = 80;
    # Wi-Fi power save (TLP default on battery) makes the the Wi-Fi adapter miss
    # beacons and drop the connection on weak networks.
    WIFI_PWR_ON_BAT = "off";
  };

  services.tumbler.enable = true;

  services.upower.enable = true;

  # https://github.com/NixOS/nixpkgs/issues/349572
  systemd.enableStrictShellChecks = true;

  # Delegate cpuset to user slice: https://github.com/k3d-io/k3d/issues/1082
  systemd.services."user@".serviceConfig = {
    Delegate = [ "cpuset" ];
  };

  users.users.maxime = {
    isNormalUser = true;
    extraGroups = [
      "input"
      "lp"
      "scanner"
      "wheel"
      "wireshark"
    ];
    shell = pkgs.zsh;
  };

  virtualisation.containers.registries.settings = {
    unqualified-search-registries = [ "docker.io" ];
  };

  virtualisation.podman.enable = true;
  virtualisation.podman.dockerCompat = true;
  virtualisation.podman.defaultNetwork.settings = {
    dns_enabled = true;
  };

  xdg.icons.fallbackCursorThemes = [ "Nordic-cursors" ];

  xdg.mime = rec {
    defaultApplications = {
      "application/pdf" = "org.gnome.Evince.desktop";
      "application/x-extension-htm" = "librewolf.desktop";
      "application/x-extension-html" = "librewolf.desktop";
      "application/x-extension-shtml" = "librewolf.desktop";
      "application/x-extension-xht" = "librewolf.desktop";
      "application/x-extension-xhtml" = "librewolf.desktop";
      "application/xhtml+xml" = "librewolf.desktop";
      "image/avif" = "imv-folder;imv.desktop";
      "image/bmp" = "imv-folder;imv.desktop";
      "image/gif" = "librewolf.desktop";
      "image/heif" = "imv-folder;imv.desktop";
      "image/jpeg" = "imv-folder;imv.desktop";
      "image/jpg" = "imv-folder;imv.desktop";
      "image/pjpeg" = "imv-folder;imv.desktop";
      "image/png" = "imv-folder;imv.desktop";
      "image/svg+xml" = "librewolf.desktop";
      "image/tiff" = "imv-folder;imv.desktop";
      "image/x-bmp" = "imv-folder;imv.desktop";
      "image/x-pcx" = "imv-folder;imv.desktop";
      "image/x-png" = "imv-folder;imv.desktop";
      "image/x-portable-anymap" = "imv-folder;imv.desktop";
      "image/x-portable-bitmap" = "imv-folder;imv.desktop";
      "image/x-portable-graymap" = "imv-folder;imv.desktop";
      "image/x-portable-pixmap" = "imv-folder;imv.desktop";
      "image/x-tga" = "imv-folder;imv.desktop";
      "image/x-xbitmap" = "imv-folder;imv.desktop";
      "text/html" = "librewolf.desktop";
      "text/plain" = "org.xfce.mousepad.desktop";
      "text/x-readme" = "org.xfce.mousepad.desktop";
      "x-scheme-handler/chrome" = "librewolf.desktop";
      "x-scheme-handler/http" = "librewolf.desktop";
      "x-scheme-handler/https" = "librewolf.desktop";
      "x-scheme-handler/mailto" = "thunderbird.desktop";
    };
    addedAssociations = defaultApplications;
  };

  xdg.portal.enable = true;
  xdg.portal.wlr.enable = true;

  zramSwap.enable = true;
  # 50% RAM, capped at 4 GiB
  zramSwap.memoryMax = 4294967296;
  zramSwap.memoryPercent = 50;

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "26.05"; # Did you read the comment?
}
