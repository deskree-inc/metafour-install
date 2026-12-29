#!/usr/bin/env bash
# Guest / public compose must not pin unpublished first-party tags.
#
# A customer install's 0.8.41 lock wanted tetrix-licensing:sha-48d76f3 (amd64 child
# sha256:8b99820c… moved → MANIFEST_UNKNOWN) and tetrixaidb{,-remote}:sha-7dd9f22
# (also unpublished on GHCR). sha-48d76f3 resolves again, but not to the bytes that
# lock recorded, so it stays forbidden. Current pins match Helm 1.1.55, which moves none. 1.1.52 moved the
# daemon, remote, collectors, pack runner and front-end to their newest published builds; the rest
# are the 1.1.51 pins, still the newest published. Each tag resolved on ghcr.io/deskree-inc for linux/amd64 +
# linux/arm64 (every tag on 2026-12-23):
# daemon/remote sha-a216145 is tetrix-ee main a216145 (#328 the entity index build starts after the
# backends open, so a fresh install's first start does not deadlock), Docker Build & Push run
# 51384344146 (GHCR index sha256:e3db311eea13 / sha256:fedf741c9044); collectors sha-517362a is
# tetrix-collectors main 517362a (#1835 edges compared one at a time; #1839 a run that cannot fit in
# memory is refused with a reason; #1840 and #1841 run-record deadlocks; #1836, #1837 and #1838
# correlation reads), publish-image run 51256221988 (GHCR index sha256:52d3230b8d84, GHCR only),
# schema 0052_sandbox_refusal_counts; the pack runner sha-517362a is the same merge,
# publish-pack-runner-image run 51256221977 (GHCR index sha256:e375d7f1a935);
# front-end sha-f5080c6 is front-end #410 (the Claude Code setup command quotes its URL),
# publish-image run 51384325334 (GHCR index sha256:b015849aedc8); gateway sha-22775f2 is gateway #66 and #67,
# Docker Build & Push run 49714057534 (GHCR index sha256:0fe05cbdd000); iam sha-e806e2c is
# tetrix-iam master e806e2c (#80, docs only, the same Keycloak 26.8.1 server and theme),
# publish-image run 49714036394 (GHCR index sha256:efb7edb2518b); the admin-api trio sha-a9c3869 is
# tetrix-admin-api main a9c3869 (#219, #222, #223), images run 49579065938 (GHCR) and publish-image
# run 49579066213 (Docker Hub); audit-logs sha-3bc85c6 is tetrix-audit-logs main 3bc85c6, the merge
# of #50 (with #49, the service filter that matches either product name, which the collectors and
# admin-api pins above need: they write metafour-* source_service names), still its newest published
# build. sha-3f7baca and sha-d83d976 were gateway builds cancelled before they pushed, so they stay
# forbidden:
#   daemon/remote      sha-a216145
#   licensing/updater  sha-a9c3869  (do not republish 8b99820c)
#   collectors         sha-517362a
#   pack-runner        sha-517362a
#   frontend           sha-f5080c6
#   iam                sha-e806e2c
#   admin-api          sha-a9c3869
#   audit-logs         sha-3bc85c6
#   gateway            sha-22775f2
#
# Ubuntu docker.io 29 has no compose plugin. `compose.sh pull --quiet` is parsed
# as `docker --quiet` → tetrix_registry_pull_failed. Cloud guests get compose-v2
# from helm 0.8.43+; this public tree must not reintroduce --quiet or assume
# compose exists.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fail=0
ok()  { echo "OK: $1"; }
bad() { echo "FAIL: $1" >&2; fail=1; }

python3 - "$ROOT" <<'PY' || fail=1
import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1])
env = (root / ".env.example").read_text()
compose = (root / "docker-compose.yml").read_text()
setup = (root / "scripts/setup.sh").read_text()
login = (root / "scripts/registry-login.sh").read_text()

def uncomment(text: str) -> str:
    return "\n".join(l for l in text.splitlines() if not l.lstrip().startswith("#"))

errors = []

# Active pin values (comments may mention the unpublished tags as history).
# sha-09a15db (collectors #1294, a test-only merge, 2026-10-08; an ancestor of the published
# sha-6e4d334) and sha-d35e356 (audit-logs main tip, CODEOWNERS only) are git commits that never
# published an image (MANIFEST_UNKNOWN on ghcr.io/deskree-inc): a repin that takes git HEAD
# instead of the newest published build lands on them.
# sha-423c2c9 (front-end main 2026-10-21, its publish failed) and sha-baaaa5a (collectors #1368's
# merge, never published on its own) are the same trap for this repin.
# For 1.1.36 the same trap is every default-branch tip past the pinned builds: iam master
# cde9c26/5bf7494/5a6e1d8/7b88cdf (docs and CI), admin-api main f3778e4/ebc212a (CI) and audit-logs
# main a952d6e/46199f0 (CI) published no image.
# For 1.1.37 it is tetrix-collectors main 1928ed20: 1361407f..1928ed20 is three markdown files, the
# publish path filter skipped them, and neither tetrix-collectors nor tetrix-pack-runner carries a
# sha-1928ed2 tag on GHCR. Pinning git HEAD here would break every pull.
# For 1.1.45 it is tetrix-front-end main 85080de (#397, an e2e test change), which has no image.
# Also for 1.1.45, tetrix-admin-api main d276a97 (#219, CI only) has the trio on GHCR only, with no
# Docker Hub copy: its publish-image workflow never ran, so an unlicensed install, which pulls from
# Docker Hub, would get manifest unknown.
# For 1.1.47 it is every default-branch tip past the pinned builds: tetrix-ee main 328e158,
# tetrix-admin-api main 13586eb, tetrix-front-end main 54a7422 and tetrix-audit-logs main 887ae36
# have no image on GHCR.
# For 1.1.52 it is tetrix-collectors main 6f1f327 (#1837's merge): its publish-image run was
# cancelled, so the pack runner has that tag and collectors does not.
UNPUBLISHED = ("sha-48d76f3", "sha-7dd9f22", "sha-09a15db", "sha-d35e356", "sha-423c2c9", "sha-baaaa5a", "sha-3f7baca", "sha-d83d976",
               "sha-cde9c26", "sha-5bf7494", "sha-5a6e1d8", "sha-7b88cdf", "sha-f3778e4", "sha-ebc212a", "sha-a952d6e", "sha-46199f0",
               "sha-1928ed2", "sha-85080de", "sha-d276a97", "sha-328e158", "sha-13586eb", "sha-54a7422",
               "sha-887ae36", "sha-ca78a62", "sha-e4d2584", "sha-3dcd846", "sha-9861a1d", "sha-6f1f327")
