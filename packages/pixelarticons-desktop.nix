{
  stdenvNoCC,
  hicolor-icon-theme,
  gtk3,
  lib,
  fetchFromGitHub,
  writeText,
  writeShellScriptBin,
  imagemagick,
}:
with lib; let
  boolOrNullToString = key: value:
    if value == null
    then null
    else if builtins.isBool value
    then boolToString value
    else throw "value for ${key} must be a boolean or null!";

  renderList = key: value:
    if !builtins.isList value
    then throw "value for ${key} must be a list!"
    else if builtins.any (item: lib.hasInfix "," item) (map (v: toString v) value)
    then throw "values in ${key} list must not contain semicolons!"
    else if value == []
    then null
    else builtins.concatStringsSep "," (map (v: toString v) value);

  renderValue = key: value:
    if (isBool value)
    then (boolOrNullToString key value)
    else if (isList value)
    then (renderList key value)
    else (toString value);

  renderLine = name: value:
    if value != null
    then "${name}=${renderValue name value}"
    else null;

  renderSection = sectionName: attrs:
    pipe attrs [
      (mapAttrsToList renderLine)
      (builtins.filter (v: v != null))
      (builtins.concatStringsSep "\n")
      (section: ''
        [${sectionName}]
        ${section}
      '')
    ];

  renderThemeFile = attrs: join "\n\n" (mapAttrsToList (n: v: renderSection n v) attrs);
