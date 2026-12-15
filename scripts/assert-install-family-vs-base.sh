#!/usr/bin/env bash
# assert-install-family-vs-base.sh: setup.sh at this head against setup.sh at the
# release before the Compose project name was recorded (BASE below), over one
# matrix of trees and hosts. Every difference must be listed in ALLOWED.
#
#   I1  No weaker than base. Where base refuses, head refuses and leaves the tree
#       byte-identical.
#   I2  Installed stacks keep theirs. A tree set up by base under an environment
#       name E, or a name its override file or COMPOSE_FILE overlay sets, then
#       given this head's files, re-runs under E: head exits 0, resolves the
#       project base resolves, and changes no secret line. A cell with
#       rerun=unset re-runs with no name exported instead. Where head refuses, it
#       leaves the tree byte-identical.
#   I3  Writer and reader agree. After head exits 0, `docker compose config` with
#       no COMPOSE_PROJECT_NAME resolves the name head printed, and a Postgres
#       password compose resolved before the run is unchanged.
#
# The engine is a stub, as in assert-install-family.sh: the real compose CLI
# answers `compose config`, and volume, network and container listings come from
# a fixture host. Base filters volumes by compose label; in the fixture every
# volume named `<p>_...` carries the label of project p, as compose would have
# created it, and any other name carries none.
#
# The matrix is pruned around one reference tree (a .env copied from the
# example, no runtime/ or certs/, no name exported, Docker up): each axis is
# varied against the host states it can change the answer for, not crossed with
# every other axis. See cells() for the list.
#
# BASE must be in this clone (CI fetches it), or INSTALL_FAMILY_BASE_TREE must
# name an extracted copy of it. JOBS sets the parallelism (default 4).
set -uo pipefail

BASE=647deffa3f6ee72e832a77a2cfe6b14f3ca4b3f9
SELF="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}")"
ROOT="$(cd "$(dirname "$SELF")/.." && pwd)"

# ── Expected differences: KIND|CELL GLOB|why ──────────────────────────────────
# A KIND is one of: head-refuses (base accepted), head-accepts (base refused),
# name-differs (both accepted, under different projects), I2-refused,
# I2-project, I2-secret, I3-name, I3-password. Every finding must match a line,
# and every line must match a finding.
ALLOWED='
name-differs(tetrix->metafour)|fresh *pw=none *env=unset *|A new install on a host with no tetrix or metafour state is born metafour: the point of this change.
name-differs(tetrix->metafour)|fresh *pw=export *env=unset *|As pw=none: setup.sh does not read this spelling, so it is not evidence of an earlier run (M1).
name-differs(tetrix->metafour)|fresh *pw=blank *env=unset *|As pw=export.
name-differs(tetrix->metafour)|fresh *pw=spaces *env=unset *|As pw=export.
name-differs(tetrix->metafour)|fresh *pw=quoted-empty *env=unset *|As pw=none: compose resolves no password.
name-differs(tetrix->metafour)|fresh *pw=dup-empty *env=unset *|As pw=none: compose resolves no password (the last assignment is empty).
head-refuses|fresh *docker=down*|Docker down, setup.sh never ran here: head cannot see the host, so it refuses. Base skipped its check.
head-refuses|fresh *host=metafour *|A metafour install on the host: base checked only the project it would run under.
head-refuses|fresh *pw=quoted-empty *host=tetrix *|Compose resolves no password, so this is a new directory beside tetrix state. Base read the quotes as a value.
head-refuses|fresh *pw=dup-empty *host=tetrix *|Compose resolves no password (the last assignment is empty). Base read the first line.
head-refuses|fresh *name=dup-empty *host=tetrix *|Compose reads no name, so this directory would run tetrix beside tetrix state. Base read acme from the first line.
head-refuses|fresh *name=export *host=other *|Compose runs this directory as acme, whose state the host holds. Base read no name and checked tetrix.
head-refuses|fresh *name=blank *host=other *|As name=export.
head-refuses|fresh *name=spaces *host=other *|As name=export.
head-refuses|fresh *name=plain *env=tetrix *|The environment and .env name two projects.
head-refuses|fresh *name=plain *env=metafour*|The environment and .env name two projects.
head-accepts|fresh *name=export *host=tetrix *|Compose runs this directory as acme, and the host holds none of acme. Base read no name and refused for tetrix.
head-accepts|fresh *name=blank *host=tetrix *|As name=export.
head-accepts|fresh *name=spaces *host=tetrix *|As name=export.
head-accepts|fresh *name=dup-empty *host=other *|Compose reads no name; head records metafour, leaving acme alone. Base read acme from the first line.
I3-name|fresh dotenv=example pw=plain name=none rt=no env=metafour host=tetrix docker=up|S2, kept at base parity: a tree setup.sh ran in, with no name in .env, runs under an exported name and does not record it.
I3-name|fresh dotenv=example pw=plain name=none rt=no env=metafour2 host=tetrix docker=up|As above.
I3-name|installed *name=none *env=tetrix2 *|As above: such an install may always have run with that name exported.
I2-refused|installed dotenv=example pw=none name=none rt=no env=tetrix2 host=own docker=up rerun=unset|Base ran this tree under an exported tetrix2, and it is re-run without the export. Its containers carry this directory and project tetrix2, so head refuses and lists them: nothing on the tree names tetrix2, so any record would be a guess, and tetrix is the project of any other install named so. The tree is left as it was.
I3-name|installed *name=none *env=metafour *|As above.
I3-password|fresh dotenv=absent pw=export *host=clean *|A new install: setup.sh does not read this spelling, so it appends a generated password, which compose uses. Base does the same. No data exists yet.
I3-password|fresh dotenv=absent pw=blank *host=clean *|As pw=export.
I3-password|fresh dotenv=absent pw=spaces *host=clean *|As pw=export.
'

