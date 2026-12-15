#!/usr/bin/env bash
# install-family.sh — which Compose project name this install uses, and whether
# setup.sh records it.
#
#   scripts/install-family.sh       print the name, or refuse (exit 3)
#   . scripts/install-family.sh     then: install_family_project BUNDLE_DIR, which
#                                   prints "<name> keep" or "<name> record"
#
# A Compose project name is data-bearing: every volume, container and the network
# are named after it. A stack that changes it starts on EMPTY volumes, and two
# directories that share it drive the same volumes, so a `docker compose down -v`
# in one deletes the other's data. New installs are born `metafour`; an installed
# system keeps the name it has. setup.sh records the name as COMPOSE_PROJECT_NAME
# in .env, which beats the compose file's `name: tetrix`, so every later command
# and the updater follow the record.
#
# The rule, first match wins:
#
#   1. A name already in force, as compose itself reads it from the environment
#      or .env (any spelling compose accepts; its last assignment): that name,
#      and nothing is written. One exception: a name given only in the
#      environment to a bundle setup.sh never ran in is recorded, so a command
#      run later without it cannot fall back to `tetrix`. The environment and
#      .env naming two different projects is refused, for every bundle: setup.sh
#      would run under one and a later plain `docker compose` under the other.
#      A bundle setup.sh never ran in (no evidence of rule 2) takes the name only
#      when Docker answers and the host holds none of THAT project's volumes,
#      network or containers. Otherwise it is refused as in rule 4: a fresh
#      directory that names an installed project would put new passwords on its
#      database, and a later `docker compose down -v` there would delete it. When
#      the environment and .env disagree, the refusal lists the projects of the
#      containers compose created from this directory, and never advises either
#      name blindly: one may be another install's.
#   2. setup.sh has run in this bundle: the project it ran under, recorded.
#      Before the record that was `tetrix`, the bundle's own `name:` in every
#      release, unless an override file or a COMPOSE_FILE overlay set another
#      `name:`. Compose is asked with no name in force, and the bundle's own
#      name stands for `tetrix`; a bundle compose cannot read is refused. When
#      Docker answers and the containers compose created from this directory all
#      belong to other projects, it ran under one of those (a name exported then,
#      not now): refused, listing them, so the record cannot move it onto another
#      project's volumes. The only evidence that setup.sh ran is a POSTGRES_PASSWORD
#      that setup.sh generates before it writes anything else, and both of its
#      readers must see it non-empty: compose, which runs the stack, and setup.sh's
#      own anchored `POSTGRES_PASSWORD=` reader, which decides whether to generate
#      one. A spelling only compose accepts (`export`, blanks) is not evidence:
#      setup.sh would add a password of its own, and compose would use it.
#      runtime/ and certs/ are not evidence: setup.sh creates them later, and an
#      operator may bring certs/ of their own.
#   3. Docker answers and this host holds no state of either project: `metafour`.
#   4. Anything else is refused (exit 3), before .env is written: Docker or its
#      compose plugin not answering, a .env compose cannot read, or another
#      install's volumes, network, containers or /opt directory on this host.
#      The message lists what it found and the ways forward.
#
# Only state a Compose host can hold counts in rules 1 and 4. The /etc, /var/lib
# and systemd paths of a Cloud VM are set by the Cloud guest module, which does
# not use this bundle (scripts/pack-compose-bundle.sh), and the registry-login
# timer is named the same for every install. /opt/<name> counts for tetrix and
# metafour only, the directories download.sh and the guide use.
#
# INSTALL_FAMILY_HOST_ROOT prefixes the /opt path in rule 4; only tests set it.

