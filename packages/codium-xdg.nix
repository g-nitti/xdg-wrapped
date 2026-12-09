{
  runtimeShell,
  symlinkJoin,
  vscodium,
}:

symlinkJoin {
  pname = "codium-xdg";
  inherit (vscodium) version;
  paths = [ vscodium ];
  meta = vscodium.meta // {
    mainProgram = "codium-xdg";
  };

  postBuild = ''
    rm "$out/bin/codium"
    cat > "$out/bin/codium-xdg" <<'SCRIPT'
    #!${runtimeShell}
    if [ -z "''${VSCODE_EXTENSIONS-}" ] && [ ! -d "''${VSCODE_PORTABLE-}" ]; then
      case "''${XDG_DATA_HOME-}" in
        /*) VSCODE_EXTENSIONS="''${XDG_DATA_HOME%/}/vscodium/extensions" ;;
        *) VSCODE_EXTENSIONS="$HOME/.local/share/vscodium/extensions" ;;
      esac
      export VSCODE_EXTENSIONS
    fi
    exec "${vscodium}/bin/codium" "$@"
    SCRIPT
    chmod +x "$out/bin/codium-xdg"

    for desktopFile in "${vscodium}/share/applications/"*.desktop; do
      target="$out/share/applications/''${desktopFile##*/}"
      rm "$target"
      sed -E "s@^((Try)?Exec=)([^[:space:]]*/bin/)?codium([[:blank:]]|$)@\1$out/bin/codium-xdg\4@" \
        "$desktopFile" > "$target"
    done
  '';
}
