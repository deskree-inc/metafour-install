#!/usr/bin/env bash
# assert-install-family.sh — a new Compose install is born `metafour`, an installed
# one keeps `tetrix`, and a second directory never drives an installed stack's
# volumes.
#
# The Compose project name is data-bearing: volumes, containers and the network
# carry it, so a stack that changes it starts on empty volumes, and two
# directories that share it drive the same volumes. This drives the real scripts,
# not a model of them:
#
#   A. scripts/install-family.sh, the one decision, through each of its four
#      rules: a name in force (every spelling compose accepts, checked against
#      compose; a fresh bundle's name checked against that project's state on the
#      host, from .env and from the environment), setup.sh's own state in the
#      bundle and the project it ran under (an override's or a COMPOSE_FILE
#      overlay's `name:`, this directory's containers), a clean host, and the
#      refusals. Run with bash, and sourced from zsh;
#   B. setup.sh --no-start on fresh, installed, pre-seeded and named trees, and on
#      trees unpacked by install-release.sh, then the REAL `docker compose config`
#      of each: project, network and volume names, and the updater's own
#      COMPOSE_PROJECT_NAME (what the in-app upgrade's apply runs under). An
#      installed tree that receives the new bundle with no setup.sh run (the
#      in-app upgrade) is read the same way. A fresh directory that names an
#      installed project is refused. Every refusal writes nothing;
#   C. setup.sh's start path, object-store-preflight.sh included, on a `metafour`
#      and a `tetrix` tree: every compose call runs under the recorded project.
#
# A stub `docker` stands in for the engine. It answers `compose config` and
# `compose version` with the real CLI, tags every other compose call with the
# project real compose resolves in that directory, and answers volume, network
# and container listings from a fixture host. Trees are built from git-tracked
# files only. Needs git, the docker CLI with the compose plugin (no daemon),
# python3, openssl, envsubst and zsh.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

PASS=0
FAIL=0
ok()  { printf 'OK: %s\n' "$1"; PASS=$((PASS + 1)); }
bad() { printf 'FAIL: %s\n' "$1" >&2; FAIL=$((FAIL + 1)); }
# same GOT WANT WHAT: one assertion that GOT equals WANT.
same() { if [ "$1" = "$2" ]; then ok "$3"; else bad "$3 (got '$1', want '$2')"; fi; }

REAL_DOCKER="$(command -v docker || true)"
if [ -z "$REAL_DOCKER" ] || ! "$REAL_DOCKER" compose version >/dev/null 2>&1; then
  echo "FAIL: the docker CLI with the compose plugin is required (no daemon needed)" >&2
  exit 2
fi
for tool in git python3 openssl envsubst zsh; do
  command -v "$tool" >/dev/null 2>&1 || { echo "FAIL: ${tool} is required" >&2; exit 2; }
done
unset COMPOSE_PROJECT_NAME COMPOSE_FILE COMPOSE_PROFILES COMPOSE_ENV_FILES TETRIX_DEPLOYMENT_MODE

# Spelled as pwd spells it (no "//" from a TMPDIR ending in "/"): compose labels a
# container with its directory that way.
WORK="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/install-family.XXXXXX")" && pwd)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "${WORK}/bin"

# ── Stubs ─────────────────────────────────────────────────────────────────────
cat >"${WORK}/bin/docker" <<STUB
#!/usr/bin/env bash
REAL_DOCKER="${REAL_DOCKER}"
STUB
cat >>"${WORK}/bin/docker" <<'STUB'
log() { [ -n "${DOCKER_ARGV_LOG:-}" ] && printf '%s\n' "$*" >>"$DOCKER_ARGV_LOG"; return 0; }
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
    cat "${FAKE_HOST}/docker-${f}" 2>/dev/null
    exit 0 ;;
esac
if [ "${1:-}" = compose ]; then
  # An engine-only host: the compose plugin is not installed.
  [ "${FAKE_NO_COMPOSE:-0}" = 1 ] && { echo "docker: 'compose' is not a docker command." >&2; exit 1; }
  [ "${2:-}" = version ] && exec "$REAL_DOCKER" "$@"
  for arg in "$@"; do
    if [ "$arg" = config ]; then
      # A compose that answers without a project name (FAKE_COMPOSE_NO_NAME=1).
      [ "${FAKE_COMPOSE_NO_NAME:-0}" = 1 ] && { echo 'services: {}'; exit 0; }
      exec "$REAL_DOCKER" "$@"
    fi
  done
  # The project this call runs under: real compose resolves it with the call's
  # own global flags (-p, -f, --env-file, --project-directory ...), so a flag a
  # script hardcodes shows up here.
  globals=()
  shift
  while [ $# -gt 0 ]; do
    case "$1" in
      -f|--file|-p|--project-name|--project-directory|--env-file|--profile|--ansi|--progress|--parallel)
        globals+=("$1" "$2"); shift 2 ;;
      -*) globals+=("$1"); shift ;;
      *) break ;;
    esac
  done
  project="$("$REAL_DOCKER" compose "${globals[@]}" config --no-interpolate --format json 2>/dev/null \
    | python3 -c 'import json, sys; print(json.load(sys.stdin)["name"])' 2>/dev/null)"
  log "compose[${project:-unresolved}] ${globals[*]} $*"
  exit 0
fi
log "$*"
exit 0
STUB

# setup.sh fetches the ops verify keyset; answer with a keyset that has `k1`.
cat >"${WORK}/bin/curl" <<'STUB'
#!/usr/bin/env bash
out=""
while [ $# -gt 0 ]; do
  case "$1" in -o) out="$2"; shift 2 ;; *) shift ;; esac
done
[ -n "$out" ] && printf '{"keys":{"k1":"-----BEGIN PUBLIC KEY-----\\nAA==\\n-----END PUBLIC KEY-----\\n"}}' >"$out"
exit 0
STUB
# setup.sh adds the host name to /etc/hosts through sudo; swallow it.
printf '#!/usr/bin/env bash\ncat >/dev/null\nexit 0\n' >"${WORK}/bin/sudo"
chmod +x "${WORK}/bin/docker" "${WORK}/bin/curl" "${WORK}/bin/sudo"

# A bundle tree as a release ships it: the git-tracked files, as they are in the
# working tree, and nothing a local install left behind (.env, runtime/, certs/,
# a docker-compose.override.yml).
new_tree() {
  mkdir -p "$1"
  (cd "$ROOT" && git ls-files -z | tar -cf - --null -T -) | (cd "$1" && tar -xf -)
}

# An empty fixture host: no volumes, networks, containers or host paths.
new_host() {
  mkdir -p "$1"
  : >"${1}/docker-volumes"; : >"${1}/docker-networks"; : >"${1}/docker-containers"; : >"${1}/docker-workdirs"
}
# ran_from HOST DIR PROJECT: HOST holds containers of PROJECT that compose created from DIR.
ran_from() { printf '%s\t%s\n' "$2" "$3" >>"${1}/docker-workdirs"; }

with_host() {
  local host="$1"; shift
  FAKE_HOST="$host" INSTALL_FAMILY_HOST_ROOT="${host}/root" PATH="${WORK}/bin:${PATH}" "$@"
}

# decide HOST TREE: the resolver's answer for TREE on HOST, or `refused` when it
# refuses (exit 3, nothing on stdout). Extra environment goes before the call.
decide() {
  local out rc=0
  out="$(with_host "$1" bash "${2}/scripts/install-family.sh" 2>/dev/null)" || rc=$?
  case "$rc" in
    0) printf '%s\n' "$out" ;;
    3) if [ -z "$out" ]; then echo refused; else echo "refused-but-printed:${out}"; fi ;;
    *) echo "exit-${rc}" ;;
  esac
}