# Compose quotes the offending value when it cannot parse a .env line (an open
# quote, a broken ${...}), and that value may be a secret: keep only the line
# number, never compose's own text.
install_family_redact() {
  local out line
  out="$(cat)"
  if grep -q 'invalid project name' <<<"$out"; then
    echo "COMPOSE_PROJECT_NAME in .env is not a valid Compose project name. Use lowercase letters,"
    echo "digits, '-' or '_', starting with a letter or digit."
    return 0
  fi
  line="$(grep -oE 'line [0-9]+' <<<"$out" | head -n 1)"
  echo "compose cannot parse .env${line:+, ${line}}; its message is not shown because it can quote"
  echo "a secret. Run 'docker compose config' in this directory to see it."
}

# What compose reads from BUNDLE's .env alone, asked of compose so that every
# spelling it accepts counts: the project name the file sets (empty when it sets
# none) and whether POSTGRES_PASSWORD is non-empty. Prints `name=` and
# `generated=` lines, or a reason with exit 1.
install_family_dotenv() {
  local sentinel=install-family-unnamed out
  # shellcheck disable=SC2016  # ${POSTGRES_PASSWORD:+yes} is for compose to expand
  out="$(printf '%s\n' "name: ${sentinel}" 'services:' '  probe:' '    image: scratch' \
      '    environment:' '      GENERATED: ${POSTGRES_PASSWORD:+yes}' \
    | env -u COMPOSE_PROJECT_NAME -u POSTGRES_PASSWORD \
      docker compose -f - --project-directory "$1" config 2>&1)" \
    || { install_family_redact <<<"$out"; return 1; }
  # No `name:` line at all is an answer this reader does not understand, not
  # "no name set": failing open here would overwrite a name the file does set.
  if ! grep -q '^name: ' <<<"$out"; then
    echo "docker compose config printed no project name; expected Compose v2.24 or later"
    return 1
  fi
  printf 'name=%s\n' "$(sed -n 's/^name: //p' <<<"$out" | grep -vx "$sentinel")"
  printf 'generated=%s\n' "$(sed -n 's/^ *GENERATED: //p' <<<"$out" | tr -d '"')"
}

# One line per piece of state that an install of each PROJECT left on this
# host, "<project>: <what>". Exit 2 when docker cannot be asked.
# install_family_host_state BUNDLE PROJECT...
install_family_host_state() {
  local root="${INSTALL_FAMILY_HOST_ROOT:-}" probe=install-family-probe here family opt \
    names declared pinned seen="" v volumes networks containers
  here="$(cd "$1" && pwd -P)"; shift
  # The volumes this bundle declares, as compose names them under a probe
  # project, so that another project whose name merely starts with "<project>_"
  # does not count. When compose cannot say, every "<project>_" volume counts:
  # a failure here must refuse, never accept.
  names="$(cd "$here" && docker compose -p "$probe" config --no-interpolate 2>/dev/null \
    | awk '/^[^ ]/ { v = ($0 == "volumes:"); next } v && /^    name: / { print $2 }')"
  declared="$(sed -n "s/^${probe}_//p" <<<"$names")"
  # A volume an override pins by `name:` is mounted whatever the project. It is
  # an install's when it carries an install's prefix: tetrix_, metafour_, or a
  # project asked about. Any other pinned name is the operator's own, such as an
  # `external: true` volume that must exist before the first start.
  pinned="$(grep -v "^${probe}_" <<<"$names")"
  volumes="$(docker volume ls --format '{{.Name}}' 2>/dev/null)" || return 2
  networks="$(docker network ls --format '{{.Name}}' 2>/dev/null)" || return 2
  containers="$(docker ps -a --format '{{.Label "com.docker.compose.project"}}' 2>/dev/null)" \
    || return 2
  for family in "$@"; do
    # Names, not compose labels: a volume recreated by hand with `docker volume
    # create` carries no label but is still the one compose mounts.
    if [ -n "$names" ]; then
      while IFS= read -r v; do grep -Fx "${family}_${v}" <<<"$volumes"; done <<<"$declared"
    else
      grep "^${family}_" <<<"$volumes"
    fi | sed "s/^/${family}: volume /"
    grep -x "${family}_default" <<<"$networks" | sed "s/^/${family}: network /"
    if grep -qx "$family" <<<"$containers"; then
      echo "${family}: containers of project ${family}"
    fi
    # download.sh's usage installs into /opt/tetrix, so on a Compose host that
    # directory is the likeliest home of an earlier install. A bundle unpacked
    # there is not, by itself, an earlier install. Any other name's /opt
    # directory says nothing about its volumes.
    case "$family" in tetrix|metafour) ;; *) continue ;; esac
    if [ -d "${root}/opt/${family}" ]; then
      opt="$(cd "${root}/opt/${family}" && pwd -P)"
      case "${here}/" in "${opt}/"*) ;; *) echo "${family}: /opt/${family}" ;; esac
    fi
  done
  for family in tetrix metafour "$@"; do
    case " ${seen} " in *" ${family} "*) continue ;; esac
    seen="${seen} ${family}"
    while IFS= read -r v; do
      case "$v" in "${family}_"?*) grep -Fx "$v" <<<"$volumes" ;; esac
    done <<<"$pinned" | sed "s/^/${family}: volume /"
  done
  return 0
}

