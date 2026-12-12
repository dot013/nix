{
  nixos = {
    config,
    pkgs,
    inputs,
    lib,
    ...
  }:
    with lib; {
      imports = [
        inputs.umbriel.nixosModules.default
      ];

      programs.umbriel.enable = true;

      services.displayManager.sddm = {
        enable = true;
        package = pkgs.kdePackages.sddm;
        extraPackages = with pkgs; [
          kdePackages.qtmultimedia # Required for video backgrounds/audio
        ];
        wayland.enable = true;
        theme = "sddm-astronaut-theme";
      };

      environment.systemPackages = [
        ((pkgs.sddm-astronaut.override {
            embeddedTheme = "japanese_aesthetic"; # or any other theme
            themeConfig = with config.lib.stylix.colors.withHashtag; (mapAttrs (_: v: toString v) {
              Font = "Fira Code";
              FontSize = 12;
              HourFormat = "HH:mm";
              HeaderTextColor = base05;
              DateTextColor = base05;
              TimeTextColor = base05;
              RoundCorners = 0;
              Background = "Backgrounds/custom.png";
            });
          }).overrideAttrs
          (oldAttrs: {
            # Optional: Inject custom background image
            installPhase = let
              baseDir = "$out/share/sddm/themes/sddm-astronaut-theme";
            in
              oldAttrs.installPhase
              + ''
                chmod u+w ${baseDir}/Backgrounds/
                cp ${../../../static/login.png} ${baseDir}/Backgrounds/custom.png

                chmod u+w ${baseDir}/Assets/
                rm ${baseDir}/Assets/Hibernate.svg
                cp ${./pixelarticons-minus-box-sharp.svg} ${baseDir}/Assets/Hibernate.svg
                rm ${baseDir}/Assets/Reboot.svg
                cp ${./pixelarticons-toke-square-sharp.svg} ${baseDir}/Assets/Reboot.svg
                rm ${baseDir}/Assets/Shutdown.svg
                cp ${./pixelarticons-square-power-sharp.svg} ${baseDir}/Assets/Shutdown.svg
                rm ${baseDir}/Assets/Suspend.svg
                cp ${./pixelarticons-square-chevron-down-sharp.svg} ${baseDir}/Assets/Suspend.svg

                rm ${baseDir}/Assets/User.svg
                cp ${./pixelarticons-user.svg} ${baseDir}/Assets/User.svg

                rm ${baseDir}/Assets/Password.svg
                cp ${./pixelarticons-eye.svg} ${baseDir}/Assets/Password.svg
                rm ${baseDir}/Assets/Password2.svg
                cp ${./pixelarticons-eye-off.svg} ${baseDir}/Assets/Password2.svg
              '';
          }))
      ];

      services.gvfs.enable = true;

      security.rtkit.enable = true;
      services.pipewire = {
        enable = true;
        alsa.enable = true;
        alsa.support32Bit = true;
        pulse.enable = true;
        wireplumber.enable = true;

        # Work around a PipeWire 1.6.6 crash in libpipewire-module-x11-bell:
        # it opens $DISPLAY (XWayland) and segfaults in
        # x11_io_error_exit_handler when that X connection dies.
        extraConfig.pipewire = {
          "20-disable-x11-bell" = {
            "context.properties" = {
              "module.x11.bell" = false;
            };
          };
        };
      };

      security.polkit.enable = true;
      security.polkit.extraConfig = ''
        polkit.addRule(function(action, subject) {
          if (subject.isInGroup("wheel"))
            return polkit.Result.YES;
        });
      '';

      sops.secrets = {
        "features/noctalia/home_nextcloud/password" = {owner = "guz";};
      };

      environment.sessionVariables.NIXOS_OZONE_WL = "1";

      xdg.icons.enable = true;
    };
  homeManager = {
    config,
    osConfig,
    inputs,
    lib,
    options,
    pkgs,
    pkgs-unstable,
    self,
    ...
  }:
    with lib; let
      isLaptop =
        (osConfig.services.power-profiles-daemon.enable)
        || (osConfig.services.thermald.enable)
        || (osConfig.services.tlp.enable)
        || ((osConfig.services.logind.settings?Login)
          && (osConfig.services.logind.settings.Login?HandleLidSwitch)
          && ((osConfig.services.logind.settings.Login.HandleLidSwitch != "")
            || (osConfig.services.logind.settings.Login.HandleLidSwitch != null)));
    in {
      imports = [
        inputs.umbriel.homeModules.default
        inputs.noctalia.homeModules.default
        inputs.luciole.homeModules.default
      ];
      config = mkMerge [
        {
          services.kdeconnect.enable = true;
          services.kdeconnect.indicator = true;

          xdg.configFile = {
            "gtk-3.0/gtk.css".force = true;
            "gtk-4.0/gtk.css".force = true;
          };

          programs.umbriel.enable = true;
          programs.umbriel.settings = let
            noctalia = getExe config.programs.noctalia.package;
          in {
            appearance = {
              border_width = 2;
              corner_radius = 0;
            };
            appearance.blur = {
              enabled = true;
              radius = 10;
            };
            appearance.title_bar = {
              mode = "on";
              button_glyph = "always";
            };
            general.autostart = [
              noctalia
            ];
            input.keyboard = {
              layout = "br";
              variant = "abnt2";
            };
            input.focus = {
              follows_mouse = "sloppy";
            };
            input.device = [
              {
                name = "Virtual core pointer";
                tap = true;
                natural_scroll = false;
                click_method = "clickfinger";
              }
            ];
            keybinds = let
              lastChar = s: last (stringToCharacters s);
            in
              {
                "Mod+Q" = "spawn ${getExe config.programs.ghostty.package}";
                "Mod+C" = "window-close";
                "Mod+S" = "spawn ${noctalia} msg panel-toggle launcher";
                "Mod+F" = "window-toggle-fullscreen";
                "Mod+Shift+F" = "window-toggle-floating";
                "Mod+Ctrl+F" = "window-toggle-pinned";
                "Print" = "spawn ${noctalia} msg screenshot-region";
                "Ctrl+Print" = "spawn ${noctalia} msg screenshot-window";

                "Mod+H" = "window-focus-or-output-left";
                "Mod+J" = "window-focus-or-output-down";
                "Mod+K" = "window-focus-or-output-up";
                "Mod+L" = "window-focus-or-output-right";
              }
              // (optionalAttrs isLaptop
                (pipe (range 1 5) [
                  (map (w: toString w))
                  (map (w: [
                    (nameValuePair "Mod+${lastChar w}" "workspace-switch ${w} --output eDP-1")
                    (nameValuePair "Mod+Shift+${lastChar w}" "window-move-to-workspace ${w} --output eDP-1")
                  ]))
                  flatten
                  listToAttrs
                ]))
              // (optionalAttrs (!isLaptop)
                (pipe (range 1 5) [
                  (map (w: toString w))
                  (map (w: [
                    (nameValuePair "Mod+${lastChar w}" "workspace-switch ${w} --output HDMI-A-1")
                    (nameValuePair "Mod+Shift+${lastChar w}" "window-move-to-workspace ${w} --output HDMI-A-1")
                  ]))
                  flatten
                  listToAttrs
                ])
                // (pipe (range 6 10) [
                  (map (w: toString w))
                  (map (w: [
                    (nameValuePair "Mod+${lastChar w}" "workspace-switch ${w} --output DP-3")
                    (nameValuePair "Mod+Shift+${lastChar w}" "window-move-to-workspace ${w} --output DP-3")
                  ]))
                  flatten
                  listToAttrs
                ]));
            layout = {
              mode = "dwindle";
              gap = 5;
            };
            layout.dwindle = {};
            output.eDP-1 = mkIf isLaptop {
              mode = "1366x768@59.80";
              position = [0 0];
              workspaces = 5;
              workspace_axis = "horizontal";
              focus_at_startup = true;
            };
            output.HDMI-A-1 = mkIf (!isLaptop) {
              mode = "2560x1080@59.978";
              position = [0 0];
              workspaces = 5;
              workspace_axis = "horizontal";
              focus_at_startup = true;
            };
            output.DP-3 = mkIf (!isLaptop) {
              mode = "1920x1080@60.000";
              position = [2560 0];
              workspaces = 5;
              workspace_axis = "horizontal";
            };
            colors = with config.lib.stylix.colors.withHashtag; {
              background = base00;
              text_primary = base05;
              text_muted = base03;
              accent_primary = base05;
              accent_secondary = base03;
              backdrop = base00;
              shadow = base00;

              border = {
                focused = base05;
                unfocused = base02;
                outer = base02;
              };
              title_bar = {
                background = base00;
                background_unfocused = base00;
                close = base08;
                close_glyph = base00;
                maximize = base0A;
                maximize_glyph = base00;
                minimize = base0B;
                minimize_glyph = base00;
                text = base05;
                text_unfocused = base03;
              };
            };
          };

          programs.noctalia.enable = true;
          programs.noctalia.extraPackages = with pkgs; [
            gpu-screen-recorder
            slurp
            nix-search-tv
            fzf
            nvtopPackages.amd
            (python3.withPackages (pp:
              with pp; [
                pillow
              ]))
            procps
            ffmpeg
          ];
          programs.noctalia.settings = with config.lib.stylix.colors.withHashtag; {
            control_center = {};
            theme = {
              mode = config.stylix.polarity;
              source = "custom";
              custom_palette = "stylix";
              templates = {
                enable_builtin_templates = true;
                builtin_ids = [
                  "umbriel"
                  "luciole"
                ];
              };
            };
            shell.launcher = {
              layout = "simple";
              categories = false;
              show_settings_button = false;
              show_session_button = false;
            };
            bar = {
              order = ["main"];
              default = {
                enabled = true;

                border = base02;
                border_width = 2;
                radius = 0;
                radius_top_left = 0;
                radius_top_right = 0;
                radius_bottom_left = 0;
                radius_bottom_right = 0;
                concave_edge_corners = false;
                margin_ends = 3;

                start =
                  (optionals isLaptop ["brightness" "nightlight"])
                  ++ ["workspaces"];
                center = ["date" "clock"];
                end =
                  ["privacy" "spacer_2" "volume" "spacer_2" "notifications"]
                  ++ (optionals isLaptop ["battery"])
                  ++ ["control-center"];

                monitor.DP-3 = mkIf (!isLaptop) {
                  start = ["brightness" "nightlight"];
                  center = [];
                  end = ["workspaces"];
                };
              };
            };
            calendar = {
              account.home_nextcloud = {
                type = "caldav";
                name = "Home";
                provider = "custom";
                server_url = "http://nextcloud.local/remote.php/dav/";
                username = "guz";
                credential_source = "file";
                password_file = "${osConfig.sops.secrets."features/noctalia/home_nextcloud/password".path}";
              };
            };
            brightness = {
              enable_ddutil = true;
              minimum_brightness = 0.3;
              sync_all_monitors = true;
            };
            nightlight = {
              enabled = true;
              temperature_day = 6500;
              temperature_night = 3000;
            };
            plugins = {
              enabled = [
                "demencia89/androidconnect"
                "knyrps/nix-search"
                "tordex/nvtop"
                "h-jangra/region-recorder"
              ];
              source = [
                {
                  name = "community";
                  kind = "path";
                  location = "${inputs.noctalia-community-plugins}";
                  enabled = true;
                }
              ];
            };
            widget.date = {format = "{:%d %b}";};
            widget.battery = mkIf isLaptop {
              display_mode = "glyph";
              show_label = false;
              peek = true;
            };
            widget.privacy = {hide_inactive = true;};
            widget.spacer_2 = {type = "spacer";};
            widget.workspaces = {
              empty_color = "primary_container";
              occupied_color = "primary_container";
              pill_scale = 0.5;
              show_labels = false;
              style = "regular";
            };
            widget.nightlight = {};
            widget.brightness = {
              show_glyph = true;
              show_label = false;
              peek = true;
            };
            wallpaper.default = {
              # path = ../../static/evangelion-unit-02-3840x2160-14082-modified.png;
              path = config.stylix.image;
            };
          };
          programs.noctalia.customPalettes = mkIf (config.lib?stylix) {
            "stylix".dark = with config.lib.stylix.colors.withHashtag; {
              mPrimary = base05;
              mOnPrimary = base00;
              mSecondary = base0E;
              mOnSecondary = base00;
              mTertiary = base0C;
              mOnTertiary = base00;
              mError = base08;
              mOnError = base00;
              mSurface = base00;
              mOnSurface = base05;
              mHover = base0C;
              mOnHover = base00;
              mSurfaceVariant = base01;
              mOnSurfaceVariant = base04;
              mOutline = base03;
              mShadow = base00;
              terminal = {
                foreground = base05;
                background = base00;
                cursor = base05;
                cursorText = base00;
                selectionFg = base05;
                selectionBg = base02;
                normal = {
                  black = base00;
                  red = base08;
                  green = base0B;
                  yellow = base0A;
                  blue = base0D;
                  magenta = base0E;
                  cyan = base0C;
                  white = base05;
                };
                bright = {
                  black = base03;
                  red = base08;
                  green = base0B;
                  yellow = base0A;
                  blue = base0D;
                  magenta = base0E;
                  cyan = base0C;
                  white = base07;
                };
              };
            };
          };

          programs.luciole.enable = true;
          programs.luciole.settings = {
            browser = {
              remember_folder_views = true;
              show_hidden = true;
              always_show_tab_bar = false;
              always_show_status_bar = false;
            };
          };

          programs.zen-browser.profiles."default".userChrome = ''
            * {
              border-radius: 0px !important;
            }
          '';

          programs.fastfetch.enable = true;
          programs.fastfetch.settings = {
            logo = {
              type = "file";
              source = "${../../../static/guz.txt}";
              padding.top = 2;
              padding.left = 2;
              color."1" = "white";
            };
            display = {
              color.keys = "white";
              color.title = "light_white";
            };
            modules = let
              sperator = {
                type = "separator";
                string = " ";
                length = "1";
              };
            in [
              "title"
              sperator
              {
                type = "os";
                key = "OS";
                format = "{name} {version}";
              }
              {
                type = "kernel";
                key = "Kernel";
              }
              "cpu"
              "gpu"
              "memory"
              sperator
              "theme"
              "icons"
              "cursor"
              sperator
            ];
          };
        }
        (let
          apps = with pkgs.kdePackages; [
            ark
            elisa
            filelight
            gwenview
            kdeconnect-kde
            kget
            kleopatra
            kmousetool
            korganizer
            koko
            ktorrent
            okular
          ];
        in {
          home.packages = apps ++ [pkgs.gcr];

          programs.mpv.enable = true;
          programs.mpv.package = pkgs-unstable.mpv;

          xdg.enable = true;

          xdg.userDirs.enable = true;
          xdg.userDirs.setSessionVariables = true;

          xdg.mimeApps.enable = true;
          xdg.mimeApps.defaultApplicationPackages =
            apps
            ++ [
              config.programs.mpv.package
            ];

          xdg.portal.enable = true;
          xdg.portal.extraPortals = [
            inputs.luciole.packages.${pkgs.stdenv.hostPlatform.system}.default
            inputs.umbriel.packages.${pkgs.stdenv.hostPlatform.system}.xdg-desktop-portal-umbriel
            pkgs.kdePackages.xdg-desktop-portal-kde
          ];
          xdg.portal.config.common = {
            default = ["umbriel" "kde"];
            "org.freedesktop.impl.portal.FileChooser" = ["luciole" "umbriel" "kde"];
          };

          services.gnome-keyring.enable = true;

          systemd.user.services.polkit-gnome-authentication-agent-1 = {
            Unit = {
              Wants = ["graphical-session.target"];
              After = ["graphical-session.target"];
            };
            Install = {
              WantedBy = ["graphical-session.target"];
            };
            Service = {
              Type = "simple";
              ExecStart = "${pkgs.kdePackages.polkit-kde-agent-1}/libexec/polkit-kde-authentication-agent-1";
              Restart = "on-failure";
              RestartSec = 1;
            };
          };
        })
        (let
          isInstalledIn = ps: name:
            pipe ps [
              (map (p: getName p))
              unique
              (sort lessThan)
              (elem name)
            ];
          isInstalled = name:
            elem true [
              (isInstalledIn config.home.packages name)
              (isInstalledIn osConfig.environment.systemPackages name)
            ];

          overrideDesktopIcon = ip: p:
            pipe (readDir "${p}/share/applications") [
              (filterAttrs (n: _: hasSuffix ".desktop" n))
              (mapAttrs (n: _:
                pipe (readFile "${p}/share/applications/${n}") [
                  (splitString "\n")
                  (ls: let
                    i = lists.findFirstIndex (l: hasPrefix "Icon=" l) null ls;
                  in
                    if isNull i
                    then ls
                    else replaceElemAt ls i "Icon=${ip}")
                  (join "\n")
                ]))
              (mapAttrs' (n: v: nameValuePair "applications/${n}" {text = v;}))
            ];
        in {
          gtk.enable = true;
          gtk.iconTheme.name = "pixora";
          gtk.iconTheme.package = self.packages.${pkgs.stdenv.hostPlatform.system}.pixora-icons;
          gtk.cursorTheme.name = "Pixel-Linux-Cursor";
          gtk.cursorTheme.package = self.packages.${pkgs.stdenv.hostPlatform.system}.pixel-linux-cursor;

          xdg.dataFile =
            {}
            // (optionalAttrs (config.programs?luciole && config.programs.luciole.enable)
              (overrideDesktopIcon "thunar" config.programs.luciole.package));

          home.packages = [
            config.gtk.iconTheme.package
          ];
        })
        {
          home.packages = with pkgs; [nextcloud-client];
        }
      ];
    };
}
