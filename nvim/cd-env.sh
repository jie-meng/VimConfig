# Go to a directory and activate its environment. Sourced by the <S-F2> mapping
# (lua/plugins/terminal.lua) in the user's shell (zsh or bash):
#   . cd-env.sh <dir>

# Print the nearest of the given paths, from the current directory up to its git
# root (or up to, but not including, the home directory outside a repo)
_cd_env_find() {
  local dir="$PWD" name
  while :; do
    for name in "$@"; do
      if [ -e "${dir%/}/$name" ]; then
        printf '%s\n' "${dir%/}/$name"
        return 0
      fi
    done
    if [ -e "$dir/.git" ] || [ -z "$dir" ] || [ "$dir" = / ]; then return 1; fi
    dir="${dir%/*}"
    if [ "$dir" = "$HOME" ]; then return 1; fi
  done
}

# A real cd, so that fnm/nvm/direnv hooks switch versions
if cd -- "$1"; then
  _cd_env_venv=
  # ESP-IDF: the project's own esp-idf/ folder, or else $IDF_PATH
  if _cd_env_idf="$(_cd_env_find esp-idf/export.sh)"; then
    _cd_env_idf="${_cd_env_idf%/export.sh}"
  elif [ -n "$IDF_PATH" ] && _cd_env_find sdkconfig sdkconfig.defaults >/dev/null; then
    _cd_env_idf="$IDF_PATH"
  else
    _cd_env_idf=
    _cd_env_venv="$(_cd_env_find .venv/bin/activate venv/bin/activate env/bin/activate)"
  fi

  if [ -n "$_cd_env_venv" ]; then
    . "$_cd_env_venv"
  else
    # Leave the venv of the previous directory, if any
    if typeset -f deactivate >/dev/null; then deactivate; fi
    # export.sh is slow: skip it when this IDF is already active
    if [ -n "$_cd_env_idf" ] &&
      ! { [ "$IDF_PATH" = "$_cd_env_idf" ] && command -v idf.py >/dev/null; }; then
      . "$_cd_env_idf/export.sh"
    fi
  fi
fi
unset _cd_env_idf _cd_env_venv
unset -f _cd_env_find
