{
  lib,
  openssh,
  runCommand,
  writeShellScript,
}:

let
  wrapper = writeShellScript "ssh-xdg" ''
    program=${openssh}/bin/"''${0##*/}"
    config=

    if [[ -n ''${SSH_XDG_CONFIG:-} ]]; then
      config=$SSH_XDG_CONFIG
      # OpenSSH reserves bare "none" for disabling all configuration files.
      [[ $config = /* ]] || config=./$config
    elif [[ ''${XDG_CONFIG_HOME:-} = /* ]]; then
      config=$XDG_CONFIG_HOME/ssh/config
    elif [[ -n ''${HOME:-} ]]; then
      config=$HOME/.config/ssh/config
    fi

    if [[ -n ''${SSH_XDG_CONFIG:-} || -f ''${config:-} ]]; then
      # OpenSSH uses the last parsed -F. Let it distinguish options from remote arguments.
      exec "$program" -F "$config" "$@"
    fi

    exec "$program" "$@"
  '';
in
runCommand "ssh-xdg"
  {
    meta = {
      description = "OpenSSH clients that use an XDG user configuration when present";
      license = lib.licenses.mit;
      platforms = openssh.meta.platforms;
      mainProgram = "ssh";
    };
  }
  ''
    mkdir -p "$out/bin"
    for client in ssh scp sftp; do
      ln -s ${wrapper} "$out/bin/$client"
    done
  ''
