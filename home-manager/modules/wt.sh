# wt — git/jj worktrees under ~/.ai-workspace/<repo>/<name>.
#
#   wt                       list worktrees, current repo first
#   wt <name>                cd into one (fish tab-completes the names)
#   wt new <branch> [base]   create (or reuse) one with minimal setup, cd in
#   wt rm [name] [--force]   remove one (default: the one you're in); the
#                            branch / jj commits are kept
#
# The fish `wt` function cds to the path written to $WT_CD_FILE; without it
# the path goes to stdout. WT_JJ=1: in a jj repo, `new` makes a jj workspace
# (no .git inside) and base is a jj revset (default: parent of source @).

root=${WT_ROOT:-$HOME/.ai-workspace}
log() { echo "wt: $*" >&2; }
die() { log "$*"; exit 1; }
usage() { die "usage: wt [name] | wt new <branch> [base] | wt rm [name] [--force]"; }
jump() { if [ -n "${WT_CD_FILE:-}" ]; then echo "$1" >"$WT_CD_FILE"; else echo "$1"; fi; }

# Main checkout of the repo that $1 is in, git or jj.
src_of() {
  local common jroot
  if common=$(git -C "$1" rev-parse --path-format=absolute --git-common-dir 2>/dev/null); then
    dirname "$common"
  elif jroot=$(cd "$1" && jj --ignore-working-copy root 2>/dev/null); then
    # A secondary workspace's .jj/repo is a file pointing at the main one's.
    if [ -f "$jroot/.jj/repo" ]; then
      (cd "$jroot/.jj" && cd "$(dirname "$(cat repo)")/.." && pwd)
    else
      echo "$jroot"
    fi
  else
    return 1
  fi
}

# Top of the worktree/workspace that $1 is in.
top_of() {
  git -C "$1" rev-parse --show-toplevel 2>/dev/null || (cd "$1" && jj --ignore-working-copy root 2>/dev/null)
}

list() {
  local src
  {
    if src=$(src_of "$PWD"); then
      echo "$src"
      git -C "$src" worktree list --porcelain 2>/dev/null | sed -n 's/^worktree //p'
      ls -d "$root/$(basename "$src")"/*/ 2>/dev/null
    fi
    # Every other repo with worktrees here: its main checkout, then them.
    local repo
    for repo in "$root"/*/; do
      set -- "$repo"*/
      [ -d "$1" ] || continue
      src_of "$1" || true
      printf '%s\n' "$@"
    done
  } | sed 's:/$::' | awk '!seen[$0]++' | while IFS= read -r p; do
    if [ -d "$p" ]; then echo "$p"; fi
  done
}

# A name (matched against worktree dir names, current repo first) or a path.
resolve() {
  if [ -d "$1" ]; then (cd "$1" && pwd); return; fi
  local p
  p=$(list | awk -v n="${1//\//-}" -F/ '$NF == n { print; exit }')
  [ -n "$p" ] || die "no worktree named '$1' (see: wt)"
  echo "$p"
}

cmd_rm() {
  local name="" force="" p s
  for a in "$@"; do
    case $a in
      --force) force=1 ;;
      *) [ -z "$name" ] || usage; name=$a ;;
    esac
  done
  if [ -n "$name" ]; then p=$(resolve "$name"); else p=$(top_of "$PWD") || die "not in a worktree"; fi
  s=$(src_of "$p") || die "not a worktree: $p"
  [ "$p" != "$s" ] || die "refusing to remove the main checkout: $p"
  if [ -e "$p/.git" ]; then
    git -C "$s" worktree remove ${force:+--force} "$p"
  else
    # Snapshot first so uncommitted edits survive as a jj commit.
    (cd "$p" && jj status >/dev/null)
    jj -R "$s" workspace forget "$(basename "$p")"
    rm -rf "$p"
  fi
  rmdir "$(dirname "$p")" 2>/dev/null || true
  log "removed $p"
  case $PWD/ in "$p"/*) jump "$s" ;; esac
}

cmd_new() {
  [ $# -ge 1 ] && [ $# -le 2 ] || usage
  local branch=$1 base=${2:-HEAD} src dest
  src=$(src_of "$PWD") || die "not in a git or jj repo"
  dest="$root/$(basename "$src")/${branch//\//-}"

  if [ -e "$dest" ]; then
    log "exists: $dest"
    jump "$dest"
    return
  fi

  mkdir -p "$(dirname "$dest")"
  if [ -n "${WT_JJ:-}" ] && [ -d "$src/.jj" ]; then
    jj -R "$src" workspace add --name "${branch//\//-}" ${2:+-r "$2"} "$dest" >&2
  elif git -C "$src" show-ref --verify --quiet "refs/heads/$branch"; then
    git -C "$src" worktree add "$dest" "$branch" >&2
  else
    git -C "$src" worktree add -b "$branch" "$dest" "$base" >&2
  fi
  cd "$dest"

  # Gitignored local config the checkout can't bring along.
  local p f
  for p in "$src"/.envrc "$src"/.env "$src"/.env.* "$src"/.claude/settings.local.json; do
    f=${p#"$src"/}
    [ -f "$p" ] && [ ! -e "$f" ] || continue
    mkdir -p "$(dirname "$f")" && cp "$p" "$f" && log "copied $f"
  done

  if [ -f .gitmodules ] && [ -e .git ]; then git submodule update --init --recursive >&2; fi
  if [ -f .envrc ] && command -v direnv >/dev/null; then direnv allow .; fi

  if [ -f pnpm-lock.yaml ]; then setup pnpm install --frozen-lockfile
  elif [ -f bun.lock ] || [ -f bun.lockb ]; then setup bun install --frozen-lockfile
  elif [ -f yarn.lock ]; then setup yarn install
  elif [ -f package-lock.json ]; then setup npm ci
  fi
  if [ -f uv.lock ]; then setup uv sync; fi
  if [ -f Gemfile.lock ]; then setup bundle install; fi

  jump "$dest"
}

# Run installs inside the repo's own environment (NixOS: no global toolchains).
run() {
  if [ -f .envrc ] && command -v direnv >/dev/null; then direnv exec . "$@"
  elif [ -f flake.nix ]; then nix develop -c "$@"
  elif [ -f shell.nix ] || [ -f default.nix ]; then nix-shell --run "$(printf '%q ' "$@")"
  else "$@"
  fi
}
setup() {
  log "+ $*"
  run "$@" >&2 || log "warning: '$*' failed; worktree left as is"
}

case ${1:-} in
  "") list | sed "s|^$HOME|~|" ;;
  new) shift; cmd_new "$@" ;;
  rm) shift; cmd_rm "$@" ;;
  -h | --help | help) usage ;;
  *)
    [ $# -eq 1 ] || usage
    p=$(resolve "$1")
    jump "$p"
    ;;
esac
