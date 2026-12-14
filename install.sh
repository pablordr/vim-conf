#!/usr/bin/env bash
# Link the Vim configuration and its Org filetype extension.
set -euo pipefail

repo="$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
plugins="$HOME/.vim/after/ftplugin"

for file in vimrc org.vim; do
  if [[ ! -f "$repo/$file" ]]; then
    echo "Missing $file beside install.sh" >&2
    exit 1
  fi
done

link_file() {
  local src="$1" dest="$2" backup
  if [[ -L "$dest" ]]; then
    if [[ "$dest" -ef "$src" ]]; then
      echo "ok      $dest"
      return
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
}

mkdir -p "$plugins"
link_file "$repo/vimrc" "$HOME/.vimrc"
link_file "$repo/org.vim" "$plugins/org.vim"