# The project BUNDLE ran under before setup.sh recorded one: the name compose
# resolves from its files with no name in force, where the bundle's own
# docker-compose.yml name stands for `tetrix`. Exit 1 when compose cannot say.
install_family_file_name() {
  local own all
  own="$(cd "$1" && env -u COMPOSE_PROJECT_NAME docker compose -f docker-compose.yml config \
    --no-interpolate 2>/dev/null | sed -n 's/^name: //p' | tr -d '"')"
  all="$(cd "$1" && env -u COMPOSE_PROJECT_NAME docker compose config --no-interpolate 2>/dev/null \
    | sed -n 's/^name: //p' | tr -d '"')"
  [ -n "$own" ] && [ -n "$all" ] || return 1
  if [ "$all" = "$own" ]; then echo tetrix; else echo "$all"; fi
}

# The projects of the containers compose created from BUNDLE, one per line.
# Compose labels each with the directory as it was reached, so both the path
# given and the resolved one are asked. Exit 2 when docker cannot be asked.
install_family_dir_projects() {
  local given resolved a b=""
  given="$(cd "$1" && pwd)"; resolved="$(cd "$1" && pwd -P)"
  a="$(docker ps -a --filter "label=com.docker.compose.project.working_dir=${given}" \
    --format '{{.Label "com.docker.compose.project"}}' 2>/dev/null)" || return 2
  if [ "$resolved" != "$given" ]; then
    b="$(docker ps -a --filter "label=com.docker.compose.project.working_dir=${resolved}" \
      --format '{{.Label "com.docker.compose.project"}}' 2>/dev/null)" || return 2
  fi
  printf '%s\n%s\n' "$a" "$b" | grep -v '^$' | LC_ALL=C sort -u
  return 0
}

install_family_docker_down() {
  cat >&2 <<'EOF'
ERROR: Docker is not answering, and setup.sh has not run in this directory before, so it
  cannot tell whether this host already runs an install that a new one would collide with.
  Start Docker, then re-run ./scripts/setup.sh. Nothing was written.
EOF
}