# The same decision, the resolver sourced into zsh: "<name> <keep|record>",
# or `refused`.
decide_zsh() {
  local out rc=0
  # shellcheck disable=SC2016  # expanded by zsh
  out="$(with_host "$1" zsh -fc '. "$1/scripts/install-family.sh"; install_family_project "$1"' \
    zsh "$2" 2>/dev/null)" || rc=$?
  case "$rc" in
    0) printf '%s\n' "$out" ;;
    3) echo refused ;;
    *) echo "exit-${rc}" ;;
  esac
}

# The project name real compose gives TREE, with nothing from the caller's
# environment. --no-interpolate: a .env without the example's keys cannot be
# decoded in full, and the name does not need it.
compose_name() {
  (cd "$1" && env -u COMPOSE_PROJECT_NAME "$REAL_DOCKER" compose config --no-interpolate \
     --format json 2>/dev/null) | python3 -c 'import json, sys; print(json.load(sys.stdin)["name"])' 2>/dev/null
}

# compose_facts TREE -> name, network, volume names and the updater's project
compose_facts() {
  (cd "$1" && env -u COMPOSE_PROJECT_NAME "$REAL_DOCKER" compose --profile updater config \
     --format json 2>/dev/null) | python3 -c '
import json, sys
d = json.load(sys.stdin)
print("name=" + d["name"])
print("network=" + d["networks"]["default"]["name"])
for k in ("postgres-data", "neo4j-data", "meilisearch-data", "seaweedfs-data", "vault-data"):
    print("volume=" + d["volumes"][k]["name"])
print("updater=" + d["services"]["updater"]["environment"]["COMPOSE_PROJECT_NAME"])'
}

# Every name compose would give this stack carries the expected project.
expect_compose() {
  local tree="$1" want="$2" label="$3" facts expected
  facts="$(compose_facts "$tree")" || { bad "${label}: docker compose config failed"; return; }
  expected="name=${want}
network=${want}_default
volume=${want}_postgres-data
volume=${want}_neo4j-data
volume=${want}_meilisearch-data
volume=${want}_seaweedfs-data
volume=${want}_vault-data
updater=${want}"
  if [ "$facts" = "$expected" ]; then
    ok "${label}: compose names the project, network, volumes and updater ${want}"
  else
    bad "${label}: compose resolved $(printf '%s' "$facts" | tr '\n' ' ') (want ${want})"
  fi
}

# How many lines of TREE's .env assign the project name, in any spelling.
name_lines() { grep -c 'COMPOSE_PROJECT_NAME' "${1}/.env" 2>/dev/null || true; }

run_setup() {
  local host="$1" tree="$2"
  (cd "$tree" && OPENAI_API_KEY=sk-assert-install-family with_host "$host" \
     bash scripts/setup.sh --no-start </dev/null >"${tree}.setup.log" 2>&1)
}

# What setup.sh writes into TREE: .env, runtime/ and certs/, with contents.
written() { (cd "$1" && find .env runtime certs -type f -exec cksum {} + 2>/dev/null; find .env runtime certs 2>/dev/null) | LC_ALL=C sort; }

# A refused setup.sh exits non-zero, leaves .env, runtime/ and certs/ as they
# were (absent, or the operator's own), and refuses again.
expect_refusal() {
  local host="$1" tree="$2" label="$3" before run
  before="$(written "$tree")"
  for run in first second; do
    if run_setup "$host" "$tree"; then
      bad "${label}: setup.sh ran (${run} run), want a refusal"; return
    fi
  done
  if [ "$(written "$tree")" = "$before" ]; then
    ok "${label}: setup.sh refuses, twice, and writes nothing"
  else
    bad "${label}: setup.sh refused but changed: $(diff <(printf '%s\n' "$before") <(written "$tree") | tr '\n' ' ')"
  fi
}

printf '\n── A. install-family.sh, the one decision ──\n'
T="${WORK}/a/tree"; H="${WORK}/a/host"
# shellcheck disable=SC2034  # read by the evaluated case setups below
SECRET='POSTGRES_PASSWORD=generated-by-setup'

