{ runCommand, ssh-xdg }:

runCommand "ssh-xdg-tests" { nativeBuildInputs = [ ssh-xdg ]; } ''
  set -euo pipefail
  export LC_ALL=C
  export HOME="$TMPDIR/home"
  export XDG_CONFIG_HOME="$TMPDIR/config %d"
  export XDG_DATA_HOME="$TMPDIR/data %d"
  export XDG_STATE_HOME="$TMPDIR/state %d"
  unset SSH_CONFIG_FILE SSH_DATA_DIR SSH_STATE_DIR SSH_AUTH_SOCK

  for client in ssh scp sftp ssh-keygen; do
    executable="${ssh-xdg}/bin/$client-xdg"
    test -x "$executable"
    test ! -e "${ssh-xdg}/bin/$client"
    test "$(head -c 2 "$executable")" != '#!'
  done

  assertLine() {
    if ! grep -Fx -- "$1" "$2"; then
      cat "$2" >&2
      return 1
    fi
  }

  generateDefaultKey() {
    local expected=$1
    shift
    printf '\n' | ssh-keygen-xdg -q -N "" "$@" > keygen.log
    test -f "$expected"
    test -f "$expected.pub"
  }

  mkdir -p "$HOME" "$XDG_CONFIG_HOME/ssh"
  cat > "$XDG_CONFIG_HOME/ssh/config" <<CONFIG
  Host selected
    HostName example.invalid
    IdentityFile "$HOME/selected-key"
    UserKnownHostsFile "$HOME/selected-hosts"
  Host derived-key
    IdentityFile "\''${SSH_DATA_DIR}/derived-key"
  Host *
    BatchMode yes
  CONFIG

  generateDefaultKey "$XDG_DATA_HOME/ssh/id_ed25519"
  generateDefaultKey "$XDG_DATA_HOME/ssh/id_ecdsa" -t ecdsa
  ssh-keygen-xdg -q -N "" -t ed25519 -f "$HOME/explicit-key"
  test -f "$HOME/explicit-key.pub"
  ssh-keygen-xdg -q -N "" -t ed25519 -f "$XDG_DATA_HOME/ssh/derived-key"

  "${ssh-xdg}/bin/ssh-xdg" -G selected > selected.log
  assertLine 'hostname example.invalid' selected.log
  assertLine "identityfile $HOME/selected-key" selected.log
  assertLine "userknownhostsfile $HOME/selected-hosts" selected.log

  ssh-xdg -G -F none -i "$HOME/explicit-key" \
    -o "UserKnownHostsFile=$HOME/explicit-hosts" selected > explicit.log
  assertLine 'hostname selected' explicit.log
  assertLine "identityfile $HOME/explicit-key" explicit.log
  assertLine "userknownhostsfile $HOME/explicit-hosts" explicit.log

  ssh-xdg -G default > default.log
  grep -E '^userknownhostsfile ' default.log | grep -F -- "$XDG_STATE_HOME/ssh/known_hosts"
  checkIdentityLoading() {
    if "$@" > /dev/null 2> connect.log; then
      exit 1
    fi
    grep -F "Reading configuration data $XDG_CONFIG_HOME/ssh/config" connect.log
    grep -F "identity file $XDG_DATA_HOME/ssh/id_ed25519 type " connect.log | grep -v 'type -1'
  }
  checkIdentityLoading ssh-xdg -v -o ProxyCommand=false default
  checkIdentityLoading scp-xdg -v -o ProxyCommand=false default:file "$HOME/copied-file"
  checkIdentityLoading sftp-xdg -v -o ProxyCommand=false -b /dev/null default
  if ssh-xdg -v -o ProxyCommand=false derived-key > /dev/null 2> derived-key.log; then
    exit 1
  fi
  grep -F "identity file $XDG_DATA_HOME/ssh/derived-key type " derived-key.log | grep -v 'type -1'

  mkdir -p "$XDG_STATE_HOME/ssh"
  { printf 'example.invalid '; cat "$XDG_DATA_HOME/ssh/id_ed25519.pub"; } \
    > "$XDG_STATE_HOME/ssh/known_hosts"
  ssh-keygen-xdg -F example.invalid
  ssh-keygen-xdg -H
  grep -F '|1|' "$XDG_STATE_HOME/ssh/known_hosts"
  ssh-keygen-xdg -F example.invalid
  ssh-keygen-xdg -R example.invalid
  test ! -s "$XDG_STATE_HOME/ssh/known_hosts"

  mkdir -p "$HOME/.config/ssh"
  printf 'Host *\n    HostName fallback.invalid\n' > "$HOME/.config/ssh/config"
  unset XDG_CONFIG_HOME XDG_DATA_HOME XDG_STATE_HOME
  ssh-xdg -G fallback > fallback.log
  assertLine 'hostname fallback.invalid' fallback.log
  grep -E '^userknownhostsfile ' fallback.log | grep -F -- "$HOME/.local/state/ssh/known_hosts"
  generateDefaultKey "$HOME/.local/share/ssh/id_ed25519"

  export XDG_CONFIG_HOME=relative-config XDG_DATA_HOME=relative-data XDG_STATE_HOME=relative-state
  ssh-xdg -G fallback > relative.log
  assertLine 'hostname fallback.invalid' relative.log
  grep -E '^userknownhostsfile ' relative.log | grep -F -- "$HOME/.local/state/ssh/known_hosts"
  generateDefaultKey "$HOME/.local/share/ssh/id_ecdsa" -t ecdsa

  printf 'Host *\n    HostName config-override.invalid\n' > custom-config
  SSH_CONFIG_FILE= ssh-xdg -G fallback > config-empty.log
  assertLine 'hostname fallback.invalid' config-empty.log
  SSH_CONFIG_FILE=custom-config ssh-xdg -G fallback > config-override.log
  assertLine 'hostname config-override.invalid' config-override.log

  printf 'Host *\n    HostName literal-none.invalid\n' > none
  SSH_CONFIG_FILE=none ssh-xdg -G fallback > config-none.log
  assertLine 'hostname literal-none.invalid' config-none.log

  if SSH_CONFIG_FILE=absent-config ssh-xdg -G fallback > /dev/null 2> missing-config.log; then
    exit 1
  fi
  grep -F absent-config missing-config.log
  SSH_CONFIG_FILE=absent-config ssh-xdg -G -F custom-config fallback > explicit-config.log
  assertLine 'hostname config-override.invalid' explicit-config.log
  SSH_CONFIG_FILE=custom-config ssh-xdg -G -F none fallback > config-disabled.log
  assertLine 'hostname fallback' config-disabled.log

  if SSH_DATA_DIR=relative ssh-xdg -G default 2> invalid-dir.log; then
    exit 1
  fi
  grep -F 'SSH_DATA_DIR must be an absolute path' invalid-dir.log

  export SSH_DATA_DIR="$TMPDIR/custom data %d" SSH_STATE_DIR="$TMPDIR/custom state %d"
  generateDefaultKey "$SSH_DATA_DIR/id_ed25519"
  ssh-xdg -G fallback > overrides.log
  grep -E '^userknownhostsfile ' overrides.log | grep -F -- "$SSH_STATE_DIR/known_hosts"
  mkdir -p "$SSH_STATE_DIR"
  { printf 'override.invalid '; cat "$SSH_DATA_DIR/id_ed25519.pub"; } \
    > "$SSH_STATE_DIR/known_hosts"
  ssh-keygen-xdg -F override.invalid

  touch "$out"
''