# ── Stubs ─────────────────────────────────────────────────────────────────────
write_stubs() {
  local bin="$1"
  mkdir -p "$bin"
  cat >"${bin}/docker" <<STUB
#!/usr/bin/env bash
REAL_DOCKER="${REAL_DOCKER}"
STUB
  cat >>"${bin}/docker" <<'STUB'
case "${1:-} ${2:-}" in
  "volume ls"|"network ls"|"ps -a"|"info ")
    [ "${FAKE_DOCKER_DOWN:-0}" = 1 ] && exit 1
    # Containers by the directory compose stamped on them: docker-workdirs holds
    # "<directory><TAB><project>" lines.
    for arg in "$@"; do
      case "$arg" in
        label=com.docker.compose.project.working_dir=*)
          awk -F '\t' -v d="${arg#label=com.docker.compose.project.working_dir=}" '$1 == d { print $2 }' \
            "${FAKE_HOST}/docker-workdirs" 2>/dev/null
          exit 0 ;;
      esac
    done
    case "$1" in
      volume) f=volumes ;; network) f=networks ;; ps) f=containers ;; *) exit 0 ;;
    esac
    label=""
    for arg in "$@"; do
      case "$arg" in label=com.docker.compose.project=*) label="${arg#label=com.docker.compose.project=}" ;; esac
    done
    if [ -n "$label" ]; then
      grep "^${label}_" "${FAKE_HOST}/docker-${f}" 2>/dev/null
    else
      cat "${FAKE_HOST}/docker-${f}" 2>/dev/null
    fi
    exit 0 ;;
esac
if [ "${1:-}" = compose ]; then
  [ "${2:-}" = version ] && exec "$REAL_DOCKER" "$@"
  for arg in "$@"; do
    [ "$arg" = config ] && exec "$REAL_DOCKER" "$@"
  done
fi
exit 0
STUB
  cat >"${bin}/curl" <<'STUB'
#!/usr/bin/env bash
out=""
while [ $# -gt 0 ]; do
  case "$1" in -o) out="$2"; shift 2 ;; *) shift ;; esac
