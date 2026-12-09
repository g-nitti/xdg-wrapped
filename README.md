# xdg-wrapped

A Nix flake with an XDG project environment helper and XDG-wrapped packages for Linux. Install any package in a system profile or include it in a development shell.

| Package | Commands | Behavior |
| --- | --- | --- |
| `codium-xdg` | `codium-xdg` | Defaults installed extensions to `$XDG_DATA_HOME/vscodium/extensions`, falling back to `~/.local/share/vscodium/extensions`. When `VSCODE_PORTABLE` points to an existing directory, VSCodium supplies the default extensions path. Set `VSCODE_EXTENSIONS` or pass `--extensions-dir` to choose another directory. The CLI flag takes precedence. The desktop launcher uses the same wrapper. |
| `ssh-xdg` | `ssh-xdg`, `scp-xdg`, `sftp-xdg`, `ssh-keygen-xdg` | Uses XDG paths for client configuration, default identity files, and the per-user known-hosts database. |
| `xdg` | `xdg` | Creates project-local XDG environments and links selected entries from your current environment. |

### Project environments

```sh
nix shell .#xdg
xdg init ./project
xdg link ./project vscodium/extensions
cd ./project
direnv allow
```

`xdg init DEST` creates a standalone `.envrc` and a `.env.local` in the destination. The `.envrc` exports paths under the project's `.xdg/` directory, and `.env.local` contains the same four assignments in dotenv syntax. Running `xdg init` again succeeds if `.envrc` still has the generated contents and preserves an existing `.env.local`.

| Variable | Project path |
| --- | --- |
| `XDG_CONFIG_HOME` | `.xdg/.config` |
| `XDG_DATA_HOME` | `.xdg/.local/share` |
| `XDG_STATE_HOME` | `.xdg/.local/state` |
| `XDG_CACHE_HOME` | `.xdg/.cache` |

Add `/.xdg/` to your project’s `.gitignore` because runtime data can include SSH keys.

Use `xdg init --print DEST` to print the same shell fragment for inclusion in an existing or generated `.envrc`. Printing leaves the destination untouched.

`xdg link [--include-cache] DEST NAME` looks for the literal relative path `NAME` in the current XDG config, data, and state homes. Pass `--include-cache` to also search the cache home. Unset, empty, or relative XDG variables fall back to `$HOME/.config`, `$HOME/.local/share`, `$HOME/.local/state`, and `$HOME/.cache` respectively. It links each matching directory into the corresponding project XDG home. Run it before entering the project to use your current environment as the source. The command can be repeated for the same links and fails if there are no matches or if a conflicting destination entry exists.

### OpenSSH paths

The package exposes the patched OpenSSH binaries directly. They resolve paths at runtime using the following defaults and overrides.

| Purpose | Default path | Override |
| --- | --- | --- |
| Client config | `$XDG_CONFIG_HOME/ssh/config` | `SSH_CONFIG_FILE` or the client's `-F` option |
| Client keys | `$XDG_DATA_HOME/ssh/` | `SSH_DATA_DIR` (absolute directory) |
| Host-key records | `$XDG_STATE_HOME/ssh/known_hosts` | `SSH_STATE_DIR` (absolute directory) |

Unset, empty, or relative XDG base directories fall back to `~/.config`, `~/.local/share`, and `~/.local/state` respectively. Plain `ssh-keygen-xdg` offers the data directory as the destination for the selected key type, for example `~/.local/share/ssh/id_ed25519`. The clients look for OpenSSH’s standard key filenames in that same directory. The patched SSH client makes the resolved `SSH_DATA_DIR` available inside its config, so you can select a named identity for a host.

```sshconfig
Host github-work
    HostName github.com
    User git
    IdentityFile "${SSH_DATA_DIR}/github-work"
    IdentitiesOnly yes
```

`UserKnownHostsFile` can override the client’s trust file for an individual host. The `ssh-keygen-xdg -F`, `-H`, and `-R` operations use the default XDG trust file. Use `ssh-keygen-xdg -f <path>` to choose an explicit file for the selected operation.

The patched SSH client gives a command-line `-F` priority over `SSH_CONFIG_FILE`, followed by the XDG client config if the file exists. Selecting any of these skips the system-wide client config. Add `Include /etc/ssh/ssh_config` to the selected file if you want those defaults. If the XDG config is absent, OpenSSH uses its normal config lookup when neither override is set. `SSH_CONFIG_FILE` can name an absolute path or a path relative to the working directory. When selected, the file must exist.

Build from this checkout:

```sh
nix build .#codium-xdg .#ssh-xdg .#xdg
```

With this flake declared as an input named `xdg-wrapped`, select `codium-xdg`, `ssh-xdg`, or `xdg` from `inputs.xdg-wrapped.packages.${system}`. To use the consuming project's configured VSCodium and OpenSSH builds, apply `inputs.xdg-wrapped.overlays.default` to its Nixpkgs import and select `pkgs.codium-xdg`, `pkgs.ssh-xdg`, or `pkgs.xdg`.