# case_ WANT LABEL SETUP: a fresh tree on an empty host, then SETUP (evaluated:
# its expansions are deliberately single-quoted), then the decision.
case_() {
  local want="$1" label="$2" setup="$3"
  rm -rf "$H" "$T"; new_tree "$T"; new_host "$H"
  eval "$setup"
  same "$(decide "$H" "$T")" "$want" "$label"
}
# shellcheck disable=SC2016
{
  # Rule 3: a fresh bundle on a host with nothing of either project.
  case_ metafour "an empty host and no .env: metafour" ':'
  case_ metafour "a .env copied from .env.example with LICENSE_TOKEN set (the licensed guide) is not an install" \
    'cp "${T}/.env.example" "${T}/.env"; echo LICENSE_TOKEN=lic-test >>"${T}/.env"'
  case_ metafour "a one-line .env holding LICENSE_TOKEN is not an install" \
    'printf "LICENSE_TOKEN=lic-test" >"${T}/.env"'
  case_ metafour "near-miss projects (tetrix-collectors, metafour-dev) are not an install" \
    'printf "tetrix-collectors_default\nmetafour-dev_default\n" >"${H}/docker-networks"
     printf "metafour-dev_postgres-data\ntetrix-collectors_cache\n" >"${H}/docker-volumes"
     printf "tetrix-collectors\nmetafour-dev\n" >"${H}/docker-containers"'
  # Only the volumes this bundle declares count: tetrix_dev_cache belongs to a
  # project named tetrix_dev, not to tetrix.
  case_ metafour "another project's tetrix_dev_cache volume is not a tetrix install" \
    'echo tetrix_dev_cache >"${H}/docker-volumes"'
  case_ metafour "an earlier install under a name of its own (tetrix2) does not collide" \
    'printf "tetrix2_postgres-data\n" >"${H}/docker-volumes"; echo tetrix2 >"${H}/docker-containers"'

  # Rule 2: setup.sh has run in this bundle.
  case_ tetrix "a .env with a generated POSTGRES_PASSWORD keeps tetrix" 'echo "$SECRET" >"${T}/.env"'
  case_ tetrix "a quoted POSTGRES_PASSWORD keeps tetrix" 'echo "POSTGRES_PASSWORD=\"x y\"" >"${T}/.env"'
  # Both readers must see the password: compose, and setup.sh's anchored
  # `POSTGRES_PASSWORD=`, which would otherwise add one of its own.
  for spelling in 'export POSTGRES_PASSWORD=x' ' POSTGRES_PASSWORD=x' 'POSTGRES_PASSWORD = x'; do
    case_ refused "'${spelling}' beside tetrix state is not an install: refused" \
      'echo "$spelling" >"${T}/.env"; echo tetrix_postgres-data >"${H}/docker-volumes"'
    case_ metafour "'${spelling}' on a clean host is not an install: metafour" 'echo "$spelling" >"${T}/.env"'
  done
  case_ tetrix "a generated POSTGRES_PASSWORD with runtime/ and certs/ keeps tetrix beside tetrix state" \
    'echo "$SECRET" >"${T}/.env"; mkdir "${T}/runtime" "${T}/certs"; echo tetrix_postgres-data >"${H}/docker-volumes"'
  # runtime/ and certs/ are not evidence: setup.sh writes them after the
  # password, and certs/ may be the operator's own TLS.
  case_ metafour "an empty runtime/ on a clean host is not an install: metafour" 'mkdir "${T}/runtime"'
  case_ metafour "the operator's own certs/ on a clean host are not an install: metafour" \
    'mkdir "${T}/certs"; : >"${T}/certs/cert.pem"; : >"${T}/certs/key.pem"'
  case_ tetrix "an installed bundle keeps tetrix while Docker is down" \
    'echo "$SECRET" >"${T}/.env"; export FAKE_DOCKER_DOWN=1'
  unset FAKE_DOCKER_DOWN
  case_ tetrix "an installed bundle keeps tetrix beside a metafour install" \
    'echo "$SECRET" >"${T}/.env"; echo metafour_postgres-data >"${H}/docker-volumes"'
  case_ tetrix "an installed bundle keeps tetrix on a host holding both projects" \
    'echo "$SECRET" >"${T}/.env"; printf "metafour_postgres-data\ntetrix_postgres-data\n" >"${H}/docker-volumes"'
  # The project it ran under before the record: the bundle's own tetrix, unless an
  # override file or a COMPOSE_FILE overlay set `name:`, which compose then used.
  case_ legacy "an installed bundle whose override file sets name: legacy records legacy" \
    'echo "$SECRET" >"${T}/.env"; printf "name: legacy\n" >"${T}/docker-compose.override.yml"'
  case_ legacy "an installed bundle whose COMPOSE_FILE overlay sets name: legacy records legacy" \
    'printf "%s\nCOMPOSE_FILE=docker-compose.yml:extra.yml\n" "$SECRET" >"${T}/.env"
     printf "name: legacy\n" >"${T}/extra.yml"'
  # Every release before the record named the bundle tetrix, whatever default a
  # later bundle file names.
  case_ tetrix "an installed bundle records tetrix when its own compose file names another default" \
    'echo "$SECRET" >"${T}/.env"; sed -i.orig "s/^name: tetrix$/name: metafour/" "${T}/docker-compose.yml"'
  case_ legacy "an override's name: legacy still wins over that other default" \
    'echo "$SECRET" >"${T}/.env"; sed -i.orig "s/^name: tetrix$/name: metafour/" "${T}/docker-compose.yml"
     printf "name: legacy\n" >"${T}/docker-compose.override.yml"'
  case_ refused "an installed bundle whose compose files compose cannot read is refused, never read as tetrix" \
    'echo "$SECRET" >"${T}/.env"; printf "services: [\n" >"${T}/docker-compose.override.yml"'
  # The containers compose created from this directory say which project it ran
  # under: an exported name that is no longer set, say.
  case_ refused "an installed bundle whose containers run under tetrix2 only is refused, not recorded tetrix" \
    'echo "$SECRET" >"${T}/.env"; ran_from "$H" "$T" tetrix2
     printf "tetrix\ntetrix2\n" >"${H}/docker-containers"'
  case_ tetrix "an installed bundle whose containers run under tetrix records tetrix" \
    'echo "$SECRET" >"${T}/.env"; ran_from "$H" "$T" tetrix; ran_from "$H" "$T" tetrix2'
  case_ tetrix "containers of another directory under tetrix2 say nothing about this one" \
    'echo "$SECRET" >"${T}/.env"; ran_from "$H" /srv/other tetrix2'
  case_ tetrix "with Docker down no container can say: an installed bundle records tetrix, as before" \
    'echo "$SECRET" >"${T}/.env"; ran_from "$H" "$T" tetrix2; export FAKE_DOCKER_DOWN=1'
  unset FAKE_DOCKER_DOWN

  # Rule 4: a fresh bundle beside another install, or Docker not answering.
  case_ refused "Docker not answering on a fresh bundle is refused, never guessed" 'export FAKE_DOCKER_DOWN=1'
  unset FAKE_DOCKER_DOWN
  case_ refused "Docker not answering with only a pre-seeded .env is refused" \
    'cp "${T}/.env.example" "${T}/.env"; export FAKE_DOCKER_DOWN=1'
  unset FAKE_DOCKER_DOWN
  case_ refused "no compose plugin (an engine-only host) is refused, never read as no name" \
    'printf "POSTGRES_PASSWORD=x\nCOMPOSE_PROJECT_NAME=acme\n" >"${T}/.env"; export FAKE_NO_COMPOSE=1'
  unset FAKE_NO_COMPOSE
  case_ refused "a fresh bundle beside an unlabelled tetrix_postgres-data volume is refused" \
    'echo tetrix_postgres-data >"${H}/docker-volumes"'
  case_ refused "a fresh bundle beside tetrix_extra, declared by its own override file, is refused" \
    'printf "volumes:\n  extra:\n" >"${T}/docker-compose.override.yml"; echo tetrix_extra >"${H}/docker-volumes"'
  # A volume an override pins by name is mounted whatever the project.
  case_ refused "an override pinning postgres-data to tetrix_postgres-data, beside only that volume, is refused" \
    'printf "volumes:\n  postgres-data:\n    name: tetrix_postgres-data\n" >"${T}/docker-compose.override.yml"
     echo tetrix_postgres-data >"${H}/docker-volumes"'
  case_ refused "the same pin is refused when .env names another project (metafour2)" \
    'printf "volumes:\n  postgres-data:\n    name: tetrix_postgres-data\n" >"${T}/docker-compose.override.yml"
     echo tetrix_postgres-data >"${H}/docker-volumes"; echo COMPOSE_PROJECT_NAME=metafour2 >"${T}/.env"'
  case_ metafour "an external volume of the operator's own (no install prefix), present on the host, is a new install" \
    'printf "volumes:\n  shared-certs:\n    external: true\n    name: site-shared-certs\n" >"${T}/docker-compose.override.yml"
     echo site-shared-certs >"${H}/docker-volumes"'
  case_ refused "when compose cannot list the bundle's volumes, every tetrix_ volume counts" \
    'printf "services: [\n" >"${T}/docker-compose.override.yml"; echo tetrix_dev_cache >"${H}/docker-volumes"'
  case_ refused "a fresh bundle beside the tetrix_default network is refused" \
    'echo tetrix_default >"${H}/docker-networks"'
  case_ refused "a fresh bundle beside a container of project tetrix is refused" \
    'echo tetrix >"${H}/docker-containers"'
  case_ refused "a fresh bundle beside another /opt/tetrix is refused" 'mkdir -p "${H}/root/opt/tetrix"'
  case_ refused "a fresh bundle beside a metafour install is refused too" \
    'echo metafour_postgres-data >"${H}/docker-volumes"'
  case_ refused "a fresh bundle on a host holding both projects is refused" \
    'printf "metafour_postgres-data\ntetrix_postgres-data\n" >"${H}/docker-volumes"'
  case_ refused "a pre-seeded .env beside a tetrix install is still a fresh bundle: refused" \
    'cp "${T}/.env.example" "${T}/.env"; echo tetrix_postgres-data >"${H}/docker-volumes"'
  case_ refused "an empty runtime/ beside tetrix state is refused" \
    'mkdir "${T}/runtime"; echo tetrix_postgres-data >"${H}/docker-volumes"; echo tetrix_default >"${H}/docker-networks"'
  case_ refused "the operator's own certs/ beside tetrix state are refused" \
    'mkdir "${T}/certs"; : >"${T}/certs/cert.pem"; : >"${T}/certs/key.pem"; echo tetrix_postgres-data >"${H}/docker-volumes"'
  case_ refused "a .env naming tetrix plus certs/ beside tetrix state is refused" \
    'echo COMPOSE_PROJECT_NAME=tetrix >"${T}/.env"; mkdir "${T}/certs"; echo tetrix_postgres-data >"${H}/docker-volumes"'
  case_ refused "a .env compose cannot read is refused" 'printf "COMPOSE_PROJECT_NAME=\"acme\n" >"${T}/.env"'
  # A compose that prints no `name:` line is not "no name set": an installed
  # .env naming acme must not be read as unnamed and rewritten.
  case_ refused "compose answering without a project name is refused, never read as unnamed" \
    'printf "POSTGRES_PASSWORD=x\nCOMPOSE_PROJECT_NAME=acme\n" >"${T}/.env"; export FAKE_COMPOSE_NO_NAME=1'
  unset FAKE_COMPOSE_NO_NAME
}