done
[ -n "$out" ] && printf '{"keys":{"k1":"-----BEGIN PUBLIC KEY-----\\nAA==\\n-----END PUBLIC KEY-----\\n"}}' >"$out"
exit 0
STUB
  printf '#!/usr/bin/env bash\ncat >/dev/null\nexit 0\n' >"${bin}/sudo"
  chmod +x "${bin}/docker" "${bin}/curl" "${bin}/sudo"
}

# ── The matrix ────────────────────────────────────────────────────────────────
# A cell: "fresh|installed" then key=value words. Defaults are the reference tree.
cells() {
  local pw name host env
  # Password spellings, against a clean host and an installed tetrix.
  for pw in none plain export blank spaces quoted quoted-empty dup-empty crlf; do
    for host in clean tetrix; do
      echo "fresh dotenv=example pw=${pw} name=none rt=no env=unset host=${host} docker=up"
      echo "fresh dotenv=absent pw=${pw} name=none rt=no env=unset host=${host} docker=up"
    done
  done
  # Every host state, with no password and with setup.sh's own.
  for pw in none plain; do
    for host in metafour other pin-install pin-external; do
      echo "fresh dotenv=example pw=${pw} name=none rt=no env=unset host=${host} docker=up"
    done
  done
  # An override pinning a volume with the prefix of the project .env names.
  echo "fresh dotenv=example pw=none name=plain rt=no env=unset host=pin-acme docker=up"
  # Name spellings, against a clean host, the named project's state, and tetrix's.
  for name in plain export blank spaces quoted dup-empty crlf; do
    for host in clean other tetrix; do
      echo "fresh dotenv=example pw=none name=${name} rt=no env=unset host=${host} docker=up"
    done
  done
  # The environment, with and without a name in .env and setup.sh's password.
  for env in tetrix metafour metafour2; do
    for host in clean tetrix other; do
      echo "fresh dotenv=example pw=none name=none rt=no env=${env} host=${host} docker=up"
      echo "fresh dotenv=example pw=none name=plain rt=no env=${env} host=${host} docker=up"
    done
    echo "fresh dotenv=example pw=plain name=none rt=no env=${env} host=tetrix docker=up"
  done
  # .env absent, copied, or token-only; runtime/ and certs/; Docker down.
  for dotenv in absent example token; do
    for host in clean tetrix; do
      echo "fresh dotenv=${dotenv} pw=none name=none rt=yes env=unset host=${host} docker=up"
      echo "fresh dotenv=${dotenv} pw=none name=none rt=no env=unset host=${host} docker=down"
    done
    echo "fresh dotenv=${dotenv} pw=none name=none rt=no env=unset host=tetrix docker=up"
  done
  echo "fresh dotenv=example pw=plain name=none rt=no env=unset host=tetrix docker=down"
  echo "fresh dotenv=example pw=none name=plain rt=no env=unset host=clean docker=down"
  # I2: base sets the tree up under E, head re-runs it.
  for dotenv in absent example token; do
    for pw in none export blank quoted; do
      echo "installed dotenv=${dotenv} pw=${pw} name=none rt=no env=unset host=own docker=up"
    done
  done
  for env in unset tetrix2 metafour; do
    echo "installed dotenv=example pw=none name=none rt=no env=${env} host=own docker=up"
    echo "installed dotenv=example pw=none name=none rt=no env=${env} host=own+metafour docker=up"
    echo "installed dotenv=example pw=none name=none rt=no env=${env} host=own docker=down"
  done
  echo "installed dotenv=example pw=none name=plain rt=no env=unset host=own+metafour docker=up"
  # The project named by an override file or a COMPOSE_FILE overlay, not .env.
  for name in override composefile; do
    echo "installed dotenv=example pw=none name=${name} rt=no env=unset host=own docker=up"
  done
  # Set up under an exported name, re-run without it.
  echo "installed dotenv=example pw=none name=none rt=no env=tetrix2 host=own docker=up rerun=unset"
}

