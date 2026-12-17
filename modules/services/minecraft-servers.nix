{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
with lib;
with builtins; let
  cfg = config.services.minecraft-servers;
  inherit (inputs.nix-minecraft.lib) collectFilesAt;

  importYAML = drv:
    fromJSON (readFile (pkgs.runCommand "from-yaml" {nativeBuildInputs = [pkgs.remarshal];}
        "remarshal -if yaml -i \"${drv}\" -of json -o \"$out\""));
in {
  imports = [
    inputs.nix-minecraft.nixosModules.minecraft-servers
    inputs.playit.nixosModules.default
  ];

  services.minecraft-servers.enable = true;
  services.minecraft-servers.eula = true;
  services.minecraft-servers.dataDir = "/var/lib/minecraft-servers";
  services.minecraft-servers.managementSystem = {
    tmux.enable = false;
    systemd-socket.enable = true;
  };
  services.minecraft-servers.openFirewall = true;

  services.minecraft-servers.servers = let
    velocityToml = cfg.servers."proxy".files."velocity.toml".value;

    mods = pipe ./minecraft-mods.json [
      builtins.readFile
      builtins.fromJSON
      (mapAttrs (_: v: mapAttrs (_: f: pkgs.fetchurl {inherit (f) url sha512;}) v))
    ];

    modpack = inputs.favelasmp.packages.${pkgs.stdenv.hostPlatform.system}.modpack;
    mcVersion = modpack.manifest.versions.minecraft;
    fabricVersion = modpack.manifest.versions.fabric;
  in {
    "proxy" = {
      enable = true;
      enableReload = true;
      extraReload =
        pipe [
          "/geyser reload"
          "/globalwhitelist reload"
          "/viaversion reload"
          "/discord reload"
        ] [
          (map (v: "echo '${v}' > ${cfg.runDir}/proxy.stdin"))
          (join "\n")
        ];
      autoStart = true;
      stopCommand = "end";
      jvmOpts = join " " [
        "-Xms1G"
        "-Xmx1G"
        "-XX:+UseG1GC"
        "-XX:G1HeapRegionSize=4M"
        "-XX:+UnlockExperimentalVMOptions"
        "-XX:+ParallelRefProcEnabled"
        "-XX:+AlwaysPreTouch"
        "-XX:MaxInlineLevel=15"
        "-Dvelocity.max-plugin-message-payload-size=1730517"
        "-Dvelocity.packet-decode-logging=true"
      ];
      files = {
        "velocity.toml".value =
          (importTOML (pkgs.fetchurl {
            url = "https://github.com/PaperMC/Velocity/raw/refs/heads/dev/3.0.0/proxy/src/main/resources/default-velocity.toml";
            hash = "sha256-WyTnwvR/JBR1ZP/cg7WTKjKzSTHli+m1N4DBpD6YWb4=";
          }))
          // {
            advanced = {
              announce-proxy-commands = true;
              haproxy-protocol = true;
              show-ping-requests = true;
              tcp-fast-open = true;
            };
            motd = "<i>Bem vindo ao <gold>FavelaSMP</gold>!</i>";
            bind = "0.0.0.0:25565";
            forced-hosts = {};
            online-mode = true;
            player-info-forwarding-mode = "modern";
            ping-passthrough = "disabled";
            sample-players-in-ping = true;
            servers = {
              favelasmp = "127.0.0.1:30066";
              favelarpg = "127.0.0.1:30067";
              guzkei = "127.0.0.1:30068";
              try = ["favelasmp"];
            };
            show-max-players = 13;
          };
        "server-icon.png" = pkgs.stdenv.mkDerivation {
          name = "favelasmp-icon.png";
          src = pkgs.fetchurl {
            url = "https://favelasmp.guz.one/favicon.png";
            hash = "sha256-7esVcKDOOTD0AiMsX+V9hax5HjLjO0Wj+OW4zt/LgGY=";
          };
          phases = ["buildPhase"];
          nativeBuildInputs = [pkgs.imagemagick];
          buildPhase = ''
            magick $src -resize 64x64 $out
          '';
        };
      };
      symlinks =
        {
          "forwarding.secret" =
            config.sops.secrets."services/minecraft/proxy-secret".path;

          # Whitelist
          "plugins/global-whitelist/config.properties".value = {
            enforce-whitelist = true;
            white-list = true;
          };
          "plugins/global-whitelist/whitelist.json" =
            config.sops.secrets."services/minecraft/favelasmp-whitelist".path;

          # Offline mode
          "plugins/limited-offline-mode/allowed-users.txt" =
            config.sops.secrets."services/minecraft/proxy-allowed-users".path;

          # Autoserver
          "plugins/autoserver/config.toml".value = let
            systemctl = getExe' pkgs.systemd "systemctl";
          in {
            checkForUpdates = false;
            messages = {
              prefix = "<gold>[FavelaSMP]</gold> ";
              starting = "O servidor irá automaticamente abrir, <aqua>aguarde um pouco</aqua>.";
              failed = "<red>Um error aconteceu enquanto o servidor estava sendo aberto, contate um admin.</red>";
              notify = "Servidor aberto, <green>você será conectado automaticamente em alguns segundos</green>.";
            };
            servers.favelarpg = {
              startupDelay = 10;
              shutdownDelay = 10;
              start = "${systemctl} start minecraft-server-favelarpg";
              stop = "${systemctl} stop minecraft-server-favelarpg";
              remote = false;
              autoShutdownDelay = 60;
            };
          };
        }
        // mods.proxy;
      files = {
        # Geyser
        "plugins/Geyser-Velocity/config.yml" =
          config.sops.secrets."services/minecraft/proxy-geyser-config".path;
        "plugins/floodgate/config.yml".value =
          cfg.servers."favelasmp".files."config/floodgate/config.yml".value
          // {
            send-floodgate-data = true;
          };
        "plugins/geyserpacksync/config.yml" =
          config.sops.secrets."services/minecraft/proxy-geyser-packsync".path;

        # Voicechat
        "plugins/voicechat/voicechat-proxy.properties" =
          config.sops.secrets."services/minecraft/proxy-voicechat-properties".path;

        "plugins/bedrocksimplevoice/config.yaml" =
          config.sops.secrets."services/minecraft/proxy-bsv-config".path;

        # ViaVersion
        "plugins/viaversion/config.yml".value =
          (importYAML (pkgs.fetchurl {
            url = "https://raw.githubusercontent.com/ViaVersion/ViaVersion/7a8f0c1e2be37855745823d276900a639a844468/common/src/main/resources/assets/viaversion/config.yml";
            hash = "sha256-UhBl4MvFQ0KC/Q/gmpgsKwyztLlCc7tajKDdLPPzBlw=";
          }))
          // {
            block-versions = ["1.20.5-1.20.6" "1.21-1.21.1" "1.21.2-1.21.3" "1.21.4"];
          };

        "plugins/discord/config.toml" =
          config.sops.secrets."services/minecraft/proxy-discord".path;
      };
      package = pkgs.velocityServers.velocity.override {
        jre_headless = pkgs.jdk25_headless;
      };
    };
    "favelasmp" = rec {
      enable = true;
      enableReload = true;
      extraReload =
        pipe [
          "/bluemap reload light"
          "/git-pack-manager config reload"
          "/whitelist reload"
          "/reload"
        ] [
          (map (v: "echo '${v}' > ${cfg.runDir}/favelasmp.stdin"))
          (join "\n")
        ];
      autoStart = true;
      jvmOpts = join " " [
        "-Xms4G"
        "-Xmx4G"
        "-XX:+UseG1GC"
        "-XX:+UnlockExperimentalVMOptions"
        "-XX:MaxGCPauseMillis=100"
        "-XX:+DisableExplicitGC"
        "-XX:TargetSurvivorRatio=90"
        "-XX:G1NewSizePercent=50"
        "-XX:G1MaxNewSizePercent=80"
        "-XX:G1MixedGCLiveThresholdPercent=50"
        "-XX:+AlwaysPreTouch"
        "-DMC_DEBUG_ENABLED"
        "-DMC_DEBUG_ENABLE_FARLANDS"
      ];
      package = pkgs.fabricServers."fabric-${replaceStrings ["."] ["_"] mcVersion}".override {
        jre_headless = pkgs.jdk25_headless;
        loaderVersion = fabricVersion;
      };
      managementSystem.systemd-socket.enable = true;
      symlinks =
        (collectFilesAt modpack "mods")
        // {
          "whitelist.json" =
            config.sops.secrets."services/minecraft/favelasmp-whitelist".path;
          "ops.json" =
            config.sops.secrets."services/minecraft/favelasmp-ops".path;
        }
        // mods.favelasmp;
      files = let
        createWebhook = {
          title,
          description,
          color,
        }: {
          content = null;
          embeds = [
            {
              inherit title description color;
              fields = [
                {
                  name = "{newCommitHash}";
                  value = "{longDescriptiopn}";
                }
              ];
              author = {name = "{author}";};
              footer = {text = "{timeOfCommit}";};
            }
          ];
          username = "Git Pack Manager";
          avatar_url = "https://favelasmp.guz.one/favicon.png";
          attachments = [];
        };
      in
        collectFilesAt modpack "config"
        // {
          # BlueMap
          "config/bluemap/core.conf" = {
            format = pkgs.formats.keyValue {};
            value = {
              accept-download = true;
              render-thread-count = 1;
              scan-for-mod-resources = false; # We don't have any mod that has assets, so this isn't necessary
              metrics = false;
            };
          };
          "config/bluemap/plugin.conf" = {
            format = pkgs.formats.keyValue {};
            value = {
              live-player-markers = false; # To prevent possible highjacks due to showing members' nickname
              player-render-limit = 3;
            };
          };
          "config/bluemap/webapp.conf" = {
            format = pkgs.formats.keyValue {};
            value = {
              use-cookies = false;
              start-location = ''"world:2213:40:2551:236:0:0:0:0:perspective"'';
            };
          };
          "config/bluemap/webserver.conf" = {
            format = pkgs.formats.keyValue {};
            value = {
              port = serverProperties.server-port + 101;
            };
          };

          # Proxy
          "config/FabricProxy-Lite.toml" =
            config.sops.secrets."services/minecraft/fabric-proxy-config".path;

          # Bedrock Simple Voice
          "config/BedrockSimpleVoice/config.json" =
            config.sops.secrets."services/minecraft/favelasmp-bsv-config".path;

          # Floodgate
          "config/floodgate/config.yml".value =
            (importYAML (pkgs.fetchurl {
              url = "https://github.com/GeyserMC/Floodgate/raw/refs/heads/master/core/src/main/resources/config.yml";
              hash = "sha256-uHiq3TCdC1Rkw0wzLbm2/g8yq0HU+tNaKhxvJQi9feQ=";
            }))
            // {
              key-file-name = "key.pem";
              username-prefix = ".";
              replace-spaces = true;
              default-locale = "pt_BR";
              player-link = {
                enabled = true;
                require-link = false;
                enable-own-linking = false;
                enable-global-linking = true;
              };
              metrics.enabled = false;
              config-version = 3;
            };

          # Git pack manager
          "config/git-pack-manager/main.json" =
            config.sops.secrets."services/minecraft/favelasmp-pack-manager".path;
          "config/git-pack-manager/success_resourcepack_message.json".value = createWebhook {
            title = "Resource Packs do Servidor Atualizadas";
            description = ''
              As resource packs do servidor foram atualizadas.

              Use `/git-pack-manager request-pack` para atualizarem sem precisar sair do servidor.

              Caso queiram baixar a resource pack diretamente; acesse o link:
              {downloadUrl}'';
            color = "#16d86b";
          };
          "config/mesh-lib/main.json".value = {
            httpPort = serverProperties.server-port + 100;
            exposedPort = 443;
          };

          # Voicechat
          "config/voicechat/voicechat-server.properties".value = {
            port = 24455;
          };
        };
      serverProperties = {
        allow-flight = true;
        broadcast-console-to-opts = true;
        difficulty = "normal";
        enforce-whitelist = true;
        enforce-secure-profile = false;
        gamemode = "survival";
        online-mode = true;
        maxPlayers = velocityToml.show-max-players;
        motd = "§k0§r Bem vindo a §6§lFavelaSMP! §r§k0§r";
        require-resource-pack = true;
        resource-pack-prompt = "O servidor usa uma §6resourcepack§r customizada para cosméticos e datapacks que foram adicionados no servidor. §cSem ela você não terá uma experiência completa e haverá bugs!§r";
        view-distance = 12;
        server-ip = elemAt (splitString ":" velocityToml.servers.favelasmp) 0;
        server-port = toInt (elemAt (splitString ":" velocityToml.servers.favelasmp) 1);
        white-list = true;
      };
    };
    "favelarpg" = {
      enable = true;
      enableReload = true;
      extraReload =
        pipe [
          "/whitelist reload"
          "/reload"
          "/resourcePackManager reload"
        ] [
          (map (v: "echo '${v}' > ${cfg.runDir}/favelarpg.stdin"))
          (join "\n")
        ];
      autoStart = false;
      jvmOpts = join " " [
        "-Xms2G"
        "-Xmx2G"
        "-XX:+UseG1GC"
        "-XX:+UnlockExperimentalVMOptions"
        "-XX:MaxGCPauseMillis=100"
        "-XX:+DisableExplicitGC"
        "-XX:TargetSurvivorRatio=90"
        "-XX:G1NewSizePercent=50"
        "-XX:G1MaxNewSizePercent=80"
        "-XX:G1MixedGCLiveThresholdPercent=50"
        "-XX:+AlwaysPreTouch"
      ];
      inherit
        (cfg.servers."favelasmp")
        package
        managementSystem
        ;
      symlinks =
        (collectFilesAt modpack "mods")
        // {
          "whitelist.json" =
            config.sops.secrets."services/minecraft/favelarpg-whitelist".path;
          "ops.json" =
            config.sops.secrets."services/minecraft/favelarpg-ops".path;
          "mods/worldedit-mod-7.4.6.jar" = pkgs.fetchurl {
            url = "https://cdn.modrinth.com/data/1u6JkXh5/versions/ByRNkO83/worldedit-mod-7.4.6.jar";
            sha512 = "3bc4fbf2ee36746f54dc036283b3ded3f17fd91991eaa1ead76b0861aa902cd7ffbc0962db0065d8690e46d1c4890847ebe97ee0b4e36a979b41168c30586ee4";
          };
        }
        // mods.favelarpg;
      files =
        cfg.servers."favelasmp".files
        // {
          "config/voicechat/voicechat-server.properties".value = {
            port = 24456;
          };
          "config/BedrockSimpleVoice/config.json" =
            config.sops.secrets."services/minecraft/favelarpg-bsv-config".path;
          "config/server-resource-pack-manager.json".value = {
            autoSend = true;
            promptMessage = "Esse servidor tem uma resourcepack customizada necessária.";
            required = true;
            resourcePacks = [
              "https://cdn.modrinth.com/data/LSmohupN/versions/xiwrkYeI/Ashen_16x.zip"
            ];
          };
        };
      serverProperties =
        cfg.servers."favelasmp".serverProperties
        // {
          maxPlayer = 7;
          motd = "§k0§r Bem vindo a §6§lMinecraft RPG§r§k0§r do FavelaSMP";
          server-ip = elemAt (splitString ":" velocityToml.servers.favelarpg) 0;
          server-port = toInt (elemAt (splitString ":" velocityToml.servers.favelarpg) 1);
          require-resource-pack = false;
        };
    };
    "guzkei" = rec {
      enable = true;
      enableReload = true;
      extraReload =
        pipe [
          "/whitelist reload"
          "/reload"
        ] [
          (map (v: "echo '${v}' > ${cfg.runDir}/halloween-rpg.stdin"))
          (join "\n")
        ];
      autoStart = false;
      jvmOpts = join " " [
        "-Xms2G"
        "-Xmx2G"
        "-XX:+UseG1GC"
        "-XX:+UnlockExperimentalVMOptions"
        "-XX:MaxGCPauseMillis=100"
        "-XX:+DisableExplicitGC"
        "-XX:TargetSurvivorRatio=90"
        "-XX:G1NewSizePercent=50"
        "-XX:G1MaxNewSizePercent=80"
        "-XX:G1MixedGCLiveThresholdPercent=50"
        "-XX:+AlwaysPreTouch"
      ];
      package = pkgs.fabricServers."fabric-${replaceStrings ["."] ["_"] mcVersion}".override {
        jre_headless = pkgs.jdk25_headless;
        loaderVersion = fabricVersion;
      };
      managementSystem.systemd-socket.enable = true;
      symlinks =
        (collectFilesAt modpack "mods")
        // {
          "whitelist.json" =
            config.sops.secrets."services/minecraft/guzkei-whitelist".path;
          "ops.json" =
            config.sops.secrets."services/minecraft/guzkei-ops".path;
        };
      files =
        cfg.servers."favelasmp".files
        // {
          "config/mesh-lib/main.json".value = {
            httpPort = serverProperties.server-port + 100;
          };
          "config/voicechat/voicechat-server.properties".value = {
            port = 24457;
          };
        };
      serverProperties =
        cfg.servers."favelasmp".serverProperties
        // {
          maxPlayer = 7;
          motd = "Bem vindo";
          server-ip = elemAt (splitString ":" velocityToml.servers.guzkei) 0;
          server-port = toInt (elemAt (splitString ":" velocityToml.servers.guzkei) 1);
          require-resource-pack = false;
        };
    };
  };

  systemd.services = let
    tellraw = msg: ''/tellraw @a ["",{"text":"\n"},{"text":"<FavelaSMP>","bold":true,"color":"gold"},{"text":" ${msg}"},{"text":".\n "}]'';
    tellraw_restart = c: t: ''/tellraw @a ["",{"text":"\n"},{"text":"<FavelaSMP>","bold":true,"color":"gold"},{"text":" O servidor irá reiniciar em "},{"text":"${t}","bold":true,"color":"${c}"},{"text":".\n "}]'';
  in {
    "minecraft-server-proxy" = {
      path = [pkgs.openssl];
      environment = {LD_LIBRARY_PATH = makeLibraryPath [pkgs.openssl];};
    };
    "minecraft-servers-restart-warning-10m" = {
      script = "echo '${tellraw_restart "yellow" "10 minutos"}' > ${cfg.runDir}/favelasmp.stdin";
      serviceConfig = {
        Type = "oneshot";
        User = "${cfg.user}";
      };
      startAt = [
        "11:50:00 ${config.time.timeZone}"
        "23:50:00 ${config.time.timeZone}"
      ];
    };
    "minecraft-servers-restart-warning-1m" = {
      script = "echo '${tellraw_restart "red" "1 minuto"}' > ${cfg.runDir}/favelasmp.stdin";
      serviceConfig = {
        Type = "oneshot";
        User = "${cfg.user}";
      };
      startAt = [
        "11:59:00 ${config.time.timeZone}"
        "23:59:00 ${config.time.timeZone}"
      ];
    };
    "minecraft-servers-restart" = {
      script = ''
        echo '/tellraw @a ["",{"text":"\n"},{"text":"<FavelaSMP>","bold":true,"color":"gold"},{"text":" Servidor reiniciando."},{"text":".\n "}]' > ${cfg.runDir}/favelasmp.stdin

        webhook="$(cat ${config.sops.secrets."services/minecraft/discord-webhook".path})"
        data="$(printf '{
          "embeds": [
          {
            "title": "O Servidor Irá Reiniciar",
            "color": 16418816,
            "description": "O servidor irá reiniciar automaticamente para limpar a memória usada e evitar instabilidade.",
            "footer": {
            "text": "FavelaSMP"
            },
            "timestamp": "%s"
          }
          ],
          "username": "FavelaSMP",
          "avatar_url": "https://favelasmp.guz.one/favicon.png"
        }' "$(date -u +%FT%TZ)")"

        ${getExe pkgs.curl} -X POST "$webhook" \
          -H "Content-Type: application/json" \
          -d "$data"

        sleep 1s

        systemctl restart minecraft-server-favelasmp.service
        systemctl restart minecraft-server-proxy.service
        systemctl restart playit.service
      '';
      serviceConfig.Type = "oneshot";
      startAt = [
        "12:00:00 ${config.time.timeZone}"
        "Mon..Sat 00:00:00 ${config.time.timeZone}"
      ];
    };
    "minecraft-servers-backup" = {
      path = with pkgs; [_7zz curl];
      script = ''
        echo '/tellraw @a ["",{"text":"\n"},{"text":"<FavelaSMP>","bold":true,"color":"gold"},{"text":" Servidor reiniciando."},{"text":".\n "}]' > ${cfg.runDir}/favelasmp.stdin

        webhook="$(cat ${config.sops.secrets."services/minecraft/discord-webhook".path})"
        data="$(printf '{
          "embeds": [
          {
            "title": "O Servidor Irá Reiniciar",
            "color": 16418816,
            "description": "O servidor irá reiniciar automaticamente para gerar um arquivo de backup, esse reinicio talvez ira demorar um pouco mais que os diários.",
            "footer": {
            "text": "FavelaSMP"
            },
            "timestamp": "%s"
          }
          ],
          "username": "FavelaSMP",
          "avatar_url": "https://favelasmp.guz.one/favicon.png"
        }' "$(date -u +%FT%TZ)")"

        curl -X POST "$webhook" \
          -H "Content-Type: application/json" \
          -d "$data"

        sleep 1s

        echo "Stopping servers"
        systemctl stop minecraft-server-favelasmp.service
        systemctl stop minecraft-server-proxy.service
        systemctl stop playit.service

        sleep 1s

        backup_dir="/run/media/cryptstorage/minecraft"

        echo "Creating backup directory"
        mkdir -p "$backup_dir"

        echo "Changing directory owner to ${cfg.user}:${cfg.group}"
        chown ${cfg.user}:${cfg.group} -R "$backup_dir"

        ${pipe config.services.minecraft-servers.servers [
          attrNames
          (remove "proxy")
          (map (d: ''
            echo "Creating backup for ${d}"
            cd "${cfg.dataDir}/${d}/world"
            filelist="$(mktemp "${d}-world-filelist.XXXXX.txt")"
            find \
              ./datapacks ./level.dat ./players ./data ./dimensions \
              ! -name "*.bkp" -and ! -name "*_old" -and -type f \
              > $filelist
            7zz a "$backup_dir/${d}.7z" @"$filelist" -t7z -spf -m0=lzma2 -mx=9 -r
          ''))
          (join "\n\n")
        ]}

        sleep 1s

        echo "Starting servers"
        systemctl start minecraft-server-favelasmp.service
        systemctl start minecraft-server-proxy.service
        systemctl start playit.service
      '';
      serviceConfig.Type = "oneshot";
      startAt = [
        "Sun 00:00:00 ${config.time.timeZone}"
      ];
    };
    "minecraft-server-favelasmp-maintainance" = {
      script =
        pipe [
          "${tellraw "O servidor irá rodar alguns comandos de manutenção em plano de fundo, isso poderá causar um pouco de lag pelas próximas horas da madrugada."}"
        ] [
          (map (v: "echo '${v}' > ${cfg.runDir}/favelasmp.stdin"))
          (join "\n")
        ];
      serviceConfig = {
        Type = "oneshot";
        User = "${cfg.user}";
      };
      startAt = [
        "02:00:00 ${config.time.timeZone}"
      ];
    };

    "favelasmp-web-modpack" = {
      enable = true;
      after = ["network.target"];
      wantedBy = ["default.target"];
      serviceConfig = {
        Type = "simple";
        ExecStart = "${getExe inputs.favelasmp.packages.${pkgs.stdenv.hostPlatform.system}.web-modpack}";
      };
      environment = {
        PORT = toString (cfg.servers."favelasmp".serverProperties.server-port + 110);
      };
    };
  };

  services.playit.enable = true;
  services.playit.secretPath = config.sops.secrets."services/minecraft/playit-secret".path;

  services.caddy.virtualHosts."favelasmp.guz.one:80" = let
    meshLib = cfg.servers."favelasmp".files."config/mesh-lib/main.json".value;
    guzkeiMeshLib = cfg.servers."guzkei".files."config/mesh-lib/main.json".value;
    bluemapServer = cfg.servers."favelasmp".files."config/bluemap/webserver.conf".value;
  in {
    extraConfig = ''
      root ${inputs.favelasmp.packages.${pkgs.stdenv.hostPlatform.system}.web}
      file_server

      handle /git-pack-manager* {
        reverse_proxy http://localhost:${toString meshLib.httpPort} {
          header_up X-Real-Ip {header.Cf-Connecting-Ip}
          header_up X-Forwarded-For {header.Cf-Connecting-Ip}
          header_up X-Forwarded-Proto https
          header_up Host {host}
        }
      }
      handle /guzkei/git-pack-manager* {
        reverse_proxy http://localhost:${toString guzkeiMeshLib.httpPort} {
          header_up X-Real-Ip {header.Cf-Connecting-Ip}
          header_up X-Forwarded-For {header.Cf-Connecting-Ip}
          header_up X-Forwarded-Proto https
          header_up Host {host}
        }
      }

      redir /map /map/ permanent
      handle_path /map/* {
        reverse_proxy http://localhost:${toString bluemapServer.port} {
          header_up X-Real-Ip {header.Cf-Connecting-Ip}
          header_up X-Forwarded-For {header.Cf-Connecting-Ip}
          header_up X-Forwarded-Proto https
          header_up Host {host}
        }
      }

      redir /modpack /FavelaSMP.mrpack permanent
      handle /FavelaSMP.mrpack* {
        reverse_proxy http://localhost:${config.systemd.services."favelasmp-web-modpack".environment.PORT} {
          header_up X-Real-Ip {header.Cf-Connecting-Ip}
          header_up X-Forwarded-For {header.Cf-Connecting-Ip}
          header_up X-Forwarded-Proto https
          header_up Host {host}
        }
      }
    '';
  };

  networking.firewall.allowedTCPPorts = [24454 24455 19132 19133 30066];
  networking.firewall.allowedUDPPorts = [24454 24455 19132 19133 30066];
  networking.firewall.allowedUDPPortRanges = [
    {
      from = 50000;
      to = 65535;
    }
  ]; # Discord <-> SVC bridge

  nixpkgs.overlays = [
    inputs.nix-minecraft.overlay
  ];
  nixpkgs.config.allowUnfree = true;
  nix.allowUnfreeList = [
    "minecraft-server"
    "minecraft-server-21.1.2"
  ];

  environment.systemPackages = [
    inputs.nix-minecraft.packages.${pkgs.stdenv.hostPlatform.system}.nix-modrinth-prefetch
  ];

  security.polkit.enable = true;
  security.polkit.extraConfig = let
  in ''
    polkit.addRule(function(action, subject) {
      if (action.id == "org.freedesktop.systemd1.manage-units") {
        var unit = action.lookup("unit");
        var verb = action.lookup("verb");
        if ((unit == "minecraft-server-favelarpg.service" || unit == "minecraft-server-guzkei.service") &&
            (verb == "start" || verb == "stop" || verb == "restart")) {
          if (subject.user == "${config.services.minecraft-servers.user}") {
            return polkit.Result.YES;
          }
        }
      }
    });
  '';

  sops.secrets = let
    secretsToAttrs = server: secrets:
      listToAttrs (map (n:
        nameValuePair n {
          owner = config.services.minecraft-servers.user;
          restartUnits = ["minecraft-server-${server}.service"];
        })
      secrets);
  in
    {
      "services/minecraft/discord-webhook" = {};
      "services/minecraft/playit-secret" = {restartUnits = ["playit.service"];};
      "services/minecraft/fabric-proxy-config" = {
        owner = config.services.minecraft-servers.user;
        restartUnits = [
          "minecraft-server-favelasmp.service"
          "minecraft-server-favelarpg.service"
          "minecraft-server-guzkei.service"
        ];
      };
    }
    // (secretsToAttrs "proxy" [
      "services/minecraft/proxy-allowed-users"
      "services/minecraft/proxy-geyser-config"
      "services/minecraft/proxy-geyser-packsync"
      "services/minecraft/proxy-secret"
      "services/minecraft/proxy-voicechat-properties"
      "services/minecraft/proxy-bsv-config"
      "services/minecraft/proxy-discord"
    ])
    // (secretsToAttrs "favelasmp" [
      "services/minecraft/favelasmp-pack-manager"
      "services/minecraft/favelasmp-ops"
      "services/minecraft/favelasmp-voicechat-properties"
      "services/minecraft/favelasmp-whitelist"
      "services/minecraft/favelasmp-bsv-config"
    ])
    // (secretsToAttrs "favelarpg" [
      "services/minecraft/favelarpg-ops"
      "services/minecraft/favelarpg-voicechat-properties"
      "services/minecraft/favelarpg-whitelist"
      "services/minecraft/favelarpg-bsv-config"
    ])
    // (secretsToAttrs "guzkei" [
      "services/minecraft/guzkei-ops"
      "services/minecraft/guzkei-whitelist"
      "services/minecraft/guzkei-pack-manager"
    ]);
}