# The refusal beside another install lists what it found and names the file
# that holds the only copy of the Vault unseal key, which a move must carry.
rm -rf "$H" "$T"; new_tree "$T"; new_host "$H"
printf 'tetrix_postgres-data\n' >"${H}/docker-volumes"; echo tetrix_default >"${H}/docker-networks"
err="$(with_host "$H" bash "${T}/scripts/install-family.sh" 2>&1 >/dev/null)"
case "$err" in
  *"tetrix: volume tetrix_postgres-data"*"tetrix: network tetrix_default"*"copy its .env and runtime/"*"runtime/vault.env"*)
    ok "the refusal lists the volume and network it found and says to move runtime/ with .env" ;;
  *) bad "the refusal does not list the state or the runtime/ move (got: ${err})" ;;
esac

# An engine-only host is told the compose plugin is missing, not that its .env
# cannot be parsed.
printf 'LICENSE_TOKEN=lic-test\n' >"${T}/.env"
err="$(FAKE_NO_COMPOSE=1 with_host "$H" bash "${T}/scripts/install-family.sh" 2>&1 >/dev/null)"
case "$err" in
  *"'docker compose' is not available"*"apt-get install docker-compose-v2"*"apt-get install docker-compose-plugin"*)
    ok "no compose plugin: the refusal says how to install it" ;;
  *) bad "no compose plugin: the refusal does not say so (got: ${err})" ;;
esac

# The refusal for an unreadable .env names the line but never prints its value,
# which may be a secret.
rm -rf "$H" "$T"; new_tree "$T"; new_host "$H"
printf 'LICENSE_TOKEN="lic-secret-canary\n' >"${T}/.env"
err="$(with_host "$H" bash "${T}/scripts/install-family.sh" 2>&1 >/dev/null)"
case "$err" in
  *lic-secret-canary*) bad "the unreadable-.env refusal printed the value" ;;
  *"line "[0-9]*) ok "the unreadable-.env refusal names the line and withholds the value" ;;
  *) bad "the unreadable-.env refusal does not name the line (got: ${err})" ;;
esac
# shellcheck disable=SC2016  # a literal, broken ${...} is the point
printf 'POSTGRES_PASSWORD=Ab1${lic-secret-canary\n' >"${T}/.env"
err="$(with_host "$H" bash "${T}/scripts/install-family.sh" 2>&1 >/dev/null)"
case "$err" in
  *lic-secret-canary*) bad "a broken \${...} in .env: the refusal printed the value" ;;
  *"cannot parse .env"*) ok "a broken \${...} in .env is refused without printing the value" ;;
  *) bad "a broken \${...} in .env was not refused as unparsable (got: ${err})" ;;
esac

# The bundle's own directory is not an earlier install: a fresh bundle unpacked
# into /opt/tetrix (download.sh's usage) is still born metafour.
rm -rf "$H"; new_host "$H"; O="${H}/root/opt/tetrix"; mkdir -p "${H}/root/opt"; new_tree "$O"
same "$(decide "$H" "$O")" metafour "a fresh bundle in /opt/tetrix is new"
mkdir "${O}/runtime"
same "$(decide "$H" "$O")" metafour "the same bundle with only its own runtime/ is still new"
echo "$SECRET" >"${O}/.env"
same "$(decide "$H" "$O")" tetrix "the same bundle with its own generated POSTGRES_PASSWORD keeps tetrix"

# Rule 2 beside containers of this directory under another project: refused, and
# the message names that project and says to record it in .env. Compose stamps
# the path the directory was reached by, so a symlinked path and the resolved one
# both count.
rm -rf "$H" "$T"; new_tree "$T"; new_host "$H"; ln -sfn "${WORK}/a" "${WORK}/a-link"
echo "$SECRET" >"${T}/.env"
ran_from "$H" "$(cd "$T" && pwd -P)" tetrix2
same "$(decide "$H" "${WORK}/a-link/tree")" refused \
  "a bundle reached through a symlink, its containers stamped with the resolved path, is refused"
: >"${H}/docker-workdirs"; ran_from "$H" "${WORK}/a-link/tree" tetrix2
same "$(decide "$H" "${WORK}/a-link/tree")" refused \
  "a bundle reached through a symlink, its containers stamped with that path, is refused"
: >"${H}/docker-workdirs"; ran_from "$H" "$T" tetrix2
err="$(with_host "$H" bash "${T}/scripts/install-family.sh" 2>&1 >/dev/null)"
case "$err" in
  *generated-by-setup*) bad "the rule-2 refusal printed a .env value (got: ${err})" ;;
  *"belong to"*"tetrix2"*"Set COMPOSE_PROJECT_NAME in .env"*)
    ok "the rule-2 refusal names the project this directory's containers run under and says to record it" ;;
  *) bad "the rule-2 refusal does not name this directory's project (got: ${err})" ;;
esac
cp "${T}/.env.example" "${T}/.env"; echo "$SECRET" >>"${T}/.env"
expect_refusal "$H" "$T" "an installed directory whose containers run under tetrix2, re-run without the name"

# Rule 1: a name in force wins over any evidence, in every spelling compose
# accepts, and the last assignment is the one in force. Each case is checked
# against real compose too, so the resolver and compose cannot disagree.
in_force() {
  local want="$1" label="$2" body="$3" got
  rm -rf "$H" "$T"; new_tree "$T"; new_host "$H"
  printf 'metafour_postgres-data\ntetrix_postgres-data\n' >"${H}/docker-volumes"
  printf '%b' "$body" >"${T}/.env"
  got="$(decide "$H" "$T")"
  same "${got}/$(compose_name "$T")" "${want}/${want}" "${label}: the resolver and compose both say ${want}"
}
in_force acme "COMPOSE_PROJECT_NAME=acme" 'X=1\nCOMPOSE_PROJECT_NAME=acme\n'
in_force acme "export COMPOSE_PROJECT_NAME=acme" 'export COMPOSE_PROJECT_NAME=acme\n'
in_force acme "a leading blank" ' COMPOSE_PROJECT_NAME=acme\n'
in_force acme "blanks around =" 'COMPOSE_PROJECT_NAME = acme\n'
in_force acme "a colon" 'COMPOSE_PROJECT_NAME: acme\n'
in_force acme "a quoted value with a comment" 'COMPOSE_PROJECT_NAME="acme" # ours\n'
in_force acme "a duplicate key, the last one" 'COMPOSE_PROJECT_NAME=tetrix\nexport COMPOSE_PROJECT_NAME=acme\n'
in_force metafour "the recorded metafour install, re-run" 'POSTGRES_PASSWORD=x\nCOMPOSE_PROJECT_NAME=metafour\n'
in_force tetrix2 "a second install named as the old refusal advised" 'POSTGRES_PASSWORD=x\nCOMPOSE_PROJECT_NAME=tetrix2\n'
# An empty last assignment names nothing, for compose as here: a fresh bundle on
# an empty host is then new.
rm -rf "$H" "$T"; new_tree "$T"; new_host "$H"
printf 'COMPOSE_PROJECT_NAME=acme\nCOMPOSE_PROJECT_NAME=\n' >"${T}/.env"
same "$(decide "$H" "$T")/$(compose_name "$T")" metafour/tetrix \
  "an empty last assignment names nothing (compose falls back to the file's tetrix; the resolver decides)"
printf 'COMPOSE_PROJECT_NAME=acme\n' >"${T}/.env"
same "$(COMPOSE_PROJECT_NAME=acme decide "$H" "$T")" acme \
  "the environment and .env naming the same project: that project"
echo tetrix_postgres-data >"${H}/docker-volumes"; rm "${T}/.env"
same "$(COMPOSE_PROJECT_NAME=metafour2 decide "$H" "$T")" metafour2 \
  "an explicit COMPOSE_PROJECT_NAME lifts the refusal beside another install"