# ── One cell ──────────────────────────────────────────────────────────────────
pw_seed() {
  case "$1" in
    none) ;;
    plain) printf 'POSTGRES_PASSWORD=pw-seeded\n' ;;
    export) printf 'export POSTGRES_PASSWORD=pw-seeded\n' ;;
    blank) printf ' POSTGRES_PASSWORD=pw-seeded\n' ;;
    spaces) printf 'POSTGRES_PASSWORD = pw-seeded\n' ;;
    quoted) printf 'POSTGRES_PASSWORD="pw-seeded"\n' ;;
    quoted-empty) printf 'POSTGRES_PASSWORD=""\n' ;;
    dup-empty) printf 'POSTGRES_PASSWORD=pw-seeded\nexport POSTGRES_PASSWORD=\n' ;;
    crlf) printf 'POSTGRES_PASSWORD=pw-seeded\r\n' ;;
  esac
}
name_seed() {
  case "$1" in
    none) ;;
    plain) printf 'COMPOSE_PROJECT_NAME=acme\n' ;;
    export) printf 'export COMPOSE_PROJECT_NAME=acme\n' ;;
    blank) printf ' COMPOSE_PROJECT_NAME=acme\n' ;;
    spaces) printf 'COMPOSE_PROJECT_NAME = acme\n' ;;
    quoted) printf 'COMPOSE_PROJECT_NAME="acme"\n' ;;
    dup-empty) printf 'COMPOSE_PROJECT_NAME=acme\nexport COMPOSE_PROJECT_NAME=\n' ;;
    crlf) printf 'COMPOSE_PROJECT_NAME=acme\r\n' ;;
    composefile) printf 'COMPOSE_FILE=docker-compose.yml:extra.yml\n' ;;
  esac
}

seed_tree() {
  local tree="$1" dotenv="$2" pw="$3" name="$4" rt="$5" host="$6" seeds
  case "$dotenv" in
    example) cp "${tree}/.env.example" "${tree}/.env" ;;
    token) printf 'LICENSE_TOKEN=lic-test' >"${tree}/.env" ;;
  esac
  seeds="$(pw_seed "$pw"; name_seed "$name"; echo .)"; seeds="${seeds%.}"
  if [ -n "$seeds" ]; then
    if [ -s "${tree}/.env" ] && [ -n "$(tail -c 1 "${tree}/.env")" ]; then echo >>"${tree}/.env"; fi
    printf '%s' "$seeds" >>"${tree}/.env"
  fi
  if [ "$rt" = yes ]; then mkdir -p "${tree}/runtime" "${tree}/certs"; fi
  case "$name" in
    override) printf 'name: legacy\n' >"${tree}/docker-compose.override.yml" ;;
    composefile) printf 'name: legacy\n' >"${tree}/extra.yml" ;;
  esac
  case "$host" in
    pin-install) printf 'volumes:\n  postgres-data:\n    name: tetrix_postgres-data\n' \
                   >"${tree}/docker-compose.override.yml" ;;
    pin-acme) printf 'volumes:\n  postgres-data:\n    name: acme_postgres-data\n' \
                   >"${tree}/docker-compose.override.yml" ;;
    pin-external) printf 'volumes:\n  shared-certs:\n    external: true\n    name: site-shared-certs\n' \
                   >"${tree}/docker-compose.override.yml" ;;
  esac
}

# add_project HOST P [DIR]: what a started install of project P, run from DIR,
# leaves on the host.
add_project() {
  printf '%s_postgres-data\n%s_vault-data\n' "$2" "$2" >>"${1}/docker-volumes"
  echo "${2}_default" >>"${1}/docker-networks"
  echo "$2" >>"${1}/docker-containers"
  printf '%s\t%s\n' "${3:-/srv/${2}}" "$2" >>"${1}/docker-workdirs"
}

seed_host() {
  local h="$1"
  mkdir -p "$h"; : >"${h}/docker-volumes"; : >"${h}/docker-networks"; : >"${h}/docker-containers"
  : >"${h}/docker-workdirs"
  case "$2" in
    tetrix|metafour) add_project "$h" "$2" ;;
    other) add_project "$h" acme ;;
    pin-install) echo tetrix_postgres-data >"${h}/docker-volumes" ;;
    pin-acme) echo acme_postgres-data >"${h}/docker-volumes" ;;
    pin-external) echo site-shared-certs >"${h}/docker-volumes" ;;
  esac
}

