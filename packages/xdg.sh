usage() {
  printf '%s\n' 'Usage: xdg init [--print] DEST' '       xdg link [--include-cache] DEST NAME'
}

fail() {
  printf 'xdg: %s\n' "$*" >&2
  exit 1
}

xdg_assignments() {
  local prefix=${1-}
  cat <<ASSIGNMENTS
${prefix}XDG_CONFIG_HOME="\$PWD/.xdg/.config"
${prefix}XDG_DATA_HOME="\$PWD/.xdg/.local/share"
${prefix}XDG_STATE_HOME="\$PWD/.xdg/.local/state"
${prefix}XDG_CACHE_HOME="\$PWD/.xdg/.cache"
ASSIGNMENTS
}

same_envrc() {
  [[ -f $1 && ! -L $1 ]] && cmp -s -- "$1" <(xdg_assignments 'export ')
}

create_env_file() (
  local target=$1 temporary
  shift
  temporary=$(mktemp -- "$target.XXXXXXXX") || return
  trap 'rm -f -- "$temporary"' EXIT
  xdg_assignments "$@" > "$temporary" || return
  ln -T -- "$temporary" "$target" 2>/dev/null
)

init() {
  if [[ ${1-} == --print ]]; then
    [[ $# == 2 && -n $2 ]] || fail 'usage: xdg init [--print] DEST'
    xdg_assignments 'export '
    return
  fi
  [[ ${1-} != -- ]] || shift
  [[ $# == 1 && -n $1 ]] || fail 'usage: xdg init [--print] DEST'

  local envrc=$1/.envrc env_local=$1/.env.local
  if [[ -e $envrc || -L $envrc ]]; then
    same_envrc "$envrc" || fail "already exists: $envrc"
  else
    mkdir -p -- "$1"
    create_env_file "$envrc" 'export ' || same_envrc "$envrc" || fail "could not create $envrc"
  fi

  if [[ ! -f $env_local ]]; then
    create_env_file "$env_local" || [[ -f $env_local ]] || fail "could not create $env_local"
  fi
}

check_parents() {
  local destination=$1 rest=$2
  while [[ $rest == */* ]]; do
    destination+=/${rest%%/*}
    rest=${rest#*/}
    if [[ -L $destination || ( -e $destination && ! -d $destination ) ]]; then
      fail "destination parent must be a directory: $destination"
    fi
  done
}

link() {
  local -a variables=(XDG_CONFIG_HOME XDG_DATA_HOME XDG_STATE_HOME)
  local -a homes=(.config .local/share .local/state)
  if [[ ${1-} == --include-cache ]]; then
    variables+=(XDG_CACHE_HOME)
    homes+=(.cache)
    shift
  fi
  [[ ${1-} != -- ]] || shift
  [[ $# == 2 && -n $1 && -n $2 ]] || fail 'usage: xdg link [--include-cache] DEST NAME'

  local destination name=$2
  case /$name/ in
    *//*|*/./*|*/../*) fail "NAME must be a relative directory name: $name" ;;
  esac
  IFS= read -r -d '' destination < <(realpath -mz -- "$1") || fail "invalid destination: $1"
  destination=${destination%/}

  local -a sources=() targets=()
  local index variable home source relative target parent prefix matched=0
  for index in "${!variables[@]}"; do
    variable=${variables[index]}
    home=${!variable-}
    if [[ $home != /* ]]; then
      [[ ${HOME-} == /* ]] || fail "HOME must be absolute when $variable is unset or relative"
      home=$HOME/${homes[index]}
    fi

    [[ -d $home/$name ]] || continue
    matched=1
    IFS= read -r -d '' source < <(realpath -ez -- "$home/$name") || fail "invalid source: $home/$name"
    relative=.xdg/${homes[index]}/$name
    check_parents "$destination" "$relative"
    target=$destination/$relative

    if [[ -e $target || -L $target ]]; then
      if [[ -d $target && $target -ef $source ]]; then
        continue
      fi
      fail "already exists: $target"
    fi
    if [[ $target == "${source%/}/"* ]]; then
      fail "destination is inside source: $target"
    fi
    sources+=("$home/$name")
    targets+=("$target")
  done

  [[ $matched == 1 ]] || fail "no XDG directories found for $name"
  for index in "${!targets[@]}"; do
    target=${targets[index]}
    parent=${target%/*}
    mkdir -p -- "$parent"

    # Keep symlinks in the source path so later changes to them are visible.
    prefix=
    while [[ ${sources[index]} != "$parent/"* ]]; do
      parent=${parent%/*}
      prefix+=../
    done
    source=${sources[index]#"$parent/"}
    if ! ln -sT -- "./$prefix$source" "$target" 2>/dev/null; then
      [[ -d $target && $target -ef ${sources[index]} ]] || fail "could not create link: $target"
    fi
  done
}

case ${1-} in
  init) shift; init "$@" ;;
  link) shift; link "$@" ;;
  -h|--help) usage ;;
  *) usage >&2; exit 1 ;;
esac