# The environment and .env naming two projects: setup.sh would run under one and
# a later plain `docker compose` under the other. Refused for every bundle, fresh
# or installed, on any host, Docker down included.
new_host "$H"
printf 'COMPOSE_PROJECT_NAME=metafour2\n' >"${T}/.env"
same "$(COMPOSE_PROJECT_NAME=metafour3 decide "$H" "$T")" refused \
  "a fresh bundle with metafour3 exported and metafour2 in .env on a clean host is refused"
printf 'POSTGRES_PASSWORD=pw-secret-canary\nCOMPOSE_PROJECT_NAME=metafour2\n' >"${T}/.env"
same "$(COMPOSE_PROJECT_NAME=tetrix decide "$H" "$T")" refused \
  "an installed metafour2 bundle with tetrix exported is refused"
same "$(COMPOSE_PROJECT_NAME=tetrix FAKE_DOCKER_DOWN=1 decide "$H" "$T")" refused \
  "an installed metafour2 bundle with tetrix exported is refused while Docker is down"
# Neither name is advised blindly: one of them may be another install's. The
# refusal lists the projects whose containers compose created from this
# directory, and says to set .env to the one it runs.
ran_from "$H" "$T" metafour2; ran_from "$H" /srv/other tetrix
err="$(COMPOSE_PROJECT_NAME=tetrix with_host "$H" bash "${T}/scripts/install-family.sh" 2>&1 >/dev/null)"
case "$err" in
  *pw-secret-canary*) bad "the env/.env refusal printed a .env value (got: ${err})" ;;
  *"to use '"*) bad "the env/.env refusal advises one of the names blindly (got: ${err})" ;;
  *"is 'tetrix' in your environment and 'metafour2' in"*"from this directory belong to: metafour2"*"Set COMPOSE_PROJECT_NAME in .env"*)
    ok "the env/.env refusal names both projects, lists this directory's own, and says to set it in .env" ;;
  *) bad "the env/.env refusal does not list this directory's project and the way out (got: ${err})" ;;
esac
: >"${H}/docker-workdirs"
err="$(COMPOSE_PROJECT_NAME=tetrix with_host "$H" bash "${T}/scripts/install-family.sh" 2>&1 >/dev/null)"
case "$err" in
  *"to use '"*) bad "the env/.env refusal with no container advises a name blindly (got: ${err})" ;;
  *"No container"*"Set COMPOSE_PROJECT_NAME in .env"*)
    ok "the env/.env refusal with no container of this directory says so and how to find the project" ;;
  *) bad "the env/.env refusal with no container does not say so (got: ${err})" ;;
esac

# Rule 1 on a bundle setup.sh never ran in: the name in force is checked against
# the host, for THAT project only. Each case runs with the name in .env and in
# the environment.
# named VIA NAME WANT LABEL SETUP: a fresh tree on an empty host, then SETUP
# (evaluated), then the decision with NAME in force through VIA (dotenv or env).
named() {
  local via="$1" name="$2" want="$3" label="$4" setup="$5" got
  rm -rf "$H" "$T"; new_tree "$T"; new_host "$H"
  eval "$setup"
  if [ "$via" = env ]; then
    got="$(COMPOSE_PROJECT_NAME="$name" decide "$H" "$T")"
  else
    printf 'COMPOSE_PROJECT_NAME=%s\n' "$name" >>"${T}/.env"
    got="$(decide "$H" "$T")"
  fi
  same "$got" "$want" "${label} (the name in ${via})"
}
# shellcheck disable=SC2016
{
  for via in dotenv env; do
    for p in tetrix metafour metafour2; do
      named "$via" "$p" refused "a fresh bundle naming ${p} beside a ${p}_* volume is refused" \
        'echo "${p}_postgres-data" >"${H}/docker-volumes"'
      named "$via" "$p" refused "a fresh bundle naming ${p} beside only the ${p}_default network is refused" \
        'echo "${p}_default" >"${H}/docker-networks"'
      named "$via" "$p" refused "a fresh bundle naming ${p} beside only containers of project ${p} is refused" \
        'echo "$p" >"${H}/docker-containers"'
    done
    # A pin with the named project's own prefix, not tetrix_ or metafour_.
    named "$via" acme refused \
      "a fresh bundle naming acme whose override pins acme_postgres-data, beside only that volume, is refused" \
      'printf "volumes:\n  postgres-data:\n    name: acme_postgres-data\n" >"${T}/docker-compose.override.yml"
       echo acme_postgres-data >"${H}/docker-volumes"'
    named "$via" metafour2 metafour2 \
      "a fresh bundle naming metafour2 beside every kind of state of OTHER projects is accepted" \
      'printf "tetrix_postgres-data\nmetafour_postgres-data\nmetafour20_postgres-data\n" >"${H}/docker-volumes"
       printf "tetrix_default\nmetafour_default\nmetafour2-dev_default\n" >"${H}/docker-networks"
       printf "tetrix\nmetafour\nmetafour2-dev\n" >"${H}/docker-containers"
       mkdir -p "${H}/root/opt/tetrix" "${H}/root/opt/metafour"'
    named "$via" metafour2 metafour2 \
      "a bundle setup.sh ran in keeps its name beside its own state, with no host check" \
      'echo "$SECRET" >"${T}/.env"; echo metafour2_postgres-data >"${H}/docker-volumes"
       echo metafour2_default >"${H}/docker-networks"; echo metafour2 >"${H}/docker-containers"'
    named "$via" acme acme "an unrelated /opt/acme directory does not refuse a fresh bundle naming acme" \
      'mkdir -p "${H}/root/opt/acme"'
    named "$via" metafour2 refused "a fresh bundle naming a project is refused while Docker is down" \
      'export FAKE_DOCKER_DOWN=1'
    unset FAKE_DOCKER_DOWN
  done
  named dotenv metafour2 metafour2 "a bundle with a generated POSTGRES_PASSWORD keeps its name while Docker is down" \
    'echo "$SECRET" >"${T}/.env"; export FAKE_DOCKER_DOWN=1'
  unset FAKE_DOCKER_DOWN
  named dotenv metafour2 refused "a bundle with only runtime/ and certs/ is refused while Docker is down" \
    'mkdir "${T}/runtime" "${T}/certs"; export FAKE_DOCKER_DOWN=1'
  unset FAKE_DOCKER_DOWN
  named env MyProj refused "an invalid name is refused, never recorded" ':'
}

# The rule-1 refusal names the project and where the name came from, lists that
# project's state only, and suggests a name the host does not hold.
rm -rf "$H" "$T"; new_tree "$T"; new_host "$H"
printf 'metafour2_postgres-data\nmetafour3_postgres-data\ntetrix_postgres-data\n' >"${H}/docker-volumes"
printf 'COMPOSE_PROJECT_NAME=metafour2\n' >"${T}/.env"
err="$(with_host "$H" bash "${T}/scripts/install-family.sh" 2>&1 >/dev/null)"
case "$err" in
  *"tetrix: volume"*) bad "the named refusal lists another project's state (got: ${err})" ;;
  *".env names"*"project 'metafour2'"*"metafour2: volume metafour2_postgres-data"*"copy its .env and runtime/"*"COMPOSE_PROJECT_NAME=metafour4"*)
    ok "the named refusal names the project, lists its state only, and suggests a free name" ;;
  *) bad "the named refusal is missing the project, its state or a free name (got: ${err})" ;;
esac
rm "${T}/.env"
err="$(COMPOSE_PROJECT_NAME=metafour2 with_host "$H" bash "${T}/scripts/install-family.sh" 2>&1 >/dev/null)"
case "$err" in
  *"the environment names"*"set in your environment"*"export COMPOSE_PROJECT_NAME=metafour4"*)
    ok "a name from the environment: the refusal says to change it there, not in .env" ;;
  *) bad "a name from the environment: the refusal does not say to change it there (got: ${err})" ;;
