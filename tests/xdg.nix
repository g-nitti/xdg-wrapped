{ runCommand, xdg }:

runCommand "xdg-tests" { nativeBuildInputs = [ xdg ]; } ''
  set -euo pipefail

  expectFailure() {
    if "$@"; then
      printf 'Unexpected success: %s\n' "$*" >&2
      return 1
    fi
  }

  project="$TMPDIR/project with spaces"
  xdg init --print "$project" > fragment
  test ! -e "$project"
  xdg init "$project"
  cmp fragment "$project/.envrc"
  sed 's/^export //' fragment > assignments
  cmp assignments "$project/.env.local"
  rm "$project/.env.local"
  xdg init "$project"
  cmp assignments "$project/.env.local"

  printf 'XDG_CACHE_HOME=/custom/cache\n' > "$project/.env.local"
  cp "$project/.env.local" local-settings
  xdg init "$project"
  cmp fragment "$project/.envrc"
  cmp local-settings "$project/.env.local"

  printf '\n# Local additions\n' >> "$project/.envrc"
  cp "$project/.envrc" original
  expectFailure xdg init "$project"
  cmp original "$project/.envrc"

  moved="$TMPDIR/moved project"
  mv "$project" "$moved"
  (
    cd "$moved"
    source ./.envrc
    test "$XDG_CONFIG_HOME" = "$moved/.xdg/.config"
    test "$XDG_DATA_HOME" = "$moved/.xdg/.local/share"
    test "$XDG_STATE_HOME" = "$moved/.xdg/.local/state"
    test "$XDG_CACHE_HOME" = "$moved/.xdg/.cache"
  )

  export HOME="$TMPDIR/home"
  export XDG_DATA_HOME="$TMPDIR/data with spaces"
  export XDG_CONFIG_HOME=relative XDG_STATE_HOME=
  unset XDG_CACHE_HOME
  mkdir -p "$HOME/.config/vscodium/extensions" "$XDG_DATA_HOME/vscodium/extensions" \
    "$HOME/.local/state/vscodium/extensions" "$HOME/.cache/vscodium/extensions" \
    "$HOME/.cache/cache-only"

  xdg link "$moved" vscodium/extensions
  xdg link "$moved" vscodium/extensions
  test "$(readlink -f "$moved/.xdg/.config/vscodium/extensions")" = "$HOME/.config/vscodium/extensions"
  test "$(readlink -f "$moved/.xdg/.local/share/vscodium/extensions")" = "$XDG_DATA_HOME/vscodium/extensions"
  test "$(readlink -f "$moved/.xdg/.local/state/vscodium/extensions")" = "$HOME/.local/state/vscodium/extensions"
  expectFailure xdg link "$moved" cache-only
  test ! -e "$moved/.xdg/.cache"
  test ! -L "$moved/.xdg/.cache"

  xdg link --include-cache "$moved" vscodium/extensions
  test "$(readlink -f "$moved/.xdg/.cache/vscodium/extensions")" = "$HOME/.cache/vscodium/extensions"
  xdg link --include-cache "$moved" cache-only
  test "$(readlink -f "$moved/.xdg/.cache/cache-only")" = "$HOME/.cache/cache-only"

  concurrent="$TMPDIR/concurrent project"
  xdg link "$concurrent" vscodium/extensions &
  firstLink=$!
  xdg link "$concurrent" vscodium/extensions &
  secondLink=$!
  wait "$firstLink"
  wait "$secondLink"
  test "$(readlink -f "$concurrent/.xdg/.config/vscodium/extensions")" = "$HOME/.config/vscodium/extensions"
  test "$(readlink -f "$concurrent/.xdg/.local/share/vscodium/extensions")" = "$XDG_DATA_HOME/vscodium/extensions"
  test "$(readlink -f "$concurrent/.xdg/.local/state/vscodium/extensions")" = "$HOME/.local/state/vscodium/extensions"

  mkdir -p "$moved/.xdg/.config/partly-scoped" "$XDG_DATA_HOME/partly-scoped" \
    "$HOME/.local/state/partly-scoped"
  XDG_CONFIG_HOME="$moved/.xdg/.config" xdg link "$moved" partly-scoped
  test -d "$moved/.xdg/.config/partly-scoped"
  test ! -L "$moved/.xdg/.config/partly-scoped"
  test "$(readlink -f "$moved/.xdg/.local/share/partly-scoped")" = "$XDG_DATA_HOME/partly-scoped"
  test "$(readlink -f "$moved/.xdg/.local/state/partly-scoped")" = "$HOME/.local/state/partly-scoped"
  mkdir "$HOME/.config/partly-scoped"
  expectFailure xdg link "$moved" partly-scoped

  mkdir "$TMPDIR/old ssh" "$TMPDIR/new ssh"
  ln -s "$TMPDIR/old ssh" "$XDG_DATA_HOME/ssh"
  xdg link "$moved" ssh
  sshLink="$moved/.xdg/.local/share/ssh"
  case "$(readlink "$sshLink")" in /*) exit 1 ;; esac
  test "$(readlink -f "$sshLink")" = "$TMPDIR/old ssh"
  ln -sfn "$TMPDIR/new ssh" "$XDG_DATA_HOME/ssh"
  test "$(readlink -f "$sshLink")" = "$TMPDIR/new ssh"
  xdg link "$moved" ssh

  mkdir "$HOME/.config/[literal]"
  xdg link "$moved" '[literal]'
  test -L "$moved/.xdg/.config/[literal]"
  expectFailure xdg link "$moved" absent
  expectFailure xdg link "$moved" ../outside
  expectFailure xdg link "$moved" "$HOME/.config/[literal]"

  touch "$HOME/.config/file-only"
  expectFailure xdg link "$moved" file-only

  mkdir "$HOME/.config/conflict"
  printf 'existing\n' > "$moved/.xdg/.config/conflict"
  expectFailure xdg link "$moved" conflict
  test "$(cat "$moved/.xdg/.config/conflict")" = existing

  mkdir -p "$TMPDIR/outside" "$HOME/.config/redirect/nested"
  ln -s "$TMPDIR/outside" "$moved/.xdg/.config/redirect"
  expectFailure xdg link "$moved" redirect/nested
  test ! -e "$TMPDIR/outside/nested"
  for path in .config .local .cache; do
    test ! -e "$moved/$path"
    test ! -L "$moved/$path"
  done

  touch "$out"
''
