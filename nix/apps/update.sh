# Refreshes the version, revision and hash pins of the packages in nix/pkgs.
# Run from the repository root:
#   nix run .#update -- [--dry-run] [package ...]
#
# tag: the newest GitHub release is pinned (version + src hash).
# rev: the default-branch HEAD commit is pinned (rev + src hash, and the
#      0-unstable-<date> version when the package uses one).
# Afterwards every changed package gets its cargoHash (or the vendor hash of
# a cargoDeps fetchCargoVendor block) recomputed by a build with a fake hash.

ORG=storytold
DRY_RUN=0
ONLY=" "

usage() {
  echo "usage: nix run .#update -- [--dry-run] [package ...]"
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --dry-run) DRY_RUN=1 ;;
    -h | --help)
      usage
      exit 0
      ;;
    -*)
      echo "unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
    *) ONLY="$ONLY$1 " ;;
  esac
  shift
done

if [ ! -f flake.nix ] || [ ! -d nix/pkgs ]; then
  echo "run this from the repository root" >&2
  exit 1
fi

# package directory | GitHub repo | kind
SOURCES='craft-fonts|craft-fonts|rev
craft-i18n|craft-i18n|rev
deckcraft|deckcraft|tag
deckcraft-web|deckcraft|tag
figcraft|figcraft|tag
figcraft-web|figcraft|tag
gridcraft|gridcraft|tag
gridcraft-web|gridcraft|tag
pdfcraft|pdfcraft|tag
pdfcraft|craft-libs|rev
pdfcraft-web|pdfcraft|tag
pdfcraft-web|craft-libs|rev
wordcraft|wordcraft|tag
wordcraft-web|wordcraft|tag'

PKG_DIR=nix/pkgs
FAKE_HASH='sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA='
CHANGED=" "
FAILED=" "

# Rewrites pins in a package file. Arguments:
#   file, block start (literal, "" = none), repo key ("" = every block),
#   new rev, new hash (hash lines of matching blocks), new cargoHash,
#   new version (first version line of the file).
AWK_PROG='
function flush(   i, ok, line) {
  ok = (KEY == "")
  for (i = 1; i <= nb; i++)
    if (index(buf[i], "repo = \"" KEY "\";") > 0) ok = 1
  for (i = 1; i <= nb; i++) {
    line = buf[i]
    if (ok && NEWHASH != "" && line ~ /^ *hash = "/)
      sub(/hash = "[^"]*"/, "hash = \"" NEWHASH "\"", line)
    if (ok && NEWREV != "" && line ~ /^ *rev = "/)
      sub(/rev = "[^"]*"/, "rev = \"" NEWREV "\"", line)
    print line
  }
  nb = 0
}
{
  if (!inblk && START != "" && index($0, START) > 0) { inblk = 1; nb = 0 }
  if (inblk) {
    buf[++nb] = $0
    if ($0 ~ /^ *\};/) { inblk = 0; flush() }
    next
  }
  if (NEWCARGO != "" && index($0, "  cargoHash = \"") == 1) {
    print "  cargoHash = \"" NEWCARGO "\";"
    next
  }
  if (NEWVERSION != "" && !vdone && index($0, "  version = \"") == 1) {
    print "  version = \"" NEWVERSION "\";"
    vdone = 1
    next
  }
  print
}
'

log() { printf '%s\n' "$*" >&2; }

auth=()
if [ -n "${GITHUB_TOKEN:-}" ]; then
  auth=(-H "Authorization: Bearer $GITHUB_TOKEN")
fi

# Newest release tag (e.g. v0.20.0); falls back to the highest vX.Y.Z tag.
latest_tag() {
  local tag
  tag=$(curl -fsSL "${auth[@]}" "https://api.github.com/repos/$ORG/$1/releases/latest" 2>/dev/null |
    jq -r '.tag_name // empty') || true
  if [ -z "$tag" ]; then
    tag=$(git ls-remote --tags --refs "https://github.com/$ORG/$1.git" |
      cut -f2 | sed 's|refs/tags/||' |
      grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | sort -V | tail -n1)
  fi
  printf '%s\n' "$tag"
}

latest_rev() {
  git ls-remote "https://github.com/$ORG/$1.git" HEAD | head -n1 | cut -f1
}

commit_date() {
  local date
  date=$(curl -fsSL "${auth[@]}" "https://api.github.com/repos/$ORG/$1/commits/$2" |
    jq -r '.commit.committer.date[0:10]') || true
  if ! [[ "$date" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]; then
    log "$1: could not read the commit date for $2"
    return 1
  fi
  printf '%s\n' "$date"
}

# Hash as fetchFromGitHub computes it (unpacked archive, SRI format).
prefetch() {
  nix --extra-experimental-features 'nix-command flakes' \
    store prefetch-file --unpack --json "$1" | jq -r '.hash'
}

current_version() {
  grep -m1 '^  version = "' "$1" | sed -E 's/^  version = "([^"]*)".*/\1/'
}

# rev of the fetchFromGitHub block whose repo is $2.
current_rev() {
  awk -v KEY="$2" '
    index($0, "= fetchFromGitHub {") { inb = 1; rev = ""; ok = 0 }
    inb && index($0, "repo = \"" KEY "\";") { ok = 1 }
    inb && /^ *rev = "/ { s = $0; sub(/^ *rev = "/, "", s); sub(/".*/, "", s); rev = s }
    inb && /^ *\};/ { if (ok) { print rev; exit } inb = 0 }
  ' "$1"
}