# run_setup TREE HOST ENVNAME DOCKER: setup.sh --no-start; exit code out, log beside.
run_setup() {
  local tree="$1" host="$2" env="$3" docker="$4" down=0
  [ "$docker" = down ] && down=1
  (
    cd "$tree" || exit 99
    unset COMPOSE_PROJECT_NAME
    # shellcheck disable=SC2030  # for this run only
    [ "$env" = unset ] || export COMPOSE_PROJECT_NAME="$env"
    OPENAI_API_KEY=sk-vs-base FAKE_HOST="$host" FAKE_DOCKER_DOWN="$down" \
      INSTALL_FAMILY_HOST_ROOT="${host}/root" PATH="${WORK}/bin:${PATH}" \
      bash scripts/setup.sh --no-start </dev/null >"${tree}.log" 2>&1
  )
}

# The project compose resolves in TREE: with no COMPOSE_PROJECT_NAME, or under ENV.
compose_name() {
  local tree="$1" env="${2:-unset}"
  (
    cd "$tree" || exit 1
    unset COMPOSE_PROJECT_NAME
    # shellcheck disable=SC2031  # for this call only
    [ "$env" = unset ] || export COMPOSE_PROJECT_NAME="$env"
    "$REAL_DOCKER" compose config --no-interpolate --format json 2>/dev/null
  ) | python3 -c 'import json, sys; print(json.load(sys.stdin)["name"])' 2>/dev/null
}

# A digest of the POSTGRES_PASSWORD compose resolves from TREE's .env, empty when
# it resolves none. Never the value itself.
compose_password() {
  # shellcheck disable=SC2016  # for compose to expand
  printf '%s\n' 'name: p' 'services:' '  p:' '    image: scratch' '    environment:' \
      '      P: "${POSTGRES_PASSWORD:-}"' \
    | env -u POSTGRES_PASSWORD -u COMPOSE_PROJECT_NAME \
      "$REAL_DOCKER" compose -f - --project-directory "$1" config 2>/dev/null \
    | sed -n 's/^ *P: //p' | tr -d '"' | { read -r v || true; [ -z "${v:-}" ] || printf '%s' "$v" | cksum; }
}

snapshot() { (cd "$1" && find . -type f -exec cksum {} + | LC_ALL=C sort; find . | LC_ALL=C sort); }
secret_lines() { grep -E 'PASSWORD|SECRET|_KEY|TOKEN' "${1}/.env" 2>/dev/null | LC_ALL=C sort; }
printed_name() { sed -n 's/^Compose project: \([^ ]*\) .*/\1/p' "${1}.log" | tail -n 1; }

# outcome TREE RC REFUSAL-EXIT: accept, refuse, or error.
outcome() {
  if [ "$2" = 0 ]; then echo accept
  elif [ "$2" = "$3" ] && grep -q 'REFUSING\|ERROR' "${1}.log"; then echo refuse
  else echo "error-${2}"
  fi
}

finding() { printf '%s|%s\n' "$1" "$CELL"; }

i3() {
  local tree="$1" before_pw="$2" printed
  printed="$(printed_name "$tree")"
  [ "$(compose_name "$tree")" = "$printed" ] || finding I3-name
  if [ -n "$before_pw" ] && [ "$(compose_password "$tree")" != "$before_pw" ]; then finding I3-password; fi
}

