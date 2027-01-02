{
  description = "My NixOS configuration: A Mix of Nix and Max";

  inputs = {
    nixos.url = "github:NixOS/nixpkgs/nixos-26.11";
    nixos-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixos-hardware.url = "github:NixOS/nixos-hardware";
    nixos-hardware.inputs.nixpkgs.follows = "nixos";
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-26.11";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    darwin.url = "github:lnl7/nix-darwin/nix-darwin-26.11";
    darwin.inputs.nixpkgs.follows = "nixpkgs";
    disko.url = "github:nix-community/disko/v1.13.0";
    disko.inputs.nixpkgs.follows = "nixos";
    home-manager.url = "github:nix-community/home-manager/release-26.11";
    home-manager.inputs.nixpkgs.follows = "nixos";
    agent-skills.url = "github:Kyure-A/agent-skills-nix";
    agent-skills.inputs.nixpkgs.follows = "nixos";
    nix-homebrew.url = "github:zhaofengli/nix-homebrew";

    ast-grep-skills = {
      url = "github:ast-grep/agent-skill";
      flake = false;
    };
    astronvim-src = {
      url = "github:AstroNvim/AstroNvim/v7.1.3";
      flake = false;
    };
    astrocommunity-src = {
      url = "github:AstroNvim/astrocommunity/v20.0.0";
      flake = false;
    };
    base16-alacritty = {
      url = "github:tinted-theming/base16-alacritty";
      flake = false;
    };
    base16-fzf = {
      url = "github:tinted-theming/base16-fzf";
      flake = false;
    };
    base16-shell = {
      url = "github:tinted-theming/base16-shell";
      flake = false;
    };
    beautiful-rust = {
      url = "github:morganlinton/BeautifulRust/v1.6.0";
      flake = false;
    };
    cc-skills-golang = {
      url = "github:samber/cc-skills-golang/v2.0.0";
      flake = false;
    };
    compound-engineering-plugin = {
      url = "github:EveryInc/compound-engineering-plugin/compound-engineering-v3.44.1";
      flake = false;
    };
    google-skills = {
      url = "github:google/skills";
      flake = false;
    };
    homebrew-cask = {
      url = "github:homebrew/homebrew-cask";
      flake = false;
    };
    oh-my-zsh = {
      url = "github:ohmyzsh/ohmyzsh";
      flake = false;
    };
  };

  outputs =
    inputs@{
      nixos,
      nixos-unstable,
      nixos-hardware,
      nixpkgs-unstable,
      darwin,
      disko,
      home-manager,
      agent-skills,
      nix-homebrew,
      homebrew-cask,
      astronvim-src,
      astrocommunity-src,
      ...
    }:
    let
      inherit (nixos) lib;
      overlayPkgs = final: prev: {
        # https://github.com/NixOS/nixpkgs/pull/598510
        blueman = prev.unstable.blueman.overrideAttrs (old: {
          # https://github.com/NixOS/nixpkgs/pull/598522
          buildInputs = (old.buildInputs or [ ]) ++ [ final.polkit ];
        });
        # https://github.com/NixOS/nixpkgs/issues/507531
        direnv = prev.direnv.overrideAttrs { doCheck = !prev.stdenv.hostPlatform.isDarwin; };
        # https://github.com/NixOS/nixpkgs/pull/607275
        python314 = prev.python314 // {
          doc = prev.python314.doc.overrideAttrs (_: {
            preBuildSphinx = "ln -s Doc/tools tools";
          });
        };
        opencode-magic-context = final.callPackage ./nix/pkgs/opencode-magic-context {
          # Unstable provides bun >= 1.4.0 and the opencode canonicalization
          # scripts of the version in use
          bun = final.unstable.bun;
          opencode = final.unstable.opencode;
        };
        vimPlugins = prev.vimPlugins.extend (
          _: _: {
            AstroNvim = prev.vimUtils.buildVimPlugin {
              pname = "AstroNvim";
              version = astronvim-src.rev;
              src = astronvim-src;
              doCheck = false;
            };
            astrocommunity = prev.vimUtils.buildVimPlugin {
              pname = "astrocommunity";
              version = astrocommunity-src.rev;
              src = astrocommunity-src;
              # chore(main): release 21.0.0
              # https://github.com/AstroNvim/astrocommunity/pull/1752
              patches = [
                # fix(pack): use before_init for schemastore jsonls/yamlls
                # https://github.com/AstroNvim/astrocommunity/pull/1789
                (prev.fetchpatch2 {
                  url = "https://github.com/AstroNvim/astrocommunity/commit/0fe138adb0eec06263f1b4f2dfdce30f2efd91d3.patch?full_index=1";
                  hash = "sha256-z63dX5XTmhtqHrx6q7eJPnKv0UBo5GPqvoPgyMq5+0M=";
                })
                # feat!: astronvim v6 compatible
                # https://github.com/AstroNvim/astrocommunity/issues/1730
                (prev.fetchpatch2 {
                  url = "https://github.com/AstroNvim/astrocommunity/commit/39edda038177a8b8d4838536160cfbd006b540dc.patch?full_index=1";
                  hash = "sha256-s5dNxEtnuQdrALrfVZZr/EBVAJoVaO/ZApjCTbQ/F0M=";
                })
              ];
              doCheck = false;
            };
          }
        );
      };
      allowUnfreePredicate =
        pkg:
        builtins.elem (nixos.lib.getName pkg) [
          "broadcom-bt-firmware"
          "tuple"
        ];
      unstableOverlayFrom =
        source:
        (final: prev: {
          unstable = import source {
            config = { inherit allowUnfreePredicate; };
            localSystem = { inherit (prev.stdenv.hostPlatform) system; };
          };
        });
      configureNixpkgs = unstable: {
        nix.nixPath = lib.mkDefault [
          "nixpkgs-unstable=flake:nixpkgs-unstable"
        ];
        nix.registry.nixpkgs-unstable.to = {
          type = "path";
          path = unstable.outPath;
        };
        nixpkgs.config = { inherit allowUnfreePredicate; };
        nixpkgs.overlays = [
          (unstableOverlayFrom unstable)
          overlayPkgs
        ];
      };
      baseModules = [
        (configureNixpkgs nixos-unstable)
        ./nix/nixos.nix
        disko.nixosModules.disko
        # Disable Disko config as it uses device names, we prefer the robustness of UUIDs.
        {
          disko = {
            enableConfig = false;
            rootMountPoint = "/mnt";
          };
        }
        home-manager.nixosModules.home-manager
        {
          home-manager.sharedModules = [
            agent-skills.homeManagerModules.default
          ];
          home-manager.useGlobalPkgs = true;
          home-manager.useUserPackages = false;
          home-manager.users.maxime = import ./nix/home.nix;
          home-manager.extraSpecialArgs = { inherit inputs; };
        }
      ];
    in
    {
      nixosConfigurations = {
        BRUNETM-X1 = nixos.lib.nixosSystem {
          system = "x86_64-linux";
          modules = baseModules ++ [
            nixos-hardware.nixosModules.lenovo-thinkpad-x1-9th-gen
            ./nix/hosts/BRUNETM-X1
          ];
        };
        BRUNETM-X230 = nixos.lib.nixosSystem {
          system = "x86_64-linux";
          modules = baseModules ++ [
            nixos-hardware.nixosModules.common-pc-laptop-ssd
            nixos-hardware.nixosModules.lenovo-thinkpad-x230
            ./nix/hosts/BRUNETM-X230
          ];
        };
        virtualbox = nixos.lib.nixosSystem {
          system = "x86_64-linux";
          modules = baseModules ++ [
            ./nix/hosts/virtualbox
          ];
        };
      };
      darwinConfigurations = {
        Maxime-Brunet = darwin.lib.darwinSystem {
          system = "aarch64-darwin";
          modules = [
            (configureNixpkgs nixpkgs-unstable)
            ./nix/darwin.nix
            ./nix/hosts/Maxime-Brunet
            home-manager.darwinModules.home-manager
            {
              home-manager.sharedModules = [
                agent-skills.homeManagerModules.default
              ];
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = false;
              home-manager.users.maxime = import ./nix/home.nix;
              home-manager.extraSpecialArgs = { inherit inputs; };
            }
            nix-homebrew.darwinModules.nix-homebrew
            {
              nix-homebrew = {
                enable = true;
                enableRosetta = true;
                user = "maxime";
                mutableTaps = false;
                taps = {
                  "homebrew/homebrew-cask" = homebrew-cask;
                };
              };

              system.activationScripts = {
                # https://github.com/zhaofengli/nix-homebrew/pull/79
                extraActivation.text =
                  let
                    brew-src = nix-homebrew.inputs.brew-src;
                  in
                  ''
                    HOMEBREW_PREFIX=/opt/homebrew
                    NIX_HOMEBREW_UID="$(id -u maxime)"
                    NIX_HOMEBREW_GID="$(dscl . -read /Groups/admin PrimaryGroupID | awk '{print $2}')"

                    # Link brew docs
                    # -h: do not follow symlinks; these paths are user-writable.
                    /bin/mkdir -p "$HOMEBREW_PREFIX/share/doc"
                    /usr/sbin/chown -h "$NIX_HOMEBREW_UID:$NIX_HOMEBREW_GID" "$HOMEBREW_PREFIX/share/doc"
                    /bin/ln -shf "${brew-src}/docs" "$HOMEBREW_PREFIX/share/doc/homebrew"
                    # Link brew manpages
                    /bin/mkdir -p "$HOMEBREW_PREFIX/share/man/man1"
                    /usr/sbin/chown -h "$NIX_HOMEBREW_UID:$NIX_HOMEBREW_GID" "$HOMEBREW_PREFIX/share/man"
                    /usr/sbin/chown -h "$NIX_HOMEBREW_UID:$NIX_HOMEBREW_GID" "$HOMEBREW_PREFIX/share/man/man1"
                    /bin/ln -shf "${brew-src}/manpages/README.md" "$HOMEBREW_PREFIX/share/man/man1/README.md"
                    /bin/ln -shf "${brew-src}/manpages/brew.1" "$HOMEBREW_PREFIX/share/man/man1/brew.1"

                    # Link brew shell completions
                    /bin/mkdir -p "$HOMEBREW_PREFIX/etc/bash_completion.d"
                    /usr/sbin/chown -h "$NIX_HOMEBREW_UID:$NIX_HOMEBREW_GID" "$HOMEBREW_PREFIX/etc/bash_completion.d"
                    /bin/ln -shf "${brew-src}/completions/bash/brew" "$HOMEBREW_PREFIX/etc/bash_completion.d/brew"
                    /bin/mkdir -p "$HOMEBREW_PREFIX/share/fish/vendor_completions.d"
                    /usr/sbin/chown -h "$NIX_HOMEBREW_UID:$NIX_HOMEBREW_GID" "$HOMEBREW_PREFIX/share/fish"
                    /usr/sbin/chown -h "$NIX_HOMEBREW_UID:$NIX_HOMEBREW_GID" "$HOMEBREW_PREFIX/share/fish/vendor_completions.d"
                    /bin/ln -shf "${brew-src}/completions/fish/brew.fish" "$HOMEBREW_PREFIX/share/fish/vendor_completions.d/brew.fish"
                    /bin/mkdir -p "$HOMEBREW_PREFIX/share/zsh/site-functions"
                    /usr/sbin/chown -h "$NIX_HOMEBREW_UID:$NIX_HOMEBREW_GID" "$HOMEBREW_PREFIX/share/zsh"
                    /usr/sbin/chown -h "$NIX_HOMEBREW_UID:$NIX_HOMEBREW_GID" "$HOMEBREW_PREFIX/share/zsh/site-functions"
                    /bin/ln -shf "${brew-src}/completions/zsh/_brew" "$HOMEBREW_PREFIX/share/zsh/site-functions/_brew"
                  '';
              };
            }
          ];
        };
      };

      apps = lib.genAttrs [ "x86_64-linux" "aarch64-darwin" ] (
        system:
        let
          pkgs = nixos.legacyPackages.${system};
        in
        {
          update = {
            type = "app";
            program = "${
              pkgs.writeShellApplication {
                name = "update-all";
                runtimeInputs = with pkgs; [
                  bash
                  coreutils
                  git
                  nix
                ];
                text = ''
                  set -euo pipefail

                  ROOT="''${REPO_ROOT:-$(git rev-parse --show-toplevel)}"
                  cd "$ROOT"

                  echo '>>> Updating pinned inputs...'
                  scripts/update-pinned-flake-inputs.sh "$@"

                  echo '>>> Updating flake inputs to latest...'
                  nix flake update

                  shopt -s nullglob
                  for updater in nix/pkgs/*/update.sh; do
                    echo ">>> Running $updater"
                    "$updater"
                  done

                  echo '>>> Updating Podman machine image...'
                  scripts/update-podman-machine-image.sh
                '';
              }
            }/bin/update-all";
          };
        }
      );
    };
}
