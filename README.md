# xdg-wrapped

A Nix flake with XDG-wrapped packages for Linux. Install any package in a system profile or include it in a development shell.

| Package | Commands | Behavior |
| --- | --- | --- |
| `codium-xdg` | `codium` | Defaults installed extensions to `$XDG_DATA_HOME/vscodium/extensions`, falling back to `~/.local/share/vscodium/extensions`. Set `VSCODE_EXTENSIONS` or pass `--extensions-dir` to choose another directory. The CLI flag takes precedence. The desktop launcher uses the same wrapper. |
| `ssh-xdg` | `ssh`, `scp`, `sftp` | Uses `$XDG_CONFIG_HOME/ssh/config`, falling back to `~/.config/ssh/config` when the XDG base is unset, empty or relative. If the selected default file is absent, OpenSSH uses its normal configuration. Set `SSH_XDG_CONFIG` to require a specific file. An explicit `-F` takes precedence. |

The SSH wrapper selects the config file with `-F`. OpenSSH then skips its system-wide client config. Add an `Include /etc/ssh/ssh_config` directive to the selected file if you want to load those defaults. Set `IdentityFile` and `UserKnownHostsFile` in that file to customize key and known-hosts locations.

Build from this checkout:

```sh
nix build .#codium-xdg .#ssh-xdg
```

With this flake declared as an input named `xdg-wrapped`, the packages are available as `inputs.xdg-wrapped.packages.${system}.codium-xdg` and `inputs.xdg-wrapped.packages.${system}.ssh-xdg`. To use the consuming project's configured VSCodium and OpenSSH builds, apply `inputs.xdg-wrapped.overlays.default` to its Nixpkgs import and select `pkgs.codium-xdg` and `pkgs.ssh-xdg`.