esac

# An invalid name in .env is reported as such, without compose's text or the value.
printf 'COMPOSE_PROJECT_NAME=MyProj\n' >"${T}/.env"
err="$(with_host "$H" bash "${T}/scripts/install-family.sh" 2>&1 >/dev/null)"
case "$err" in
  *MyProj*) bad "the invalid-name refusal printed the value (got: ${err})" ;;
  *"not a valid Compose project name"*) ok "an invalid name in .env is reported as one, without the value" ;;
  *) bad "an invalid name in .env is not reported as one (got: ${err})" ;;
esac

# Sourced from zsh, where a careless local name (path, status) breaks the shell.
rm -rf "$H" "$T"; new_tree "$T"; new_host "$H"
same "$(decide_zsh "$H" "$T")" "metafour record" "sourced from zsh: a fresh bundle on an empty host"
echo tetrix_dev_cache >"${H}/docker-volumes"
same "$(decide_zsh "$H" "$T")" "metafour record" "sourced from zsh: another project's tetrix_dev_cache is not a tetrix install"
echo tetrix_postgres-data >"${H}/docker-volumes"
same "$(decide_zsh "$H" "$T")" refused "sourced from zsh: a fresh bundle beside tetrix volumes is refused"
echo "$SECRET" >"${T}/.env"
same "$(decide_zsh "$H" "$T")" "tetrix record" "sourced from zsh: an installed bundle keeps tetrix"
printf 'name: legacy\n' >"${T}/docker-compose.override.yml"
same "$(decide_zsh "$H" "$T")" "legacy record" \
  "sourced from zsh: an installed bundle whose override sets name: legacy records legacy"
ran_from "$H" "$T" tetrix2
same "$(decide_zsh "$H" "$T")" refused \
  "sourced from zsh: an installed bundle whose containers run under tetrix2 only is refused"
rm "${T}/docker-compose.override.yml"; : >"${H}/docker-workdirs"
rm -rf "$H" "$T"; new_tree "$T"; new_host "$H"
echo metafour2_postgres-data >"${H}/docker-volumes"; echo COMPOSE_PROJECT_NAME=metafour2 >"${T}/.env"
same "$(decide_zsh "$H" "$T")" refused "sourced from zsh: a fresh bundle naming a project the host holds is refused"
echo tetrix_postgres-data >"${H}/docker-volumes"
same "$(decide_zsh "$H" "$T")" "metafour2 keep" "sourced from zsh: a fresh bundle naming a project the host does not hold"
rm "${T}/.env"
same "$(COMPOSE_PROJECT_NAME=metafour2 decide_zsh "$H" "$T")" "metafour2 record" \
  "sourced from zsh: an exported name the host does not hold is recorded"
same "$(COMPOSE_PROJECT_NAME=MyProj decide_zsh "$H" "$T")" refused "sourced from zsh: an invalid exported name is refused"
same "$(COMPOSE_PROJECT_NAME=tetrix decide_zsh "$H" "$T")" refused \
  "sourced from zsh: an exported name the host holds is refused"
printf 'POSTGRES_PASSWORD=x\nCOMPOSE_PROJECT_NAME=metafour2\n' >"${T}/.env"
same "$(COMPOSE_PROJECT_NAME=metafour3 decide_zsh "$H" "$T")" refused \
  "sourced from zsh: the environment and .env naming two projects is refused"
ran_from "$H" "$T" metafour2; ran_from "$H" "$T" acme
# shellcheck disable=SC2016  # expanded by zsh
err="$(COMPOSE_PROJECT_NAME=metafour3 with_host "$H" zsh -fc '. "$1/scripts/install-family.sh"; install_family_project "$1"' \
  zsh "$T" 2>&1 >/dev/null)"
case "$err" in
  *"from this directory belong to: acme, metafour2"*"Set COMPOSE_PROJECT_NAME in .env"*)
    ok "sourced from zsh: the env/.env refusal lists this directory's projects" ;;
  *) bad "sourced from zsh: the env/.env refusal does not list this directory's projects (got: ${err})" ;;
esac

printf '\n── B. setup.sh, then real compose ──\n'
# B1: a fresh tree on an empty host.
B1="${WORK}/b1/tree"; HB1="${WORK}/b1/host"; new_tree "$B1"; new_host "$HB1"
if run_setup "$HB1" "$B1"; then
  expect_compose "$B1" metafour "fresh host after setup.sh"
else
  bad "setup.sh failed on a fresh tree: $(tail -3 "${B1}.setup.log" | tr '\n' ' ')"
fi

# B2: an installed tree from before the record (its .env has no project name),
# first given the new bundle with no setup.sh run (the in-app upgrade), then
# setup.sh re-run (the manual upgrade).
B2="${WORK}/b2/tree"; HB2="${WORK}/b2/host"; new_tree "$B2"; new_host "$HB2"
cp "${B2}/.env.example" "${B2}/.env"
printf 'POSTGRES_PASSWORD=pre-existing\n' >>"${B2}/.env"
mkdir -p "${B2}/runtime" "${B2}/certs"
printf 'tetrix_postgres-data\ntetrix_vault-data\n' >"${HB2}/docker-volumes"
echo tetrix_default >"${HB2}/docker-networks"
expect_compose "$B2" tetrix "installed tree, new bundle, no setup.sh (in-app upgrade)"
if run_setup "$HB2" "$B2"; then
  same "$(sed -n 's/^POSTGRES_PASSWORD=//p' "${B2}/.env" | tail -1)" pre-existing \
    "installed tree: setup.sh kept the existing .env values"
  expect_compose "$B2" tetrix "installed tree after setup.sh"
else
  bad "setup.sh failed on an installed tree: $(tail -3 "${B2}.setup.log" | tr '\n' ' ')"
fi

# B2n: installed trees whose override file, or a COMPOSE_FILE overlay, named the
# project before the record. setup.sh records that name, not the file's tetrix.
named_by_file() {
  local how="$1" tree host
  tree="${WORK}/b2-${how}/tree"; host="${tree%/tree}/host"
  new_tree "$tree"; new_host "$host"
  cp "${tree}/.env.example" "${tree}/.env"
  printf 'POSTGRES_PASSWORD=pre-existing\n' >>"${tree}/.env"
  if [ "$how" = override ]; then
    printf 'name: legacy\n' >"${tree}/docker-compose.override.yml"
  else
    printf 'name: legacy\n' >"${tree}/extra.yml"
    printf 'COMPOSE_FILE=docker-compose.yml:extra.yml\n' >>"${tree}/.env"
  fi
  printf 'legacy_postgres-data\nlegacy_vault-data\n' >"${host}/docker-volumes"
  expect_compose "$tree" legacy "installed tree named legacy by ${how}, new bundle, no setup.sh"
  if run_setup "$host" "$tree"; then
    same "$(sed -n 's/^COMPOSE_PROJECT_NAME=//p' "${tree}/.env")" legacy \
      "installed tree named legacy by ${how}: setup.sh records legacy"
    expect_compose "$tree" legacy "installed tree named legacy by ${how}, after setup.sh"
  else
    bad "setup.sh failed on a tree named legacy by ${how}: $(tail -3 "${tree}.setup.log" | tr '\n' ' ')"
  fi
}
named_by_file override
named_by_file composefile

