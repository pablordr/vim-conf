#!/usr/bin/env bash
# Link this repository's vimrc into the user's home directory.
set -euo pipefail

repo="$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
src="$repo/vimrc"
dest="$HOME/.vimrc"

if [[ ! -f "$src" ]]; then
  echo "Missing vimrc beside install.sh" >&2
  exit 1
fi

if [[ -L "$dest" ]]; then
  if [[ "$dest" -ef "$src" ]]; then
    echo "ok      $dest"
    exit 0
  fi
  rm "$dest"
elif [[ -e "$dest" ]]; then
  backup="$dest.bak.$(date +%Y%m%d%H%M%S)"
  while [[ -e "$backup" || -L "$backup" ]]; do
    backup="$backup.bak"
  done
  mv "$dest" "$backup"
  echo "backup  $dest -> $backup"
fi

ln -s "$src" "$dest"
echo "link    $dest -> $src"