run_cell() {
  CELL="$1"
  local kind dotenv pw name rt env host docker kv dir b h hh base_rc head_rc base_o head_o before pw0 \
    project secrets rerun="" henv
  kind="${CELL%% *}"
  for kv in ${CELL#* }; do
    case "$kv" in
      dotenv=*) dotenv="${kv#*=}" ;; pw=*) pw="${kv#*=}" ;; name=*) name="${kv#*=}" ;;
      rt=*) rt="${kv#*=}" ;; env=*) env="${kv#*=}" ;; host=*) host="${kv#*=}" ;;
      docker=*) docker="${kv#*=}" ;; rerun=*) rerun="${kv#*=}" ;;
    esac
  done
  dir="$(mktemp -d "${WORK}/cell.XXXXXX")"
  b="${dir}/base"; h="${dir}/head"; hh="${dir}/host"
  if [ "$kind" = fresh ]; then
    cp -R "${WORK}/base-src" "$b"; cp -R "${WORK}/head-src" "$h"
    seed_tree "$b" "$dotenv" "$pw" "$name" "$rt" "$host"
    seed_tree "$h" "$dotenv" "$pw" "$name" "$rt" "$host"
    seed_host "$hh" "$host"
    base_rc=0; run_setup "$b" "$hh" "$env" "$docker" || base_rc=$?
    base_o="$(outcome "$b" "$base_rc" 1)"
    before="$(snapshot "$h")"; pw0="$(compose_password "$h")"
    head_rc=0; run_setup "$h" "$hh" "$env" "$docker" || head_rc=$?
    head_o="$(outcome "$h" "$head_rc" 3)"
    case "${base_o}/${head_o}" in
      error*|*/error*) finding "error(base ${base_o}, head ${head_o})" ;;
      refuse/refuse) [ "$(snapshot "$h")" = "$before" ] || finding head-refuses-but-writes ;;
      refuse/accept) finding head-accepts; i3 "$h" "$pw0" ;;
      accept/refuse) finding head-refuses
                     [ "$(snapshot "$h")" = "$before" ] || finding head-refuses-but-writes ;;
      accept/accept)
        project="$env"; [ "$env" != unset ] || project="$(compose_name "$b")"
        [ "$project" = "$(printed_name "$h")" ] || finding "name-differs(${project}->$(printed_name "$h"))"
        i3 "$h" "$pw0" ;;
    esac
  else
    cp -R "${WORK}/base-src" "$b"
    seed_tree "$b" "$dotenv" "$pw" "$name" "$rt" clean
    seed_host "$hh" clean
    base_rc=0; run_setup "$b" "$hh" "$env" up || base_rc=$?
    if [ "$base_rc" != 0 ]; then finding "error(base set-up exit ${base_rc})"; rm -rf "$dir"; return; fi
    project="$(compose_name "$b" "$env")"
    add_project "$hh" "$project" "$b"
    case "$host" in *+metafour) add_project "$hh" metafour ;; esac
    # The upgrade: this head's files over the installed directory.
    (cd "${WORK}/head-src" && tar -cf - .) | (cd "$b" && tar -xf -)
    secrets="$(secret_lines "$b")"; pw0="$(compose_password "$b")"; before="$(snapshot "$b")"
    henv="${rerun:-$env}"
    head_rc=0; run_setup "$b" "$hh" "$henv" "$docker" || head_rc=$?
    if [ "$head_rc" != 0 ]; then
      finding I2-refused
      [ "$(snapshot "$b")" = "$before" ] || finding head-refuses-but-writes
    else
      [ "$(compose_name "$b" "$henv")" = "$project" ] || finding I2-project
      # Changed or removed, not added: base did not end its .env with a newline
      # before appending, so a key it glued onto the line before is set again.
      [ -z "$(LC_ALL=C comm -23 <(printf '%s\n' "$secrets") <(secret_lines "$b"))" ] \
        || finding I2-secret
      i3 "$b" "$pw0"
    fi
  fi
  rm -rf "$dir"
}

if [ "${1:-}" = --cell ]; then
  run_cell "$2"
  exit 0
fi

# ── Main ──────────────────────────────────────────────────────────────────────
REAL_DOCKER="$(command -v docker || true)"
if [ -z "$REAL_DOCKER" ] || ! "$REAL_DOCKER" compose version >/dev/null 2>&1; then
  echo "FAIL: the docker CLI with the compose plugin is required (no daemon needed)" >&2
  exit 2
fi
for tool in git python3 openssl envsubst; do
  command -v "$tool" >/dev/null 2>&1 || { echo "FAIL: ${tool} is required" >&2; exit 2; }
