{
  coreutils,
  diffutils,
  lib,
  writeShellApplication,
}:

writeShellApplication {
  name = "xdg";
  runtimeInputs = [ coreutils diffutils ];
  text = builtins.readFile ./xdg.sh;

  meta = {
    description = "Initialize per-directory XDG homes and link existing application directories";
    license = lib.licenses.mit;
    platforms = lib.platforms.unix;
    mainProgram = "xdg";
  };
}
