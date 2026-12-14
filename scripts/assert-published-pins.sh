#!/usr/bin/env bash
# Guest / public compose must not pin unpublished first-party tags.
#
# A customer install's 0.8.41 lock wanted tetrix-licensing:sha-48d76f3 (amd64 child
# sha256:8b99820c… moved → MANIFEST_UNKNOWN) and tetrixaidb{,-remote}:sha-7dd9f22
# (also unpublished on GHCR). sha-48d76f3 resolves again, but not to the bytes that
# lock recorded, so it stays forbidden. Current pins match Helm 1.1.44, unchanged from Helm 1.1.43, which moves every first-party
# image except audit-logs to its repository's main, the merge that makes the product show Metafour,
# and puts the admin-api/licensing/updater trio on one build again in Compose and Helm. The pins
# (daemon/remote sha-a74f7f2 is tetrix-ee main a74f7f2, the merge of #294, Docker Build & Push run
# 48918109356 (GHCR index sha256:8f508667cf5e / sha256:2297549a0a27); collectors sha-95feaf4 is
# tetrix-collectors main 95feaf41, the merge of #1776, publish-image run 49021468018, still baking the
# cli-v0.6.8 CLI (GHCR index sha256:2370d22ff756), no migration — the control-plane schema stays at
# 0052_sandbox_refusal_counts; the pack runner sha-95feaf4 is the same merge, publish-pack-runner-image
# run 49021468062 (GHCR index sha256:b23f78f442d1); front-end sha-96feadf is front-end main 96feadf, the
# merge of #396, publish-image run 49019541467 (GHCR index sha256:a61b362280f8); gateway sha-4f6a881 is
# gateway main 4f6a881, the merge of #64, Docker Build & Push run 48911481341 (GHCR index
# sha256:1747859c6104); iam sha-db795cb is tetrix-iam master db795cb, the merge of #74, Keycloak 26.8.1
# as before, publish-image run 48912236629 (GHCR index sha256:2c818fb3dcf0); the admin-api trio
# sha-6dcaaea is tetrix-admin-api main 6dcaaea, the merge of #220, images run 48913119491; audit-logs
# sha-3bc85c6 is tetrix-audit-logs main 3bc85c6, the merge of #50 (with #49, the service filter that
# matches either product name, which the collectors and admin-api pins above need: they write
# metafour-* source_service names); sha-3f7baca and sha-d83d976 were gateway builds cancelled before
# they pushed, so they stay forbidden; each tag resolved on ghcr.io/deskree-inc for linux/amd64 +
# linux/arm64):
#   daemon/remote      sha-a74f7f2
#   licensing/updater  sha-6dcaaea  (do not republish 8b99820c)
#   collectors         sha-95feaf4
#   pack-runner        sha-95feaf4
#   frontend           sha-96feadf
#   iam                sha-db795cb
#   admin-api          sha-6dcaaea
#   audit-logs         sha-3bc85c6
#   gateway            sha-4f6a881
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
UNPUBLISHED = ("sha-48d76f3", "sha-7dd9f22", "sha-09a15db", "sha-d35e356", "sha-423c2c9", "sha-baaaa5a", "sha-3f7baca", "sha-d83d976",
               "sha-cde9c26", "sha-5bf7494", "sha-5a6e1d8", "sha-7b88cdf", "sha-f3778e4", "sha-ebc212a", "sha-a952d6e", "sha-46199f0",
               "sha-1928ed2")
for name, text, forbidden in (
    (".env.example", uncomment(env), UNPUBLISHED),
    ("docker-compose.yml", compose, UNPUBLISHED),
    ("scripts/setup.sh", uncomment(setup), ("sha-7dd9f22",)),
):
    for tag in forbidden:
        if tag in text:
            errors.append(f"{name} still pins unpublished {tag}")

required_env = (
    ("TETRIX_IMAGE_TAG=sha-a74f7f2", "TETRIX_IMAGE_TAG"),
    ("KEYCLOAK_IMAGE_TAG=sha-db795cb", "KEYCLOAK_IMAGE_TAG"),
    ("FRONTEND_IMAGE_TAG=sha-96feadf", "FRONTEND_IMAGE_TAG"),
    ("AUDIT_LOGS_IMAGE_TAG=sha-3bc85c6", "AUDIT_LOGS_IMAGE_TAG"),
    ("COLLECTORS_IMAGE_TAG=sha-95feaf4", "COLLECTORS_IMAGE_TAG"),
    ("PACK_RUNNER_IMAGE_TAG=sha-95feaf4", "PACK_RUNNER_IMAGE_TAG"),
    ("ADMIN_API_IMAGE_TAG=sha-6dcaaea", "ADMIN_API_IMAGE_TAG"),
    ("LICENSING_IMAGE_TAG=sha-6dcaaea", "LICENSING_IMAGE_TAG"),
    ("UPDATER_IMAGE_TAG=sha-6dcaaea", "UPDATER_IMAGE_TAG"),
    ("GATEWAY_IMAGE_TAG=sha-4f6a881", "GATEWAY_IMAGE_TAG"),
)
for needle, label in required_env:
    if needle not in env:
        errors.append(f".env.example must pin {needle} (Helm 1.1.44)")

# Collectors and the pack runner are two images built from one tetrix-collectors commit, so they
# share a tag. Each gets its own needle: a future release may publish one without the other, and a
# single shared needle would pass while only one of them had moved.
required_compose = (
    (":-sha-a74f7f2}", "daemon/remote"),
    (":-sha-db795cb}", "iam"),
    ("${FRONTEND_IMAGE_TAG:-sha-96feadf}", "frontend"),
    (":-sha-3bc85c6}", "audit-logs"),
    ("${COLLECTORS_IMAGE_TAG:-sha-95feaf4}", "collectors"),
    ("${PACK_RUNNER_IMAGE_TAG:-sha-95feaf4}", "pack-runner"),
    (":-sha-6dcaaea}", "admin-api/licensing/updater"),
    (":-sha-4f6a881}", "gateway"),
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
if "TETRIX_IMAGE_TAG:-sha-a74f7f2" not in setup:
    errors.append("scripts/setup.sh must fall back to the compose daemon pin sha-a74f7f2")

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
  ok "public compose pins match Helm 1.1.44 published tags and does not pass --quiet"
fi
exit "$fail"