for name, text, forbidden in (
    (".env.example", uncomment(env), UNPUBLISHED),
    ("docker-compose.yml", compose, UNPUBLISHED),
    ("scripts/setup.sh", uncomment(setup), ("sha-7dd9f22",)),
):
    for tag in forbidden:
        if tag in text:
            errors.append(f"{name} still pins unpublished {tag}")

required_env = (
    ("TETRIX_IMAGE_TAG=sha-a216145", "TETRIX_IMAGE_TAG"),
    ("KEYCLOAK_IMAGE_TAG=sha-e806e2c", "KEYCLOAK_IMAGE_TAG"),
    ("FRONTEND_IMAGE_TAG=sha-f5080c6", "FRONTEND_IMAGE_TAG"),
    ("AUDIT_LOGS_IMAGE_TAG=sha-3bc85c6", "AUDIT_LOGS_IMAGE_TAG"),
    ("COLLECTORS_IMAGE_TAG=sha-517362a", "COLLECTORS_IMAGE_TAG"),
    ("PACK_RUNNER_IMAGE_TAG=sha-517362a", "PACK_RUNNER_IMAGE_TAG"),
    ("ADMIN_API_IMAGE_TAG=sha-a9c3869", "ADMIN_API_IMAGE_TAG"),
    ("LICENSING_IMAGE_TAG=sha-a9c3869", "LICENSING_IMAGE_TAG"),
    ("UPDATER_IMAGE_TAG=sha-a9c3869", "UPDATER_IMAGE_TAG"),
    ("GATEWAY_IMAGE_TAG=sha-22775f2", "GATEWAY_IMAGE_TAG"),
)
for needle, label in required_env:
    if needle not in env:
        errors.append(f".env.example must pin {needle} (Helm 1.1.55)")

# Collectors and the pack runner are two images built from one tetrix-collectors commit, so they
# share a tag. Each gets its own needle: a future release may publish one without the other, and a
# single shared needle would pass while only one of them had moved.
required_compose = (
    (":-sha-a216145}", "daemon/remote"),
    (":-sha-e806e2c}", "iam"),
    ("${FRONTEND_IMAGE_TAG:-sha-f5080c6}", "frontend"),
    (":-sha-3bc85c6}", "audit-logs"),
    ("${COLLECTORS_IMAGE_TAG:-sha-517362a}", "collectors"),
    ("${PACK_RUNNER_IMAGE_TAG:-sha-517362a}", "pack-runner"),
    (":-sha-a9c3869}", "admin-api/licensing/updater"),
    (":-sha-22775f2}", "gateway"),
)
for needle, label in required_compose:
    if needle not in compose:
        errors.append(f"docker-compose.yml must default {label} to {needle}")

# One pin set: every first-party `${X_IMAGE_TAG:-sha-…}` default in compose and every active
# `X_IMAGE_TAG=sha-…` line in .env.example must be the tag required above. A stale default
# left on a second service (the collectors image appears on ten) would otherwise pass the
# presence checks.
expected = {label: needle.split("=", 1)[1] for needle, label in required_env}
for var, tag in re.findall(r"\$\{([A-Z_]+_IMAGE_TAG):-(sha-[0-9a-f]+)\}", compose):
    if var in expected and tag != expected[var]:
        errors.append(f"docker-compose.yml defaults {var} to {tag}, not {expected[var]}")
for var, tag in re.findall(r"^([A-Z_]+_IMAGE_TAG)=(sha-[0-9a-f]+)\s*$", uncomment(env), re.M):
    if var in expected and tag != expected[var]:
        errors.append(f".env.example pins {var}={tag}, not {expected[var]}")

# setup.sh's CA-bundle fallback must be the same daemon tag as compose.
if "TETRIX_IMAGE_TAG:-sha-a216145" not in setup:
    errors.append("scripts/setup.sh must fall back to the compose daemon pin sha-a216145")

login_active = uncomment(login)
if "pull --quiet" in login_active or "pull -q" in login_active:
    errors.append(
        "scripts/registry-login.sh passes --quiet/-q; "
        "Docker 29 without compose-v2 treats that as a global docker flag"
    )
if "docker-compose-v2" not in setup and "docker compose version" not in setup:
    errors.append(
        "scripts/setup.sh must ensure the compose v2 plugin "
        "(docker compose version / docker-compose-v2) before compose up"
    )

if errors:
    for e in errors:
        print(f"FAIL: {e}", file=sys.stderr)
    raise SystemExit(1)
print("ok")
PY

if [[ "$fail" -eq 0 ]]; then
  ok "public compose pins match Helm 1.1.55 pins, each published, and does not pass --quiet"
fi
exit "$fail"
