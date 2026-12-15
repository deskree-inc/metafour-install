#!/usr/bin/env bash
# Offline checks for `download.sh --latest`: it refuses to mix with the other
# modes, and it fails closed — no bundle download — when public-release.json
# cannot be fetched, is not JSON, or has a missing or malformed field. A stub
# `curl` first on PATH serves the metadata and logs every URL it is asked for.
# `--dev-main` must install a branch archive whatever its top-level folder is called.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DL="${ROOT}/scripts/download.sh"
work="$(mktemp -d "${TMPDIR:-/tmp}/assert-download-latest.XXXXXX")"
trap 'rm -rf "$work"' EXIT

mkdir -p "${work}/bin"
cat > "${work}/bin/curl" <<'STUB'
#!/usr/bin/env bash
url="" out="" prev=""
for a in "$@"; do
  case "$a" in http*) url="$a" ;; esac
  [ "$prev" = "-o" ] && out="$a"
  prev="$a"
done
printf '%s\n' "$url" >> "${STUB_LOG}"
case "$url" in
  */releases/latest/download/public-release.json)
    [ "${STUB_META_FAIL:-}" = 1 ] && exit 22
    printf '%s' "${STUB_META}" ;;
  */archive/refs/heads/main.tar.gz)
    cp "${STUB_TARBALL}" "$out" ;;
  *) exit 22 ;;
esac
STUB
chmod +x "${work}/bin/curl"

GOOD_SHA="b774b9905fc8ec94c22c59ca8ac0210a271cf99ceed57ef1cc39f521974f5037"
UPPER_SHA="$(printf %s "$GOOD_SHA" | tr a-f A-F)"
fail=0

# expect <name> <want-exit> <must-bundle: yes|no> <meta> [download.sh args...]
expect() {
  local name="$1" want="$2" bundle="$3" meta="$4"; shift 4
  local log="${work}/${name}.log" got=0
  : > "$log"
  STUB_LOG="$log" STUB_META="$meta" STUB_META_FAIL="${META_FAIL:-}" \
    PATH="${work}/bin:${PATH}" bash "$DL" "$@" >"${work}/${name}.out" 2>&1 || got=$?
  local asked=no
  grep -q 'deploy-docker-.*\.tgz' "$log" && asked=yes
  if [ "$got" != "$want" ] || [ "$asked" != "$bundle" ]; then
    echo "FAIL ${name}: exit ${got} (want ${want}), bundle requested: ${asked} (want ${bundle})"
    sed 's/^/    /' "${work}/${name}.out"
    fail=1
  else
    echo "ok   ${name}"
  fi
}

good="{\"version\":\"1.1.38\",\"bundle_sha256\":\"${GOOD_SHA}\"}"

# Refusals: exit 2 before any network call.
expect latest-with-version 2 no "$good" --latest --version 1.1.38 "${work}/d"
expect latest-with-sha256  2 no "$good" --latest --sha256 "$GOOD_SHA" "${work}/d"
expect latest-with-devmain 2 no "$good" --latest --dev-main "${work}/d"
expect devmain-with-latest 2 no "$good" --dev-main --latest "${work}/d"
expect latest-no-dest      2 no "$good" --latest

# Fail closed: exit 1, never request the bundle.
META_FAIL=1 expect meta-unreachable 1 no "" --latest "${work}/d"
expect meta-not-json       1 no "<html>rate limited</html>" --latest "${work}/d"
expect meta-not-object     1 no "[1,2]" --latest "${work}/d"
expect meta-no-version     1 no "{\"bundle_sha256\":\"${GOOD_SHA}\"}" --latest "${work}/d"
expect meta-bad-version    1 no "{\"version\":\"latest\",\"bundle_sha256\":\"${GOOD_SHA}\"}" --latest "${work}/d"
expect meta-no-sha         1 no '{"version":"1.1.38"}' --latest "${work}/d"
expect meta-short-sha      1 no '{"version":"1.1.38","bundle_sha256":"abc123"}' --latest "${work}/d"
expect meta-upper-sha      1 no "{\"version\":\"1.1.38\",\"bundle_sha256\":\"${UPPER_SHA}\"}" --latest "${work}/d"

# Good metadata resolves and goes on to request exactly that version's bundle
# (the stub then refuses it, so the run still exits non-zero).
expect meta-good 22 yes "$good" --latest "${work}/d"
if ! grep -qx "https://github.com/deskree-inc/metafour-install/releases/download/v1.1.38/deploy-docker-1.1.38.tgz" "${work}/meta-good.log" \
   || ! grep -q "Latest release: 1.1.38 (bundle sha256 ${GOOD_SHA})" "${work}/meta-good.out"; then
  echo "FAIL meta-good: did not resolve to the 1.1.38 bundle URL and print it"
  fail=1
fi

# --dev-main installs the branch archive whatever its top-level folder is called.
src="${work}/src"
mkdir -p "${src}/scripts"
printf 'services: {}\n' > "${src}/docker-compose.yml"
printf '#!/usr/bin/env bash\n' > "${src}/scripts/setup.sh"
git -C "$src" init -q
git -C "$src" add -A
git -C "$src" -c user.name=t -c user.email=t@example.invalid -c commit.gpgsign=false commit -qm fixture
# git archive writes the same layout GitHub serves, pax global header included.
git -C "$src" archive --format=tar.gz --prefix=anything-main/ -o "${work}/main.tar.gz" HEAD
dev="${work}/dev"
: > "${work}/dev-main.log"
if STUB_LOG="${work}/dev-main.log" STUB_TARBALL="${work}/main.tar.gz" TETRIX_DOCKER_METHOD='' \
     PATH="${work}/bin:${PATH}" bash "$DL" --dev-main "$dev" >"${work}/dev-main.out" 2>&1 \
   && [ -f "${dev}/docker-compose.yml" ] && [ -x "${dev}/scripts/setup.sh" ] \
   && [ ! -e "${dev}/anything-main" ]; then
  echo "ok   dev-main-any-folder-name"
else
  echo "FAIL dev-main-any-folder-name: bundle root not installed at the destination"
  sed 's/^/    /' "${work}/dev-main.out"
  fail=1
fi

# An archive without the bundle must fail, not report "Ready".
empty="${work}/empty"
mkdir -p "${empty}/x-main"
printf 'not a bundle\n' > "${empty}/x-main/README"
tar -czf "${work}/empty.tar.gz" -C "$empty" x-main
: > "${work}/dev-empty.log"
if STUB_LOG="${work}/dev-empty.log" STUB_TARBALL="${work}/empty.tar.gz" TETRIX_DOCKER_METHOD='' \
     PATH="${work}/bin:${PATH}" bash "$DL" --dev-main "${work}/dev-empty" >"${work}/dev-empty.out" 2>&1; then
  echo "FAIL dev-main-no-bundle: exited 0 for an archive without docker-compose.yml"
  sed 's/^/    /' "${work}/dev-empty.out"
  fail=1
elif grep -q 'did not contain docker-compose.yml' "${work}/dev-empty.out"; then
  echo "ok   dev-main-no-bundle"
else
  echo "FAIL dev-main-no-bundle: failed without saying why"
  sed 's/^/    /' "${work}/dev-empty.out"
  fail=1
fi

[ "$fail" = 0 ] && echo "download.sh --latest and --dev-main: all checks passed"
exit "$fail"