# install_family_refuse BUNDLE STATE [NAME ORIGIN]: the refusal of a fresh bundle
# beside an install's STATE. NAME and ORIGIN (.env or "the environment") are
# given when the bundle names a project itself.
install_family_refuse() {
  local name="${3:-}" origin="${4:-}" found n suggest=metafour2 how
  # A free name for a second install: not the one refused, and none the host holds.
  found="$(install_family_host_state "$1" metafour2 metafour3 metafour4 metafour5 \
    metafour6 metafour7 metafour8 metafour9 2>/dev/null)" || found=""
  for n in 2 3 4 5 6 7 8 9; do
    [ "metafour${n}" != "$name" ] || continue
    ! grep -q "^metafour${n}: " <<<"$found" || continue
    suggest="metafour${n}"
    break
  done
  if [ "$origin" = "the environment" ]; then
    how="    COMPOSE_PROJECT_NAME is set in your environment, which beats .env: set it to a
    new name instead (export COMPOSE_PROJECT_NAME=${suggest}) and keep it set for setup."
  else
    how="    Lowercase letters, digits, '-' or '_':
        [ -f .env ] || cp .env.example .env
        printf '\\nCOMPOSE_PROJECT_NAME=${suggest}\\n' >> .env"
  fi
  if [ -n "$name" ]; then
    echo "REFUSING TO SET UP: setup.sh has not run in this directory before, but ${origin} names" >&2
    echo "the Compose project '${name}', and this host already holds that project's state:" >&2
  else
    echo "REFUSING TO SET UP: setup.sh has not run in this directory before, but this host holds" >&2
    echo "another install's state:" >&2
  fi
  cat >&2 <<EOF

$(awk '{ print "  " $0 }' <<<"$2")

A new install here would either start on empty volumes or share that install's data: new
passwords on its database, and a later 'docker compose down -v' here would delete it.
Nothing was written. Choose one:

  - Upgrading or re-running that install: run ./scripts/setup.sh in its own directory.
  - Moving that install here: copy its .env and runtime/ here (runtime/vault.env holds the
    only copy of the Vault unseal key), re-run, and stop using the old directory.
  - A second install beside it: name a project no install on this host uses, then re-run.
${how}
    Both installs use ports 80 and 443, so only one can run at a time.
  - You no longer need that data: remove what is listed above yourself (docker volume rm
    for volumes), then re-run. That deletes it for good.
EOF
}

install_family_project() {
  local bundle="${1:-.}" dotenv named name origin generated=no state rc=0
  if ! docker compose version >/dev/null 2>&1; then
    cat >&2 <<'EOF'
ERROR: 'docker compose' is not available, and it alone can say which Compose project this
  directory uses. Install the Docker Compose v2 plugin, v2.24 or later, then re-run
  ./scripts/setup.sh. Nothing was written. On Debian or Ubuntu:
      sudo apt-get install docker-compose-v2       # Docker from the distribution (docker.io)
      sudo apt-get install docker-compose-plugin   # Docker from download.docker.com
  Elsewhere: https://docs.docker.com/compose/install/linux/
EOF
    return 3
  fi
  if ! dotenv="$(install_family_dotenv "$bundle")"; then
    echo "ERROR: docker compose cannot read ${bundle}/.env, so the Compose project it names is" >&2
    echo "  unknown. Fix what compose reports, then re-run. Nothing was written:" >&2
    printf '%s\n' "$dotenv" | sed 's/^/  /' >&2
    return 3
  fi
  named="$(sed -n 's/^name=//p' <<<"$dotenv")"
  # Rule 2's evidence: compose's reader, then setup.sh's (get_env_key, verbatim).
  if [ "$(sed -n 's/^generated=//p' <<<"$dotenv")" = yes ] \
    && [ -n "$(grep -E '^POSTGRES_PASSWORD=' "${bundle}/.env" 2>/dev/null | cut -d= -f2- \
      | tr -d '\r' | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' || true)" ]; then
    generated=yes
  fi

  # Rule 1. The environment beats .env, as it does for compose.
  name="${COMPOSE_PROJECT_NAME:-$named}"
  if [ -n "$name" ]; then
    if [ -n "${COMPOSE_PROJECT_NAME:-}" ]; then
      origin="the environment"
      # Compose never read it here (the probe above hides it), so check it as
      # compose would before it is used, or recorded.
      # Spelled out: a range such as [a-z] can match capitals in some locales.
      case "$name" in
        [!abcdefghijklmnopqrstuvwxyz0123456789]*|*[!abcdefghijklmnopqrstuvwxyz0123456789_-]*)
          origin=invalid ;;
      esac
      if [ "$origin" = invalid ]; then
        echo "ERROR: COMPOSE_PROJECT_NAME in the environment is not a valid Compose project name." >&2
        echo "  Use lowercase letters, digits, '-' or '_', starting with a letter or digit." >&2
        echo "  Nothing was written." >&2
        return 3
      fi
      if [ -n "$named" ] && [ "$named" != "$name" ]; then
        # Either name may be another install's, so neither is advised: the
        # containers compose created from this directory say which it runs.
        state="$(install_family_dir_projects "$bundle")" || rc=$?
        if [ "$rc" != 0 ]; then
          state="  Docker is not answering, so no container can say which project this directory runs."
        elif [ -n "$state" ]; then
          state="  Containers compose created from this directory belong to: $(awk \
            'NR > 1 { printf ", " } { printf "%s", $0 } END { print "" }' <<<"$state")"
        else
          state="  No container compose created from this directory is left to say which project it
  runs. Each project's volumes carry its name ('docker volume ls')."
        fi
        cat >&2 <<EOF
