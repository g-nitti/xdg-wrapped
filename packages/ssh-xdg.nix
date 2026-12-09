{
  lib,
  openssh,
  runCommand,
}:

let
  xdgOpenSSH = openssh.overrideAttrs (previous: {
    patches = (previous.patches or [ ]) ++ [ ./openssh-xdg-paths.patch ];
  });
in
runCommand "ssh-xdg"
  {
    meta = {
      description = "OpenSSH clients with XDG configuration, identity and known-hosts paths";
      license = lib.licenses.mit;
      platforms = openssh.meta.platforms;
      mainProgram = "ssh-xdg";
    };
  }
  ''
    mkdir -p "$out/bin"
    for client in ssh scp sftp ssh-keygen; do
      ln -s "${xdgOpenSSH}/bin/$client" "$out/bin/$client-xdg"
    done
  ''