in
  stdenvNoCC.mkDerivation rec {
    pname = "pixelarticons-desktop";
    name = pname;
    version = "2.4.2";

    src = fetchFromGitHub {
      owner = "halfmage";
      repo = "pixelarticons";
      rev = "v${version}";
      hash = "sha256-TDcvFBoIOpUPbcj+inI4PUn7YSXyQaqAdqWb21CpkfM=";
    };

    nativeBuildInputs = [gtk3 imagemagick];
    # propagatedBuildInputs = [hicolor-icon-theme];
    dontDropIconThemeCache = true;

    installPhase = let
      icons =
        mapAttrs (_: fs:
          map (f:
            if (isString f)
            then {
              from = f;
              to = f;
            }
            else f)
          fs)
        {
          "MimeTypes" = [
            # Generics
            {to = "application-x-executable"; from = "box";}
            {to = "audio-x-generic"; from = "music-sharp";}
            {to = "font-x-generic"; from = "letter-a-circle";}
            {to = "image-x-generic";from = "image-sharp";}
            {to = "package-x-generic";from = "package";}
            {to = "text-x-generic";from = "file-text-sharp";}
            {to = "text-x-generic-template";from = "file-sharp";}
            {to = "text-x-script";from = "script-sharp";}
            {to = "video-x-generic";from = "video-sharp";}
            {to = "x-office-address-book";from = "contact-sharp";}
            {to = "x-office-calendar";from = "calendar-sharp";}
            {to = "x-office-document";from = "sticky-note-text-sharp";}
            {to = "x-office-presentation";from = "presentation-sharp";}
            {to = "x-office-spreadsheet";from = "layout-sharp";}

            # Text Files
            {to = "application-json";from = "braces-sharp";}
            {to = "application-ld-json";from = "braces-sharp";}
            {to = "application-xhtml-xml";from = "brackets-angle";}
            {to = "text-html";from = "brackets-angle";}
            {to = "text-css";from = "braces-sharp";}
            {to = "text-csv";from = "list-box-sharp";}
            {to = "text-calendar";from = "calendar-sharp";}
            {to = "text-javascript";from = "braces-sharp";}

            # Archive Files
            {to = "application-7z";from = "archive-sharp";}
            {to = "application-archive-zip";from = "archive-sharp";}
            {to = "application-epub-zip";from = "book-open-sharp";}
            {to = "application-gzip";from = "archive-sharp";}
            {to = "application-java-archive";from = "coffee";}
            {to = "application-zip";from = "archive-sharp";}
            {to = "application-x-7z-compressed";from = "archive-sharp";}
            {to = "application-x-bzip";from = "archive-sharp";}
            {to = "application-x-bzip2";from = "archive-sharp";}
            {to = "application-x-freearc";from = "archive-sharp";}
            {to = "application-x-gzip";from = "archive-sharp";}
            {to = "application-x-rar";from = "archive-sharp";}
            {to = "application-x-zip-compressed";from = "archive-sharp";}
          ];
          "Places" = [
            {to = "folder-documents";from = "folder-sharp";}
            {to = "folder-download";from = "download-sharp";}
            {to = "folder-drag-accept";from = "folder-sharp";}
            {to = "folder-music";from = "folder-sharp";}
            {to = "folder-pictures";from = "folder-sharp";}
            {to = "folder-projects";from = "folder-sharp";}
            {to = "folder-publicshare";from = "folder-sharp";}
            {to = "folder-remote";from = "modem-sharp";}
            {to = "folder-templates";from = "folder-sharp";}
            {to = "folder-videos";from = "folder-sharp";}
            {to = "user-bookmarks";from = "bookmark-sharp";}
            {to = "user-desktop";from = "monitor-sharp";}
            {to = "user-home";from = "home-sharp";}
            {to = "user-trash";from = "trash-sharp";}

            {to = "folder";from = "folder-sharp";}
            {to = "folder-adwaita";from = "folder-sharp";}
            {to = "folder-open";from = "folder-sharp";}
            {to = "folder-black";from = "folder-sharp";}
            {to = "folder-blue";from = "folder-sharp";}
            {to = "folder-brown";from = "folder-sharp";}
            {to = "folder-cyan";from = "folder-sharp";}
            {to = "folder-gray";from = "folder-sharp";}
            {to = "folder-green";from = "folder-sharp";}
            {to = "folder-orange";from = "folder-sharp";}
            {to = "folder-pink";from = "folder-sharp";}
            {to = "folder-purple";from = "folder-sharp";}
            {to = "folder-red";from = "folder-sharp";}
            {to = "folder-teal";from = "folder-sharp";}
            {to = "folder-wine";from = "folder-sharp";}
            {to = "folder-yellow";from = "folder-sharp";}
          ];
        };
      sizes = [8 16 22 24 32 48 64 96 128 256 512];
      directories = pipe icons [
        attrNames
        (map (n:
          [
            (nameValuePair "scalable/${toLower n}" {
              Context = n;
              Size = 24;
              MinSize = 8;
              MaxSize = 512;
              Type = "Scalable";
            })
          ]
          ++ (map (s:
            nameValuePair "${toString s}x${toString s}/${toLower n}" {
              Context = n;
              Size = s;
              Type = "Fixed";
            })
          sizes)))
        flatten
        listToAttrs
      ];
      theme =
        {
          "Icon Theme" = {
            Name = pname;
            Comment = "pixelarticons as desktop icons!";
            # Example = "folder";
            Directories = attrNames directories;
            # Inherits = ["hicolor"];

            # KDE/Plasma Stuff
            DisplayDepth = 32;
            LinkOverlay = "link_overlay";
            LockOverlay = "lock_overlay";
            ZipOverlay = "zip_overlay";
            DesktopDefault = 48;
            DesktopSizes = [16 22 32 48 64 72 96 128];
            ToolbarDefault = 22;
            ToolbarSizes = [16 22 32 48];
            MainToolbarDefault = 22;
            MainToolbarSizes = [16 22 32 48];
            SmallDefault = 16;
            SmallSizes = 16;
            PanelDefault = 32;
            PanelSizes = [16 22 32 48 64 72 96 128];
          };
        }
        // directories;
    in getExe (writeShellScriptBin "install-phase" ''
      icons="$src/svg"
      dir="$out/share/icons/${pname}"

      ${pipe directories [
        attrNames
        (map (n: "mkdir -p $dir/${n}"))
        (join "\n")
      ]}

      ${pipe icons [
        (mapAttrsToList (n: fs: (map (f:
          [
              ''
                magick -background none "$icons/${f.from}.svg" \
                  -filter point \
                  -fill white \
                  -colorize '100%' \
                  "$dir/scalable/${toLower n}/${f.to}.svg"
              ''
          ]
          ++ (map (s: [
              ''
                magick -background none "$icons/${f.from}.svg" \
                  -filter point \
                  -resize '${toString s}x${toString s}' \
                  -fill white \
                  -colorize '100%' \
                  "$dir/${toString s}x${toString s}/${toLower n}/${f.to}.png"
              ''
            ])
            sizes))
        fs)))
        flatten
        (join "\n")
      ]}

      cp ${writeText "index.theme" (renderThemeFile theme)} $dir/index.theme

      # Generate cache for all installed themes
      for theme in $out/share/icons/*; do
        gtk-update-icon-cache -f $theme
      done
    '');
  }