REFUSING TO SET UP: COMPOSE_PROJECT_NAME is '${name}' in your environment and '${named}' in
  .env. setup.sh would run under '${name}', and a later 'docker compose' without it under
  '${named}': two projects, two sets of volumes, and either may be another install's.
  Nothing was written.
${state}
  Set COMPOSE_PROJECT_NAME in .env to the project this directory runs, then unset it in your
  environment (unset COMPOSE_PROJECT_NAME) or export that same name, and re-run.
EOF
        return 3
      fi
    else
      origin=.env
    fi
    # A bundle setup.sh has run in is that project's install, re-running.
    if [ "$generated" = no ]; then
      state="$(install_family_host_state "$bundle" "$name")" || rc=$?
      if [ "$rc" != 0 ]; then
        install_family_docker_down
        return 3
      fi
      if [ -n "$state" ]; then
        install_family_refuse "$bundle" "$state" "$name" "$origin"
        return 3
      fi
    fi
    if [ -n "$named" ] || [ "$generated" = yes ]; then
      echo "${name} keep"
    else
      echo "${name} record"
    fi
    return 0
  fi
  # Rule 2.
  if [ "$generated" = yes ]; then
    if ! name="$(install_family_file_name "$bundle")"; then
      cat >&2 <<'EOF'
ERROR: setup.sh has run in this directory, but docker compose cannot read its compose files,
  so the project it ran under is unknown. Run 'docker compose config' here to see why, fix
  it, then re-run ./scripts/setup.sh. Nothing was written.
EOF
      return 3
    fi
    # Best effort: with Docker down no container can say, and the name stands.
    if state="$(install_family_dir_projects "$bundle")" && [ -n "$state" ] \
      && ! grep -qxF -e "$name" <<<"$state"; then
      cat >&2 <<EOF
REFUSING TO SET UP: setup.sh has run in this directory and nothing names its Compose project,
  so setup.sh would record '${name}'. But the containers compose created from this directory
  belong to:

$(awk '{ print "    " $0 }' <<<"$state")

  Recording '${name}' would run this directory on another project's volumes. Nothing was
  written. Set COMPOSE_PROJECT_NAME in .env to the project this directory runs, then re-run:
      printf '\\nCOMPOSE_PROJECT_NAME=<project>\\n' >> .env
EOF
      return 3
    fi
    echo "${name} record"
    return 0
  fi
  # Rules 3 and 4.
  state="$(install_family_host_state "$bundle" tetrix metafour)" || rc=$?
  if [ "$rc" != 0 ]; then
    install_family_docker_down
    return 3
  fi
  if [ -n "$state" ]; then
    install_family_refuse "$bundle" "$state"
    return 3
  fi
  echo "metafour record"
}

if [ "${BASH_SOURCE[0]:-}" = "$0" ]; then
  set -euo pipefail
  decision="$(install_family_project "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)")"
  printf '%s\n' "${decision% *}"
fi