rewrite() {
  local file=$1 tmp
  tmp=$(mktemp)
  awk -v START="$2" -v KEY="$3" -v NEWREV="$4" -v NEWHASH="$5" \
    -v NEWCARGO="$6" -v NEWVERSION="$7" "$AWK_PROG" "$file" > "$tmp"
  # Write through the existing file so its mode is kept.
  cat "$tmp" > "$file"
  rm -f "$tmp"
}

update_entry() {
  local dir=$1 repo=$2 kind=$3 file="$PKG_DIR/$1/package.nix"
  local tag new_version cur sha date hash newver

  if [ "$kind" = tag ]; then
    tag=$(latest_tag "$repo")
    new_version=${tag#v}
    cur=$(current_version "$file")
    if [ -z "$new_version" ] || [ "$new_version" = "$cur" ]; then
      log "$dir ($repo): up to date at $cur"
      return 0
    fi
    log "$dir ($repo): $cur -> $new_version"
    if [ "$DRY_RUN" = 1 ]; then return 0; fi
    hash=$(prefetch "https://github.com/$ORG/$repo/archive/$tag.tar.gz")
    rewrite "$file" "= fetchFromGitHub {" "$repo" "" "$hash" "" "$new_version"
  else
    sha=$(latest_rev "$repo")
    cur=$(current_rev "$file" "$repo")
    if [ -z "$sha" ] || [ "$sha" = "$cur" ]; then
      log "$dir ($repo): up to date at ${cur:0:12}"
      return 0
    fi
    date=$(commit_date "$repo" "$sha")
    newver=""
    if grep -q '^  version = "0-unstable-' "$file"; then
      newver="0-unstable-$date"
    fi
    log "$dir ($repo): ${cur:0:12} -> ${sha:0:12}${newver:+ (version $newver)}"
    if [ "$DRY_RUN" = 1 ]; then return 0; fi
    hash=$(prefetch "https://github.com/$ORG/$repo/archive/$sha.tar.gz")
    rewrite "$file" "= fetchFromGitHub {" "$repo" "$sha" "$hash" "" "$newver"
  fi

  case "$CHANGED" in
    *" $dir "*) ;;
    *) CHANGED="$CHANGED$dir " ;;
  esac
}

# Recomputes cargoHash (or the cargoDeps vendor hash) by building with a
# fake hash and reading the "got:" value from the mismatch error.
refresh_cargo() {
  local dir=$1 file="$PKG_DIR/$1/package.nix" backup out got

  if grep -q '^  cargoHash = "' "$file"; then
    rewrite "$file" "" "" "" "" "$FAKE_HASH" ""
  elif grep -q 'fetchCargoVendor {' "$file"; then
    rewrite "$file" "fetchCargoVendor {" "" "" "$FAKE_HASH" "" ""
  else
    log "$dir: no cargoHash or vendor hash to refresh"
    return 0
  fi

  backup=$(mktemp)
  cat "$file" > "$backup"
  log "$dir: building to compute the vendored dependency hash (slow)"
  out=$(nix --extra-experimental-features 'nix-command flakes' build --no-link ".#$dir" 2>&1) || true
  got=$(printf '%s\n' "$out" | sed -n 's/.*got: *\(sha256-[^ ]*\).*/\1/p' | head -n1)
  if [ -z "$got" ]; then
    cat "$backup" > "$file"
    rm -f "$backup"
    printf '%s\n' "$out" | tail -n 20 >&2
    log "$dir: could not determine the dependency hash; file restored"
    return 1
  fi
  rm -f "$backup"

  if grep -q '^  cargoHash = "' "$file"; then
    rewrite "$file" "" "" "" "" "$got" ""
  else
    rewrite "$file" "fetchCargoVendor {" "" "" "$got" "" ""
  fi
  log "$dir: dependency hash -> $got"
}

while IFS='|' read -r dir repo kind; do
  [ -z "$dir" ] && continue
  if [ "$ONLY" != " " ] && [[ "$ONLY" != *" $dir "* ]]; then
    continue
  fi
  if ! update_entry "$dir" "$repo" "$kind"; then
    log "$dir ($repo): update failed"
    FAILED="$FAILED$dir/$repo "
  fi
done <<< "$SOURCES"

if [ "$DRY_RUN" = 1 ]; then
  log "dry run: no files changed"
  exit 0
fi

for dir in $CHANGED; do
  if ! refresh_cargo "$dir"; then
    FAILED="$FAILED$dir/cargo "
  fi
done

log ""
if [ "$CHANGED" = " " ]; then
  log "nothing to update"
else
  log "updated:$CHANGED"
  log "review with: git diff -- nix/pkgs"
fi
if [ "$FAILED" != " " ]; then
  log "failed:$FAILED"
  exit 1
fi
log "not updated automatically: nixpkgs input (flake.lock) and the harfbuzz fork rev in wordcraft"