# B3: an installed tree that already runs under a name of its own, in each
# spelling compose accepts. setup.sh keeps it and writes no second name.
spelled() {
  local label="$1" body="$2" tree host before
  tree="${WORK}/b3-$((PASS + FAIL))/tree"; host="${tree%/tree}/host"
  new_tree "$tree"; new_host "$host"; echo acme_postgres-data >"${host}/docker-volumes"
  cp "${tree}/.env.example" "${tree}/.env"
  printf 'POSTGRES_PASSWORD=pre-existing\n%b' "$body" >>"${tree}/.env"
  before="$(name_lines "$tree")"
  if run_setup "$host" "$tree"; then
    same "$(compose_name "$tree")/$(name_lines "$tree")" "acme/${before}" \
      "installed acme tree with ${label}: setup.sh keeps acme and writes no name"
  else
    bad "setup.sh failed on an acme tree with ${label}: $(tail -3 "${tree}.setup.log" | tr '\n' ' ')"
  fi
}
spelled "export COMPOSE_PROJECT_NAME=acme" 'export COMPOSE_PROJECT_NAME=acme\n'
spelled "a leading blank" ' COMPOSE_PROJECT_NAME=acme\n'
spelled "blanks around =" 'COMPOSE_PROJECT_NAME = acme\n'
spelled "a duplicate key" 'COMPOSE_PROJECT_NAME=tetrix\nCOMPOSE_PROJECT_NAME=acme\n'

# B4: the guide puts LICENSE_TOKEN in .env before setup. That .env is not an
# install: the host is new.
pre_seeded() {
  local label="$1" tree host
  tree="${WORK}/b4-$((PASS + FAIL))/tree"; host="${tree%/tree}/host"
  new_tree "$tree"; new_host "$host"
  case "$label" in
    *example*) cp "${tree}/.env.example" "${tree}/.env"; echo LICENSE_TOKEN=lic-test >>"${tree}/.env" ;;
    *) printf 'LICENSE_TOKEN=lic-test' >"${tree}/.env" ;;   # no newline, as an editor may leave it
  esac
  if run_setup "$host" "$tree"; then
    same "$(sed -n 's/^LICENSE_TOKEN=//p' "${tree}/.env" | tail -1)" lic-test "${label}: LICENSE_TOKEN kept intact"
    case "$label" in
      *example*) expect_compose "$tree" metafour "${label}, empty host, after setup.sh" ;;
      # Without the example's keys compose cannot decode the whole file; the name
      # is all this case is about.
      *) same "$(compose_name "$tree")" metafour "${label}, empty host: setup.sh records metafour" ;;
    esac
  else
    bad "setup.sh failed on ${label}: $(tail -3 "${tree}.setup.log" | tr '\n' ' ')"
  fi
}
pre_seeded "a .env copied from .env.example plus LICENSE_TOKEN"
pre_seeded "a one-line .env holding LICENSE_TOKEN"

# B4b: POSTGRES_PASSWORD in a spelling setup.sh does not read is not an earlier
# run. Beside tetrix state setup.sh refuses and keeps .env; on a clean host the
# install is new, and setup.sh adds a POSTGRES_PASSWORD of its own, which compose
# then uses (the last assignment), as it did before this change.
for spelling in 'export POSTGRES_PASSWORD=pw-own' ' POSTGRES_PASSWORD=pw-own' 'POSTGRES_PASSWORD = pw-own'; do
  tree="${WORK}/b4b-$((PASS + FAIL))/tree"; host="${tree%/tree}/host"
  new_tree "$tree"; new_host "$host"; echo tetrix_postgres-data >"${host}/docker-volumes"
  printf '%s\n' "$spelling" >"${tree}/.env"
  expect_refusal "$host" "$tree" "a new directory whose .env holds '${spelling}' beside tetrix volumes"
  new_host "${host}.clean"
  if run_setup "${host}.clean" "$tree"; then
    same "$(compose_name "$tree")/$(grep -c '^POSTGRES_PASSWORD=.' "${tree}/.env")" metafour/1 \
      "'${spelling}' on a clean host: setup.sh records metafour and adds its own POSTGRES_PASSWORD"
  else
    bad "setup.sh failed with '${spelling}' on a clean host: $(tail -3 "${tree}.setup.log" | tr '\n' ' ')"
  fi
done
# The name setup.sh records is the one compose reads, even after a later empty
# assignment that setup.sh's own writer does not rewrite.
tree="${WORK}/b4c/tree"; host="${WORK}/b4c/host"; new_tree "$tree"; new_host "$host"
cp "${tree}/.env.example" "${tree}/.env"; printf 'COMPOSE_PROJECT_NAME=acme\nexport COMPOSE_PROJECT_NAME=\n' >>"${tree}/.env"
if run_setup "$host" "$tree"; then
  same "$(compose_name "$tree")" metafour "an empty 'export COMPOSE_PROJECT_NAME=' last: compose reads the recorded metafour"
else
  bad "setup.sh failed with an empty exported name last: $(tail -3 "${tree}.setup.log" | tr '\n' ' ')"
fi

# B5: Docker or its compose plugin not answering on a brand-new host's first setup.
B5="${WORK}/b5/tree"; HB5="${WORK}/b5/host"; new_tree "$B5"; new_host "$HB5"
FAKE_DOCKER_DOWN=1 expect_refusal "$HB5" "$B5" "Docker not answering on a fresh tree"
FAKE_NO_COMPOSE=1 expect_refusal "$HB5" "$B5" "no compose plugin on a fresh tree"
cp "${B5}/.env.example" "${B5}/.env"; echo LICENSE_TOKEN=lic-test >>"${B5}/.env"
FAKE_DOCKER_DOWN=1 expect_refusal "$HB5" "$B5" "Docker not answering with a pre-seeded .env"

# B6: a release unpacked into a NEW directory by install-release.sh beside an
# installed stack: refused until the operator names a project; on an empty host,
# born metafour.
VERSION=0.0.0-install-family
PACK="${WORK}/pack/deploy-docker-${VERSION}"
new_tree "$PACK"; printf '%s\n' "$VERSION" >"${PACK}/VERSION"
TGZ="${WORK}/deploy-docker-${VERSION}.tgz"
# COPYFILE_DISABLE: macOS tar would add ._* members, which install-release.sh refuses.
(cd "${WORK}/pack" && COPYFILE_DISABLE=1 tar -czf "$TGZ" "deploy-docker-${VERSION}")
SHA="$(python3 -c 'import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],"rb").read()).hexdigest())' "$TGZ")"
unpack() {
  mkdir -p "$(dirname "$1")"
  bash "${ROOT}/scripts/install-release.sh" --version "$VERSION" --bundle "$TGZ" \
    --sha256 "$SHA" --destination "$1" --allow-unsigned >"${1}.install.log" 2>&1 \
    || bad "install-release.sh failed: $(tail -2 "${1}.install.log" | tr '\n' ' ')"
}

HB6="${WORK}/b6/host"; new_host "$HB6"; echo tetrix_postgres-data >"${HB6}/docker-volumes"
B6="${WORK}/b6/tree"; unpack "$B6"
expect_refusal "$HB6" "$B6" "new directory beside tetrix volumes"
cp "${B6}/.env.example" "${B6}/.env"; echo COMPOSE_PROJECT_NAME=metafour2 >>"${B6}/.env"
if run_setup "$HB6" "$B6"; then
  expect_compose "$B6" metafour2 "the refusal's second-install option (a name in .env)"
  COMPOSE_PROJECT_NAME=tetrix expect_refusal "$HB6" "$B6" \
    "the installed metafour2 directory re-run with tetrix exported"
else
  bad "setup.sh failed after naming a project: $(tail -3 "${B6}.setup.log" | tr '\n' ' ')"
fi
# A name given only in the environment is recorded for a fresh bundle, so a bare
# `docker compose` later (expect_compose runs without it) cannot fall back to tetrix.
B6E="${WORK}/b6e/tree"; unpack "$B6E"
# shellcheck disable=SC2030  # the name is for this one run only
if (export COMPOSE_PROJECT_NAME=metafour3; run_setup "$HB6" "$B6E"); then
  expect_compose "$B6E" metafour3 "a name given only in the environment, then compose without it"