done
unset COMPOSE_PROJECT_NAME COMPOSE_FILE COMPOSE_PROFILES COMPOSE_ENV_FILES TETRIX_DEPLOYMENT_MODE

# Spelled as pwd spells it (no "//" from a TMPDIR ending in "/"): compose labels a
# container with its directory that way.
WORK="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/install-family-vs-base.XXXXXX")" && pwd)"
trap 'rm -rf "$WORK"' EXIT
export WORK REAL_DOCKER
write_stubs "${WORK}/bin"

mkdir -p "${WORK}/base-src" "${WORK}/head-src"
if [ -n "${INSTALL_FAMILY_BASE_TREE:-}" ]; then
  (cd "$INSTALL_FAMILY_BASE_TREE" && tar -cf - .) | (cd "${WORK}/base-src" && tar -xf -) \
    || { echo "FAIL: cannot copy INSTALL_FAMILY_BASE_TREE" >&2; exit 2; }
elif ! git -C "$ROOT" archive "$BASE" 2>/dev/null | (cd "${WORK}/base-src" && tar -xf -) \
    || [ ! -f "${WORK}/base-src/scripts/setup.sh" ]; then
  echo "FAIL: base ${BASE} is not in this clone. Fetch it (git fetch --depth=1 origin ${BASE})," >&2
  echo "  or set INSTALL_FAMILY_BASE_TREE to an extracted copy of it." >&2
  exit 2
fi
# This head as a release ships it: the git-tracked files, as they are in the working tree.
(cd "$ROOT" && git ls-files -z | tar -cf - --null -T -) | (cd "${WORK}/head-src" && tar -xf -)

cells >"${WORK}/cells"
echo "Running $(wc -l <"${WORK}/cells" | tr -d ' ') cells against base ${BASE:0:7}, ${JOBS:-4} at a time"
FAIL=0
# A cell that crashes (a bash error under set -u, say) exits non-zero before it
# reports, and its findings would be missing.
if ! tr '\n' '\0' <"${WORK}/cells" | xargs -0 -n 1 -P "${JOBS:-4}" bash "$SELF" --cell >"${WORK}/findings"; then
  echo "FAIL: a cell exited non-zero, so its findings are missing (its error is above)" >&2
  FAIL=1
fi
while IFS='|' read -r kind cell; do
  [ -n "$kind" ] || continue
  why=""
  while IFS='|' read -r akind aglob areason; do
    [ -n "$akind" ] || continue
    # shellcheck disable=SC2254  # the glob is the point
    if [ "$akind" = "$kind" ]; then case "$cell" in $aglob) why="$areason"; break ;; esac; fi
  done <<<"$ALLOWED"
  if [ -n "$why" ]; then
    printf 'EXPECTED %s: %s\n' "$kind" "$cell"
  else
    printf 'FAIL %s: %s\n' "$kind" "$cell" >&2; FAIL=$((FAIL + 1))
  fi
done < <(LC_ALL=C sort "${WORK}/findings")

# An allowance that matched nothing is stale.
while IFS='|' read -r akind aglob areason; do
  [ -n "$akind" ] || continue
  hit=no
  while IFS='|' read -r kind cell; do
    # shellcheck disable=SC2254
    if [ "$akind" = "$kind" ]; then case "$cell" in $aglob) hit=yes; break ;; esac; fi
  done <"${WORK}/findings"
  if [ "$hit" = no ]; then printf 'FAIL stale allowance: %s|%s\n' "$akind" "$aglob" >&2; FAIL=$((FAIL + 1)); fi
done <<<"$ALLOWED"

total="$(wc -l <"${WORK}/cells" | tr -d ' ')"
if [ "$FAIL" -gt 0 ]; then
  printf '\nFAIL: %d crash(es), unexpected difference(s) or stale allowance(s) over %d cells\n' \
    "$FAIL" "$total" >&2
  exit 1
fi
printf '\nPASS: head against base %s over %d cells, every difference listed\n' "${BASE:0:7}" "$total"
