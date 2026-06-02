{
  description = "Package Godot applications for NixOS easily.";

  inputs = {
  };

  outputs =
    { self, ... }:
    {
      callMkGodot = pkgs: pkgs.callPackage self.lib.mkGodot { };
      callMkNixosPatch = pkgs: pkgs.callPackage self.lib.mkNixosPatch { };
      lib = {
        mkNixosPatch =
          {
            stdenv,
            copyDesktopItems,
            installShellFiles,
            autoPatchelfHook,
            vulkan-loader,
            libGL,
            libxkbcommon,
            alsa-lib,

            libx11,
            libxcursor,
            libxinerama,
            libxext,
            libxrandr,
            libxrender,
            libxi,
            libxfixes,
          }:
          {
            pname,
            version,
            src,
            desktopItems ? [ ],
          }:
          stdenv.mkDerivation {
            inherit
              pname
              version
              src
              desktopItems
              ;

            nativeBuildInputs = [
              autoPatchelfHook
              installShellFiles
              copyDesktopItems
            ];

            runtimeDependencies = [
              vulkan-loader
              libGL
              libx11
              libxcursor
              libxinerama
              libxext
              libxrandr
              libxrender
              libxi
              libxfixes
              libxkbcommon
              alsa-lib
            ];

            installPhase = ''
              runHook preInstall

              mkdir $out
              mv bin/* bin/${pname} || true # Rename fails if pname is the same
              cp -r * $out

              runHook postInstall
            '';
          };

        mkGodot =
          {
            lib,
            stdenv,
            godot,
            copyDesktopItems,
            patchelf,
            godot-export-templates-bin,
          }:
          {
            pname,
            version,
            src,
            preset,
            meta ? {
              mainProgram = "${pname}";
            },
            desktopItems ? [ ],
            exportMode ? "release",
            exportTemplate ? godot-export-templates-bin,
          }:
          stdenv.mkDerivation {
            inherit
              pname
              version
              src
              desktopItems
              meta
              ;

            buildInputs = [
              copyDesktopItems
              godot
              patchelf
            ];

            preBuild = ''
              export TEMPDIR=$(mktemp -d)
              export HOME=$TEMPDIR
            '';

            buildPhase = ''
              runHook preBuild

              if [ ! -f export_presets.cfg ]; then
                echo "Error: export_presets.cfg not found in source directory"
                echo "Please setup export_presets.cfg first with the '${preset}' preset"
                exit 1
              fi

              templates="${exportTemplate}/share/godot/export_templates"
              mkdir -p $HOME/.local/share/godot/
              ln -s $templates $HOME/.local/share/godot/export_templates

              # Clean up custom_template paths in config
              sed -i '/custom_template/ s/"[^"]*"/""/g' export_presets.cfg

              # Detect platform from preset
              platform=$(awk -F'=' '
                $1 == "name" && $2 == "\"${preset}\"" {
                    getline;
                    if ($1 == "platform") {
                        gsub(/"/, "", $2);
                        print $2;
                        exit;
                    }
                }' export_presets.cfg)


              mkdir -p $out/share/${pname}

              if [ "$platform" == "Web" ]; then
                ${lib.getExe godot} --headless \
                  --import \
                  --export-${exportMode} "${preset}" \
                  $out/share/${pname}/index.html
              elif [ "$platform" == "Windows Desktop" ]; then
                ${lib.getExe godot} --headless \
                  --import \
                  --export-${exportMode} "${preset}" \
                  $out/share/${pname}/${pname}.exe
              else
                ${lib.getExe godot} --headless \
                  --import \
                  --export-${exportMode} "${preset}" \
                  $out/share/${pname}/${pname}
              fi

              runHook postBuild
            '';

            installPhase = ''
              runHook preInstall

              # Detect platform from preset
              platform=$(awk -F'=' '
                /^\[preset\./ && $2 == "\"${preset}\"" {
                  in_preset=1
                }
                in_preset && /platform=/ {
                  gsub(/"/, "", $2)
                  print $2
                  exit
                }
                ' export_presets.cfg)


              mkdir -p $out/bin

              # Handle platform-specific binary naming
              if [ "$platform" == "Linux" ]; then
                # Set correct interpreter for Linux binary
                patchelf --set-interpreter $(cat $NIX_CC/nix-support/dynamic-linker) \
                  $out/share/${pname}/${pname} || true
                ln -s $out/share/${pname}/${pname} $out/bin/${pname}
              elif [ "$platform" == "Windows Desktop" ]; then
                ln -s $out/share/${pname}/${pname}.exe $out/bin/${pname}.exe
              else
                ln -s $out/share/${pname}/${pname}* $out/bin/
              fi

              runHook postInstall
            '';

            # Clean up temporary directory
            postBuild = ''
              rm -rf $TEMPDIR
            '';
          };
      };
    };
}