else
  bad "setup.sh failed with COMPOSE_PROJECT_NAME set: $(tail -3 "${B6E}.setup.log" | tr '\n' ' ')"
fi
# A third directory that follows the refusal's own advice to the letter, after
# B6's metafour2 install has started: its name is now taken.
echo metafour2_postgres-data >>"${HB6}/docker-volumes"; echo metafour2_default >"${HB6}/docker-networks"
echo metafour2 >"${HB6}/docker-containers"
B6T="${WORK}/b6t/tree"; unpack "$B6T"
cp "${B6T}/.env.example" "${B6T}/.env"; echo COMPOSE_PROJECT_NAME=metafour2 >>"${B6T}/.env"
expect_refusal "$HB6" "$B6T" "a third directory naming metafour2 beside B6's metafour2 install"
# A fresh directory that names the installed project, in .env or the environment.
B6N="${WORK}/b6n/tree"; unpack "$B6N"
cp "${B6N}/.env.example" "${B6N}/.env"; echo COMPOSE_PROJECT_NAME=tetrix >>"${B6N}/.env"
expect_refusal "$HB6" "$B6N" "a new directory whose .env names tetrix beside tetrix volumes"
rm "${B6N}/.env"
COMPOSE_PROJECT_NAME=tetrix expect_refusal "$HB6" "$B6N" \
  "a new directory with COMPOSE_PROJECT_NAME=tetrix exported, beside tetrix volumes"
# runtime/ or certs/ in a new directory is not an earlier setup.sh run here: an
# empty runtime/, the operator's own TLS in certs/, and a .env naming tetrix with
# certs/ are each refused beside tetrix state, and the operator's files are kept.
B6R="${WORK}/b6r/tree"; unpack "$B6R"; mkdir "${B6R}/runtime"
expect_refusal "$HB6" "$B6R" "a new directory with an empty runtime/ beside tetrix volumes"
B6C="${WORK}/b6c/tree"; unpack "$B6C"; mkdir "${B6C}/certs"
openssl req -x509 -nodes -days 1 -newkey rsa:2048 -keyout "${B6C}/certs/key.pem" \
  -out "${B6C}/certs/cert.pem" -subj /CN=own.example >/dev/null 2>&1
expect_refusal "$HB6" "$B6C" "a new directory with the operator's own certs/ beside tetrix volumes"
echo COMPOSE_PROJECT_NAME=tetrix >"${B6C}/.env"
expect_refusal "$HB6" "$B6C" "a new directory whose .env names tetrix, with certs/, beside tetrix volumes"
HB6M="${WORK}/b6m/host"; new_host "$HB6M"; echo metafour_postgres-data >"${HB6M}/docker-volumes"
B6M="${WORK}/b6m/tree"; unpack "$B6M"
expect_refusal "$HB6M" "$B6M" "new directory beside metafour volumes"
HB7="${WORK}/b7/host"; new_host "$HB7"
B7X="${WORK}/b7x/tree"; unpack "$B7X"
cp "${B7X}/.env.example" "${B7X}/.env"; echo COMPOSE_PROJECT_NAME=metafour2 >>"${B7X}/.env"
COMPOSE_PROJECT_NAME=metafour3 expect_refusal "$HB7" "$B7X" \
  "a new directory with metafour3 exported and metafour2 in .env, on an empty host"
B7="${WORK}/b7/tree"; unpack "$B7"
if run_setup "$HB7" "$B7"; then
  expect_compose "$B7" metafour "new directory on an empty host"
else
  bad "setup.sh failed in a new directory on an empty host: $(tail -3 "${B7}.setup.log" | tr '\n' ' ')"
fi
# The operator's own certs/ on an empty host: born metafour, and the certs kept.
B7C="${WORK}/b7c/tree"; unpack "$B7C"; mkdir "${B7C}/certs"
openssl req -x509 -nodes -days 1 -newkey rsa:2048 -keyout "${B7C}/certs/key.pem" \
  -out "${B7C}/certs/cert.pem" -subj /CN=own.example >/dev/null 2>&1
cp "${B7C}/certs/cert.pem" "${B7C}.own-cert.pem"
if run_setup "$HB7" "$B7C"; then
  expect_compose "$B7C" metafour "the operator's own certs/ on an empty host"
  if cmp -s "${B7C}.own-cert.pem" "${B7C}/certs/cert.pem"; then
    ok "the operator's own certs/ on an empty host: setup.sh keeps cert.pem"
  else
    bad "the operator's own certs/ on an empty host: setup.sh replaced cert.pem"
  fi
else
  bad "setup.sh failed with the operator's own certs/: $(tail -3 "${B7C}.setup.log" | tr '\n' ' ')"
fi

# B8: a metafour install keeps its name when tetrix state turns up later.
echo tetrix_postgres-data >"${HB1}/docker-volumes"
B1_NAMES="$(name_lines "$B1")"
if run_setup "$HB1" "$B1"; then
  same "$(compose_name "$B1")/$(name_lines "$B1")" "metafour/${B1_NAMES}" \
    "a recorded metafour install re-run beside tetrix state keeps metafour, recorded once"
else
  bad "setup.sh re-run failed: $(tail -3 "${B1}.setup.log" | tr '\n' ' ')"
fi

printf '\n── C. setup.sh start path and object-store-preflight.sh ──\n'
# setup.sh without --no-start on each installed tree. The stub engine starts
# nothing, so the run ends after `up -d` and the provisioning checks; every
# compose call it and object-store-preflight.sh make is in the log. HOW, when
# given, runs it with an empty COMPOSE_PROJECT_NAME exported, which compose
# reads as "no name" and would let it fall back to the file's `tetrix`.
start_case() {
  local tree="$1" host="$2" want="$3" other="$4" how="${5:-}" log="${1}.docker.log" n label
  label="${want} tree${how:+ (${how})}"
  : >"$log"
  # shellcheck disable=SC2031  # the empty name is for this one run only
  if ! (cd "$tree" && { [ -z "$how" ] || export COMPOSE_PROJECT_NAME=''; } \
        && OPENAI_API_KEY=sk-assert-install-family TETRIX_IMAGE_ORIGIN='' \
        TETRIX_DOCKER_CONFIG_DIR="${WORK}/docker-config" \
        DOCKER_ARGV_LOG="$log" with_host "$host" bash scripts/setup.sh </dev/null \
        >"${tree}.start.log" 2>&1); then
    bad "${label}: setup.sh start path failed: $(tail -3 "${tree}.start.log" | tr '\n' ' ')"
    return
  fi
  n="$(grep -c '^compose\[' "$log")"
  if [ "${n:-0}" -gt 0 ] && ! grep '^compose\[' "$log" | grep -v "^compose\[${want}\] " >/dev/null; then
    ok "${label}: all ${n} compose calls of setup.sh ran under project ${want}"
  else
    bad "${label}: setup.sh made ${n:-0} compose calls, projects: $(grep -o '^compose\[[^]]*\]' "$log" | sort -u | tr '\n' ' ')"
  fi
  if grep -qx "volume inspect ${want}_minio-data" "$log" && ! grep -q "${other}_" "$log"; then
    ok "${label}: object-store-preflight.sh checked ${want}_minio-data and nothing of ${other}"
  else
    bad "${label}: object-store-preflight.sh volume calls: $(grep '^volume' "$log" | tr '\n' ' ')"
  fi
}
start_case "$B1" "$HB1" metafour tetrix
start_case "$B2" "$HB2" tetrix metafour
start_case "$B1" "$HB1" metafour tetrix "an empty COMPOSE_PROJECT_NAME exported"

if [ "$FAIL" -gt 0 ]; then
  printf '\nFAIL: %d install-family assertion(s) failed (%d passed)\n' "$FAIL" "$PASS" >&2
  exit 1
fi
printf '\nPASS: install families (%d assertions)\n' "$PASS"
