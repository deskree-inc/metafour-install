# Metafour Enterprise installers

Public installers for **Metafour Enterprise**: Docker Compose (this repository)
and Helm via a published OCI chart. You do **not** need access to any other
Deskree GitHub repository.

Latest published release: **1.1.54**
([GitHub Release](https://github.com/deskree-inc/metafour-install/releases/tag/v1.1.54)), with
Helm chart 1.1.54.

This tree is 1.1.55, which is not published yet and matches Helm chart 1.1.55. No new settings are
required. In 1.1.55:

- **Images:** none change. Every image stays on the 1.1.52 pin.
- **What changes:** on Helm, the daily Vault token renewal added in 1.1.54 now waits until it can
  reach Vault. It could give up too early and miss that day's renewal. Docker Compose is not
  affected and has no other change.
- **Migration:** none.
- **Rollback to 1.1.54:** supported.

1.1.54 (published) matches Helm chart 1.1.54. There is no 1.1.53
release: its one change is part of 1.1.54. No new settings are required. In 1.1.54:

- **Images:** none change. Every image stays on the 1.1.52 pin.
- **What changes:** syncs no longer stop on an install that has not been updated for 32 days. The
  collectors read your source credentials with three Vault tokens that expire 32 days after their
  last renewal, and only an install or update renewed them. The `vault-unseal` service now renews
  them once a day (on Helm, a daily CronJob does). Nothing restarts when it does.
- **If your syncs already fail with "could not read this connection's credential from the secret
  store (Forbidden)":** the tokens have expired. Updating replaces them. On Compose, run
  `scripts/setup.sh`; on Helm, run `helm upgrade`.
- **Migration:** none.
- **Rollback to 1.1.52:** supported. The tokens then last 32 days from their last renewal.

1.1.52 (published) matches Helm chart 1.1.52. No new settings are required. In 1.1.52:

- **Images:** daemon and remote `sha-a216145` (were `sha-39c189d`); collectors and pack runner
  `sha-517362a` (were `sha-704f0bc`); front-end `sha-f5080c6` (was `sha-ea9681f`). Every other image
  stays on the 1.1.51 pin, already its newest published build.
- **What changes:** the daemon's first start on a new install can no longer fail with a Postgres
  deadlock. The Claude Code command on the MCP setup page now runs when pasted into zsh, the macOS
  default. The step that links your data sources should need less memory when most links are already
  stored. If you give the collectors worker a memory limit and that step is certain not to fit in
  it, the sync now fails with a reason and the limit to set, before it is killed. A sync that has
  just finished is no longer sometimes recorded as failed and run again. Stopping a sync at the
  moment it ends keeps how it ended.
- **Migration:** none.
- **Rollback to 1.1.51:** supported. No migration and no new setting, so rolling back needs no data
  step.

1.1.51 (published) matches Helm chart 1.1.51. No new settings are required. In 1.1.51:

- **Images:** collectors and pack runner `sha-704f0bc` (were `sha-e5ccfa0`); front-end
  `sha-ea9681f` (was `sha-edf720a`). Every other image stays on the 1.1.50 pin, already its newest
  published build.
- **What changes:** agent setup now uses the name Metafour: the setup snippets call the MCP server
  `metafour`, and the agent instructions ask for a `Metafour-Session` commit trailer. With the new
  command-line tool, `metafour agents init` replaces the `tetrix` entry it wrote before. The setup
  page's snippets do not: add `metafour`, sign in to it once, then delete the old `tetrix` entry if
  it points to the same server. The command-line indexer inside collectors is updated, without
  re-indexing your code. A data source with a very long instance ID can now be connected. Alert
  rules from a Kubernetes connection whose cluster ID is an Azure AKS resource ID now carry the
  cluster's name.
- **Migration:** none.
- **Rollback to 1.1.50:** supported. No migration and no new setting, so rolling back needs no data
  step.

1.1.50 (published) matches Helm chart 1.1.50. In 1.1.50:

- **Images:** daemon and remote `sha-39c189d` (were `sha-3bcf391`); collectors and pack runner
  `sha-e5ccfa0` (were `sha-7f0bc3b`). Every other image stays on the 1.1.49 pin, already its newest
  published build.
- **What changes:** a slow Meilisearch no longer fails a sync. When a keyword write's search task
  is still queued at the end of the daemon's wait, the write is accepted and the daemon confirms
  it in the background, re-sending it if needed. A call waits when more than
  `MEILI_MAX_UNCONFIRMED_DOCUMENTS` writes are unconfirmed (optional, 5,000 by default). A daemon
  restart no longer fails the syncs that were running or counts against their connections. Triage
  warns when Meilisearch is backlogged and says syncs don't fail on it.
- **Migration:** the daemon adds one table (`keyword_pending_writes`) when it starts. There is no
  step for you to run.
- **Rollback to 1.1.49:** supported. The 1.1.49 daemon ignores the new table, so rolling back needs
  no data step.

1.1.49 (published) matches Helm chart 1.1.49. It moves the daemon and remote to `sha-3bcf391` and
collectors and the pack runner to `sha-7f0bc3b`: the daemon no longer reprocesses an unchanged
keyword index at every start, and collectors fix three sync bugs. If you run your own Meilisearch
with a scoped API key, that key needs `indexes.get`, `settings.get` and `tasks.get`. The installer's
messages and docs say Metafour.

1.1.48 (published) matches Helm chart 1.1.48 and replaces 1.1.47. It ships the same images as
1.1.47; no pin moves. The Helm chart's publish gate now logs in to Docker Hub first, so the chart
can be published. No migration, no new settings, no permission changes.

1.1.47 (published for Docker Compose only) moves every first-party image with a newer published
build to that build. No migration, no new settings, no permission changes. In 1.1.47:

- **Images:** daemon and remote `sha-e9aa591` (was `sha-a88b3c3`); collectors and pack runner
  `sha-83d2082` (was `sha-95feaf4`); front-end `sha-edf720a` (was `sha-d016363`); gateway
  `sha-22775f2` (was `sha-5dc0e64`); Keycloak `sha-e806e2c` (was `sha-0eb7bd5`, the same Keycloak
  26.8.1 and sign-in theme); admin-api, licensing and updater `sha-a9c3869` (were `sha-6dcaaea`).
  The audit log service stays on `sha-3bc85c6`, already its newest build.
- **What changes:** collectors fix four sync bugs. A first sync resumes after an interruption. A
  webhook that arrives during a pending full sync keeps it a full sync. Stopping a run keeps the
  syncs waiting behind it. A stale queue message is picked up by one worker only. The other images
  run the same code as before; only docs, CI and image labels changed.
- **Rollback to 1.1.46:** supported. No migration and no new setting, so rolling back needs no data
  step.

1.1.46 (published) matches Helm chart 1.1.46 and changes no image: every first-party pin is the one
1.1.45 ships. No migration, no new settings, no permission changes. In 1.1.46:

- **`download.sh --dev-main`:** it no longer depends on the name of the top folder in the branch
  archive it downloads, and it exits with an error instead of printing "Ready" when the archive has
  no `docker-compose.yml`.
- **Rollback to 1.1.45:** supported. Nothing in 1.1.46 touches your data, so rolling back needs no
  data step.

1.1.45 (published) matches Helm chart 1.1.45 and moves five first-party images
in Docker Compose and Helm to the newest build each repository has published. Nothing you see
changes. No migration, no new settings, no permission changes. In 1.1.45:

- **Images:** daemon and remote `sha-a88b3c3` (was `sha-a74f7f2`); Keycloak `sha-0eb7bd5` (was
  `sha-db795cb`, the same Keycloak 26.8.1 and sign-in theme); front-end `sha-d016363` (was
  `sha-96feadf`); gateway `sha-5dc0e64` (was `sha-4f6a881`). Admin-api, licensing and updater stay
  on `sha-6dcaaea`, because the newer `sha-d276a97` build changes only CI and was never pushed to
  Docker Hub. Collectors and pack runner stay on `sha-95feaf4` and the audit log service on
  `sha-3bc85c6`.
- **What changes:** the Keycloak, front-end and gateway images are the same code rebuilt;
  only how they are published changed. The daemon image adds a `metafouraidb` name for the daemon
  binary (the container still starts `tetrixaidb`) and serves every metric under both its
  `tetrixaidb_*` and `metafouraidb_*` name, as before.
- **Rollback to 1.1.44:** supported. The daemon and remote have code changes in 1.1.45, but no migration and no new setting, so rolling back needs no data step.

1.1.44 (published) matches Helm chart 1.1.44. On Helm, the platform's services take their
Metafour names. Docker Compose does not change: every image, setting and file is the one 1.1.43
shipped. No migration, no new settings, no change to what any service is allowed to do. In 1.1.44:

- **Helm: services have new names.** The platform's stateless services now run as
  `metafour-<component>`, for example `metafour-gateway`, `metafour-admin-api`, `metafour-frontend`,
  `metafour-collectors-api` and `metafour-collectors-mcp`. Their Deployments, CronJobs, setup Jobs,
  network policies and the roles they use move with them.
- **Helm: old service names keep working.** Every service you can connect to answers under both its
  old name (`<release>-tetrixaidb-<component>`) and its new one, so anything that reaches the
  platform by the old name, inside or outside the cluster, keeps working unchanged. The old names
  stay for at least six months, and will only be removed after 30 days' notice. The optional Logto
  service, off by default, is the exception: it answers only under its new name.
- **Helm: your data and stored settings do not move.** Databases, their volumes, every stored
  secret, the updater and licensing services, and the services that must never run twice keep the
  names they have today. Container images keep their current names.
- **Helm: update your own tooling that names a workload.** Alerts and dashboards keyed on a
  Deployment or pod name, `kubectl` commands in runbooks, and any autoscaler or admission-policy
  exception you added for one Deployment must use the new name after this update (`<release>` is
  your Helm release, usually `tetrix`):

  | Old name | New name |
  |---|---|
  | `<release>-tetrixaidb-admin-api` | `metafour-admin-api` |
  | `<release>-tetrixaidb-audit-logs` | `metafour-audit-logs` |
  | `<release>-tetrixaidb-collectors-api` | `metafour-collectors-api` |
  | `<release>-tetrixaidb-collectors-mcp` | `metafour-collectors-mcp` |
  | `<release>-tetrixaidb-collectors-worker` | `metafour-collectors-worker` |
  | `<release>-tetrixaidb-collectors-pack-runner` | `metafour-collectors-pack-runner` |
  | `<release>-tetrixaidb-collectors-pack-egress` | `metafour-collectors-pack-egress` |
  | `<release>-tetrixaidb-frontend` | `metafour-frontend` |
  | `<release>-tetrixaidb-gateway` | `metafour-gateway` |
  | `<release>-tetrixaidb-remote` | `metafour-remote` |
  | `<release>-tetrixaidb-audit-logs-retention` (CronJob) | `metafour-audit-logs-retention` |
  | `<release>-tetrixaidb-keycloak-dcr-scope-repair` (CronJob) | `metafour-keycloak-dcr-scope-repair` |

  The six setup Jobs that run during an install or update move the same way: `audit-logs-migrate`,
  `collectors-migrate`, `keycloak-owner-org-sync`, `keycloak-provision`, `licensing-migrate` and
  `vault-init` now run as `metafour-<name>`. The daemon, the databases, the updater, the licensing
  service and the other collectors components keep their names. With `collectors.runJobs` on, the
  run-job launcher and its ConfigMap move too. Because the new names do not include the Helm release
  name, run one release per namespace. An install that sets `fullnameOverride` keeps its own names.
- **Helm: requires 1.1.42 first.** Updating to 1.1.44 works only from 1.1.42 or later; new installs
  are not affected. On an older version the updater offers 1.1.42 first, then this release. A direct
  `helm upgrade` from an older version is refused with a message that asks for the bridge release
  (1.1.42) first, and nothing is changed. Preview an upgrade with `helm upgrade --dry-run=server`: a
  client-side preview (`helm template --is-upgrade`, a plain `--dry-run` or helm-diff) can't read
  the marker that the 1.1.42 update left in the cluster, and is refused the same way.
- **Helm: brief overlap.** Each renamed service starts under its new name before the old copy is
  removed, so for a moment both run together. The services that must never run twice are not
  renamed. No manual step is needed: take the update from the Platform page as usual.
- **Rollback to 1.1.43:** supported. The services return to their old names.
- **Docker Compose:** nothing changes from 1.1.43.

1.1.43 (published) matches Helm chart 1.1.43. Tetrix is now Metafour: the product shows the new
name, and nothing changes in how you use it or how anything connects to it. It updates every
first-party service image in Docker Compose and Helm. No migration, no new settings, no permission
changes. No manual steps are needed. In 1.1.43:

- **Metafour in the app, sign-in page and emails.** The web app, the sign-in page, in-app help,
  the emails the platform sends and its API descriptions say Metafour. Downloads such as the audit
  log export are named `metafour-…`. You stay signed in through the update.
- **Nothing you set up changes.** URLs and hostnames, the sign-in realm (`tetrix`), client IDs, API
  keys, the MCP server key (`tetrix`) and existing integrations and agent setups keep working as
  they are. Your data, users and settings stay as they are. The `tetrix` CLI you have keeps
  working.
- **Audit log:** events written from now on carry `metafour-collectors-api` and
  `metafour-admin-api` as their service. Filtering by either the old or the new name finds both.
- **Helm:** updating from 1.1.28 or later is supported. The platform updater updates itself during
  the update, and services restart as with every release. The chart sets the sign-in page's theme
  to Metafour and changes the word Tetrix to Metafour in the realm's display name, consent text and
  email sender name; a sender name without that word is kept as it is.
- **Docker Compose:** the sign-in page shows Metafour. On an existing install, the realm's display
  name (the browser tab reads "Sign in to Tetrix") and the MCP consent text keep saying Tetrix; you
  can change them in the Keycloak admin console under Realm settings > General and under Client
  scopes > `res:mcp`. Keycloak's own emails (password setup and reset) keep the sender name in
  `KEYCLOAK_SMTP_FROM_NAME`; older `.env` files set `Tetrix Cloud`, so change it there if you want
  those emails to say Metafour. New installs say Metafour everywhere.
- **Rollback to 1.1.42:** supported. Afterwards a Helm install's sign-in page uses Keycloak's
  standard design until you update to 1.1.43 again. To restore the earlier design without
  updating, set **Login theme** to `tetrix` under **Realm settings > Themes** in the Keycloak admin
  console. Audit events written under a `metafour-…` service name while on 1.1.43 show only when no
  service filter is set.
- **Images:** daemon and remote `sha-a74f7f2` (was `sha-c97172b`); collectors and pack runner
  `sha-95feaf4` (was `sha-6163252`); front-end `sha-96feadf` (was `sha-02d1f72`); gateway
  `sha-4f6a881` (was `sha-0d55284`); Keycloak `sha-db795cb` (was `sha-04b1e55`, the same Keycloak
  26.8.1); admin-api, licensing and updater `sha-6dcaaea` (were `sha-349d602`; Helm's updater was
  `sha-a4419ad`); audit log service `sha-3bc85c6` (was `sha-2a150cc`).

1.1.42 (published) matches Helm chart 1.1.42, a maintenance release that prepared installs for an
upcoming update. Every Docker Compose image pin is exactly the one 1.1.41 shipped, and so are the
compose file and every script a customer runs. No migration, no new settings, no permission changes.
In 1.1.42:

- **Helm: the in-app updater is ready for the next release.** Updating to 1.1.42 installs a newer
  platform updater (`sha-a4419ad`, was `sha-17c99cc`) and records a small marker that the next
  release checks before it updates your install. Install 1.1.42 before that release arrives;
  updating from 1.1.28 or later is supported. The updater updates itself during the update. The
  chart adds one ConfigMap, `<release>-name-family`, and a metadata label on each chart object. No
  object is renamed or recreated. Every other image is unchanged from 1.1.41.
- **Helm: clearer chart comments.** Comments in the chart's values and templates were rewritten in
  plain language. No setting or default changed.
- **Helm rollback:** rolling back to 1.1.41 removes the marker again, and the next release will ask
  you to update to 1.1.42 first.
- **Docker Compose:** no image changes.

1.1.41 (published) matches Helm chart 1.1.41, a maintenance release that prepared installs for an
upcoming update. Every Docker Compose image pin is exactly the one 1.1.40 shipped. No migration, no
new settings, no permission changes. In 1.1.41:

- **Helm: the in-app updater is ready for the next release.** Updating to 1.1.41 installs a newer
  platform updater (`sha-17c99cc`, was `sha-349d602`), which the next release needs to update an
  install in place. Install 1.1.41 before that release arrives; updating from 1.1.28 or later is
  supported. The updater updates itself during the update. Every other image is unchanged from
  1.1.40.
- **Tetrix Cloud: steadier pack connections.** The proxy that carries pack network traffic on
  Tetrix Cloud VMs now has CPU and memory limits sized to the plan, like every other service. It
  restarts during the update, so a pack running at that moment loses its open connections for up
  to 30 seconds.
- **Docker Compose:** no image changes.

1.1.40 (published) matches Helm chart 1.1.40 and moves the daemon/remote to `sha-c97172b` and the
collectors and pack runner to `sha-6163252`. No migration; two new optional daemon env keys. In
1.1.40:

- **Syncs no longer stall on the search index as it grows.** The keyword index (Meilisearch) made
  every metadata key filterable and kept facet search on, so each write rebuilt a filter table per
  key, and a write took longer the bigger the index got. On a large install, writes reached the
  daemon's 30 s wait and every sync failed. The daemon now makes only `type`, `origin_type`,
  `org_id`, `category_ids` and the metadata keys in `MEILI_FILTERABLE_METADATA_KEYS` filterable
  (default `provider,service,region,language,file,natural_key`), turns facet search off, and waits
  up to `MEILI_TASK_TIMEOUT` (default 120 s) for a write. A filter on any other metadata key is
  applied to the hits after the search: best-effort on keyword search, exact on vector search and
  in `list_entities` (tetrix-ee#269).
- **The code index writes in slices and retries a slow write as a slice.** It used to fall back to
  one write per item when the search index was slow; it now retries the 50-item slice with
  back-off and splits it only to isolate a bad item (tetrix-collectors#1727).
- **Upgrade note:** the new daemon's first start changes the search index settings, so
  Meilisearch rebuilds the index once and holds writes until it finishes. Measured at about one
  minute for 69k entities. Upgrade the daemon and the collectors together, as this release does.
- **Helm only:** the bundled Meilisearch memory limit is 4Gi (was 2Gi), so its cache can hold a
  large index. This Compose bundle sets no memory limit on Meilisearch.

1.1.39 (published) matches Helm chart 1.1.39 and keeps every first-party image pin 1.1.38 shipped:
no image had a newer runtime build. No migration; one new optional `.env` key,
`COMPOSE_PROJECT_NAME`. In 1.1.39:

- **A failed first vault setup no longer loses the vault's keys.** `vault operator init` returns
  the only copy of the unseal key and root token. `vault-init.sh` used to hold them until the end
  of its run, so a failure in between (in Kubernetes, a DNS lookup on a new cluster) left a vault
  nobody could unseal, and every retry stopped at "initialized outside this stack". The keys are
  now written to `vault.env` right after init, and a re-run reads them back. The Helm chart gets
  the same fix in its vault-init Job.
- **`setup.sh`** checks for `envsubst` before it changes anything, refuses a new install that
  would share another install's Docker volumes (set `COMPOSE_PROJECT_NAME` to run two side by
  side), and no longer prints "Stack is starting" when `docker compose up -d` failed, for example
  on an image pull. The 0.9.x object-store refusal says how to get the migration tool.
- **`download.sh --latest`** installs the newest release without a version or checksum.

1.1.38 (published) matches Helm chart 1.1.38 and is a Helm-only fix. Every first-party image pin
is exactly the one 1.1.37 shipped, and so are the compose file, the env and every script a
customer runs. Only `VERSION` and these notes differ, so that the two installers keep one shared
number. There is no migration and no new env. In 1.1.38:

- **A Helm install with many settings switched on can be upgraded again.** Helm stores one release
  as `base64(gzip(json(release)))` in a single Kubernetes Secret, and Kubernetes caps a Secret's
  data at 1,048,576 bytes. Chart 1.1.37 crossed that cap, and `helm upgrade` refused with
  `Secret "sh.helm.release.v1.<release>.vNNN" is invalid: data: Too long` — the install could not
  be moved at all. Chart 1.1.38 stops packaging seven files no template reads (Python bytecode
  caches, a live-proof script, a CI-only deploy helper and the three local-development values
  overlays). On the worst-case values profile that takes the stored release from 1,064,330 bytes,
  measured on the published 1.1.37 chart, down to 990,062, and two new CI gates keep it under
  budget. **Docker Compose installs were never affected**: Compose keeps no release Secret.

In 1.1.37 (published), which moved the collectors and the pack runner to `sha-1361407` and the
front-end to `sha-02d1f72`:

- **A pack runner no longer exits 3 and restarts after a create session** (tetrix-collectors#1692,
  fixing #1684). After a create session's final validate the collectors API hangs up, the peer
  resets the connection, and the runner's recycle check mistook its own connection for a descriptor
  the pack had leaked. Nothing was leaked, but the pool lost a runner each time. This bundle dials
  the runner directly, so it was affected.
- **A healthy sync is no longer refused `sandbox_limit: disk`** (#1685, fixing #1683). The
  `/scratch` check read a pack process whose `/proc` file-descriptor table the kernel briefly hides
  as a full disk. It now re-reads it; a process that stays unreadable is still refused.
- **A failed recycle `fds` check names each unexplained descriptor** — kind, state and port, never
  a path or a peer address (#1687) — so the next occurrence can be diagnosed from the log.
- **A late probe pass is audited** (#1677): a probe that outruns its 30 s wait and comes back a
  pass over a `pending` or `failed` one now emits the same `source_pack.updated` event as the
  in-request lift. The verdict was already recorded; only the audit was missing.
- **Add data source offers a pack that declares no auth mode** (tetrix-front-end#386,
  tetrix-collectors#1679). The picker hid any catalog entry with an empty `auth_modes`, so a pack
  built with the SDK could be added and never offered. #1680 is the SDK half: the scaffold names a
  mode and the manifest reference documents the field.
- **`fence_absent` now reads as a prerequisite, not a raw reason** (tetrix-front-end#387,
  tetrix-collectors#1682). A pack card and a deferred run say the pack cannot be checked or run
  until the runner's network fence holds. On this Compose bundle that fence is the `pack-sandbox`
  network plus the egress proxy's deny list, which now names every service in `docker-compose.yml`
  instead of a short list, so an outside pack cannot reach one of them by its container address
  (tetrix-collectors#1675).

In 1.1.36 (published), which moved the collectors to `sha-fe43ac0` and the front-end to
`sha-5bf8eb4` and added two services, the pack runner pool (`tetrix-pack-runner:sha-fe43ac0`) and
its egress proxy:

- **Outside data-source packs** (collectors `sha-fe43ac0` with front-end `sha-5bf8eb4`): an admin can
  add a pack that Tetrix did not write from a registry address, under Sources > Manage sources, after
  a sideload warning, and later update or remove it. Every surface that shows its source marks it as
  an outside pack (tetrix-collectors#1673, tetrix-front-end#385).
- **Two new services.** `collectors-pack-runner` (two replicas) is the only place an outside pack's
  code runs. It has no secret, no volume and no route out: it sits only on `pack-sandbox`, a new
  internal Docker network. `collectors-pack-egress` runs the collectors image and is a runner's only
  way out, through a `CONNECT` proxy that checks each tunnel with `collectors-api` and refuses the
  bundle's own services. `collectors-api`, `collectors-worker` and `collectors-healthcheck` join
  `pack-sandbox` to reach the runners. A runner's DNS points at 127.0.0.1, so it resolves no name
  of its own.
- **Migrations** (run by `collectors-migrate`, additive, no backfill): `0050_source_pack_record`,
  `0051_pack_leases` and `0052_sandbox_refusal_counts`. Downgrading below `0050` refuses while an
  outside pack exists, and below `0051` while a webhook delivery is still pending.
- **New env:** none to set. `PACK_RUNNER_IMAGE_TAG` pins the runner like the other image tags. In
  `customer_mirror` mode (`TETRIX_REGISTRY_MODE`) the collectors read outside packs only from the
  mirror in `TETRIX_IMAGE_ORIGIN`; set both together. The baked `tetrix index` CLI stays `cli-v0.6.8`.

In 1.1.35 (published), which moved the collectors to `sha-89ea7fa` and the front-end to
`sha-339f465`, the data-source packs release-one close-out:

- **Collectors `sha-89ea7fa`:** a config-only edit that switches a connection's auth mode runs that
  mode's credential check (tetrix-collectors#1540). A webhook delivery for a connection whose pack is
  not loaded gets a 503 and the binding shows as degraded (#1541). Disconnecting a source deletes the
  webhook Tetrix registered on it (#1543). The image keeps only the Google discovery documents the
  packs use, about 110 MB smaller. The baked `tetrix index` CLI stays `cli-v0.6.8`. No migration, no
  new env.
- **Front-end `sha-339f465`:** blanking an optional field while editing a source clears it
  (tetrix-front-end#377), and the AWS External ID step validates the connection before it finishes
  (#379). Needs collectors `sha-89ea7fa` or newer.

In 1.1.34 (published), which moved the collectors to `sha-52b0d41`:

- **Collectors `sha-52b0d41`:** the baked `tetrix index` CLI is `cli-v0.6.8`. In a Vue or Svelte
  file, a `<script>` inside an attribute value no longer swallows or cuts the script block
  (tetrix-ee#259). A GitLab repo that the ingestion budget cut keeps its "raise the budget?"
  question even when the sync that cut it dies before asking: the next sync asks, once
  (tetrix-collectors#1549). No migration, no new env.

In 1.1.33 (published), which moved the collectors to `sha-41aaa36` and the daemon/remote to
`sha-fbd9dbe`:

- **Collectors `sha-41aaa36`:** the baked `tetrix index` CLI is `cli-v0.6.7`, which 1.1.32 meant to
  ship. It writes its coupling sidecars with `skipEmbedding`, so they are keyword-indexed and get no
  vector. The code is the same as `sha-fea66c8` plus a test-only fix. No migration, no new env.
- **Daemon/remote `sha-fbd9dbe`:** only the indexer's Vue/Svelte parser changes (tetrix-ee#259). No
  store migration, no new env.

In 1.1.32 (published), which moved the collectors to `sha-fea66c8`, the front-end to `sha-ce77f19`
and the daemon/remote to `sha-6f0578c`:

- **Data-source packs** (collectors `sha-fea66c8` with front-end `sha-ce77f19`): each source type
  (GitHub, AWS, Kubernetes, and so on) belongs to a pack. An admin can turn a pack off under Sources >
  Manage sources, which removes its sources from Add source. Every built-in pack is on after the
  upgrade, so nothing changes until an admin turns one off. Add source now builds its form, field
  help and pickers from the collectors catalog. **Migration `0049_source_packs`** (one new table,
  no backfill) runs in the migrate step. No new required env. The front-end needs this collectors
  build or newer; keep the two pins together.

- **Daemon/remote `sha-6f0578c`:** `INDEX` and `INDEX_BATCH` accept an optional per-item
  `skipEmbedding` (tetrix-ee#264): the row is keyword-indexed and gets no vector. A client that does
  not send it sees no change. No store migration, no new env.

- **Collectors `sha-fea66c8`** also carries everything in `sha-948ecb6`. Its baked `tetrix index` CLI
  is `cli-v0.6.6`, not `cli-v0.6.7` as first stated; 1.1.33 ships `cli-v0.6.7`:
  - **Code index, two repos at once:** a sync that re-indexes several repos now indexes two at a
    time by default, each on its own daemon connection. On a test install this ended indexing about
    20-30% sooner with peak memory unchanged.
  - **If a collectors container runs out of memory or disk after the upgrade** (two large repos
    indexed at once), set `CODE_INDEX_INDEX_CONCURRENCY=1` in `.env` and run
    `docker compose up -d` to go back to one at a time. On Helm (chart 1.1.32) the same setting is
    `collectors.worker.indexConcurrency: "1"`.

In 1.1.31 (published), which moved the collectors to `sha-975a9f6`, the daemon/remote to
`sha-f3f773c` (tetrix-ee main `f3f773c`) and the gateway to `sha-0d55284`:

- **Collectors `sha-975a9f6`:**
  - **MCP org isolation:** on a multi-tenant install, an organization with no synced connection gets
    "no graph for this organization" instead of reads across every organization, and a by-id read of
    another organization's entity reads as not found.
  - **Findings API:** findings can be acknowledged, marked expected, resolved and reopened.
  - **Code index:** covers build/config, schema, web and docs files (secrets and data stay out),
    gates file rows on a content hash, and indexes repos in parallel. A dead daemon connection
    raises instead of dropping rows. The baked CLI is `cli-v0.6.6`.
  - **Diagnostics:** they read the daemon's Meilisearch task queue (a backlog is raised as
    `keyword_backlog`).
  - **Kubernetes:** all-namespace lists are paged.
  - **Meilisearch:** a pending-task timeout is retried on single writes too.
  - **GCP:** a finding for IAM grants to deleted principals.
  - **AWS:** every region is read.
  - **CronJobs:** a failed run is no longer reported as a crash loop.
  - **Kafka:** the prefix-deny fix 1.1.30 held back.
  - **Native indexer:** the collector-side attribution path is retired, so
    `CODE_NATIVE_SELF_ATTRIBUTE=0` is ignored and logged once.
  - **Coupling sidecars:** `tetrix index` is the only writer of the import/inheritance/type
    sidecars, so each edge has one id form. `CODE_NATIVE_EMIT_COUPLING_META=0` is now ignored and
    logged once. A one-time, automatic step deletes the old collector-written duplicates; it shows
    on the run row as `coupling_dedupe_deleted` / `coupling_dedupe_kept`. The first sync after the
    upgrade reads every indexed repo's symbols once for it (about 12 extra minutes for 14 repos);
    later syncs re-check only repos that still have kept rows.
  - **No migration** (the schema stays at `0048_findings_members_gin`). No new required env.
- **Daemon/remote `sha-f3f773c`:** `METRICS` reports the Meilisearch task queue and index numbers in
  an optional `backends` block (tetrix-ee#249), and the `tetrix index` CLI work since then. No store
  migration, no new env.
- **Gateway `sha-0d55284`:** the same source rebuilt (only CI changed, gateway#53).

In 1.1.30 (published):

- **Collectors `sha-7055373`:** the MCP snapshot tools say why a graph is missing (an organization
  with no connections, a build in progress, or a build that failed) instead of advising a sync, and
  queue one build when that helps. Also per-owner fair dequeue, faster MCP traversals, large-repo
  code indexing fixes, KMS key versions with an idle-key finding, test-to-code `covers` edges and
  Kafka topics. **Migrations `0047_finding_result_watermark` and `0048_findings_members_gin`**
  (additive, run by the migrate job). No new required env. `CODE_NATIVE_SELF_ATTRIBUTE` now
  defaults to `1`.
- **Daemon/remote `sha-d64b4c9`** (tetrix-ee#231): the native indexer resolves Rust `use` paths, so
  Rust imports become edges. No store migration, no new env.
- **Front-end `sha-1036d52`** (tetrix-front-end#355): a scaled-down workload reads "scaled down from
  N" from its expected replicas. Without those fields the wording is unchanged.

1.1.29 (never published on its own) moved the collectors to `sha-ba4a0b0` and Keycloak to 26.8.1
(`sha-04b1e55`):

- **Reliability:** the saga's stop check is bounded and fails open; persist re-sends a write the
  daemon marked retryable instead of failing the run; a drained run records why it was drained
  (pod, build, signal) and the next worker names the cause.
- **Visibility:** `connection_health` flags a source whose lifecycle read keeps timing out,
  `graph_summary` shows each running source's current step and progress, and the graph
  diagnostics report the snapshot's shard store and its refused whole reads.
- **Correctness:** retired entities no longer block or create edges in three resolvers;
  PagerDuty, incident.io, Vercel, Supabase, vSphere and GitLab no longer retire or erase data on a
  partial or failed read.
- **Security:** `save_session` refuses credential-shaped text in anything it shares with the org.
- **Migration `0046_whole_read_refusals`** (collectors): two nullable columns, no backfill. No new
  required env.

Keycloak `sha-7f0c138` → **`sha-04b1e55`** (26.7.3 → 26.8.1, tetrix-iam#64): the upstream DCR
scope fix (keycloak#50807; the SPI and the DCR repair loop stay, because requested write scopes are
still born optional) and the 26.7.4 to 26.8.1 security fixes. **Before you upgrade a Compose install
from 26.7.x:**

- **Dump the keycloak database.** The first start migrates it forward only, and a 26.7.3 server on
  a migrated database answers every identity-provider query with HTTP 500. `docker compose up` does
  not roll back, so keep a dump you can restore:
  `docker compose exec -T postgres pg_dump -U postgres -Fc keycloak > keycloak-before-26.8.1.dump`
  (the Helm chart makes this copy automatically).
- **Send a test email** (System → Email → Send test email). 26.8.1 refuses to send when StartTLS is
  on and the mail server does not offer it; 26.7.3 sent that mail in plaintext.
- Expect a short login outage while Keycloak restarts.

Every other pin is unchanged: gateway `sha-6fd804d`, audit-logs `sha-2a150cc`, and admin-api /
licensing / updater `sha-349d602`.

Earlier, 1.1.28 moved only the front-end, to `sha-8161019`: tetrix-front-end#346 (customer Platform update card for
owners/admins, support-only Observability, Settings copy, live support tickets, the overview
coverage map for every catalog connector) and #347 (support-ticket live updates). It is SPA only,
with no new env and no migration. 1.1.27's pins, unchanged then except the front-end:
daemon/remote `sha-89456c6`, collectors `sha-0c3bce5`, front-end `sha-8161019`,
gateway `sha-6fd804d`, iam `sha-7f0c138`, audit-logs `sha-2a150cc`, and
admin-api / licensing / updater `sha-349d602`. 1.1.27 unfreezes the graph snapshot on large
graphs. It also includes the Keycloak provisioning fixes that were numbered 1.1.26 and never
published on their own:

- **Collectors `sha-0c3bce5`** (the 1.1.26 collectors bundle, tetrix-collectors#1383, and the rest
  of `60087ad..763739e`):
  - the exported graph drops every edge whose endpoint is stale (#1368);
  - a build too large for one snapshot row is published as streamed shard rows instead of being
    refused, so a large graph's snapshot stops freezing (ADR-0111 9b-lite, #1346, #1360);
  - Explore reads the slim projection, so it works on those large builds too (#1379);
  - lifecycle bookkeeping, the GHE code index and writer batching fixes (#1365, #1364, #1363).
- **Migrations `0044_graph_snapshot_shards` and `0045_graph_snapshot_shards_vacuum`**
  (collectors): new tables and their autovacuum settings, no backfill. Nothing adds a required env
  var: `SNAPSHOT_SHARD_ABOVE_BYTES`, `SNAPSHOT_BUILD_MODE` and `READ_MODEL_BLOB_WRITE` are optional.
- **Daemon/remote `sha-89456c6` and gateway `sha-6fd804d`**: rebuilds of the same source (only CI
  changed: tetrix-ee#223, gateway#52).
- **Keycloak provisioning** (`chart-scripts/`, from Helm 1.1.26 and 1.1.27): the anonymous DCR
  allowed-scopes policy is written after the scopes it names exist, so a fresh install's first
  provisioning run no longer leaves MCP clients with HTTP 403. The anonymous client limit is
  managed (default 500), and a failed policy write is reported as `DCR-POLICY-FAILED`. The repair
  job can delete idle anonymous DCR clients (on by default: it stamps first, and deletes only after
  30 days idle).
- **Keycloak stayed on `sha-7f0c138`** (26.7.3) in 1.1.27; 26.8.1 arrives in 1.1.29.
- Front-end, audit-logs and the admin-api trio are unchanged.

From 1.1.25: the collectors migrate job applies `0044_graph_snapshot_shards` and
`0045_graph_snapshot_shards_vacuum`; no new required env.

Earlier, 1.1.25 moved the collectors to `sha-60087ad` (a large graph's snapshot stops exporting
`_search_text` and a refused rebuild is recorded and backed off; tetrix-collectors#1345, #1336,
#1338, #1337, #1349, with migration `0043_graph_snapshot_refusals`), the admin-api trio to
`sha-349d602` (tetrix-admin-api#196) and the front-end to `sha-fb128fa` (tetrix-front-end#342).

Earlier, 1.1.24 moved the admin-api trio to `sha-4658be2` (the updater dry-runs every object
through the cluster's admission policies before an update or a Recover, a release whose rollback a
policy refuses can be recovered by upgrading forward, and the updater checks its own account's
permissions; tetrix-admin-api#189–#194), the front-end to `sha-c2f1e10` (the Platform card shows
the release history, the stuck-release error, the admission check and the roll-forward recovery;
tetrix-front-end#333–#337) and the collectors to `sha-61ad14a` (the admin-only MCP triage reports
updates blocked by admission and the updater's readiness; tetrix-collectors#1318, #1319).

Earlier, 1.1.23 moved the collectors to `sha-19e9c7b` (the correlation read leaves `_raw` in
the daemon, collectors#1313; the admin-only `diagnostics_platform` MCP tool, #1315) and the
admin-api trio to `sha-5ea730e` (a failed in-app upgrade reports Helm's `Error:` line first,
admin-api#186). It also added the optional `PLATFORM_DIAGNOSTICS_TOKEN`, passed to admin-api and
collectors-mcp so the MCP can read the updater's evidence.

Earlier, 1.1.22 moved the collectors to `sha-3319b28` (a stale queue claim no longer
crash-loops the worker; the graph snapshot is built a page at a time) and the daemon/remote to
`sha-624356d` (the native code index `INDEX_BATCH` uses canonical entity ids).

Coming from 1.1.16 instead, the stack also applies
daemon migration `021_tetrix_support_role`, collectors `0042_inbox_processed_at` and
licensing `0004_inspection_window` on the next `up` (those came in 1.1.21). 1.1.21 added the
Tetrix support account (the `tetrix_support` role: an org admin for access, no seat; it
signs in to its org without two-factor sign-in). Only addresses in
`TETRIX_ADMIN_API_SUPPORT_EMAIL_DOMAINS` (optional, default `deskree.com`) or the
inspection's support email can hold it. The collectors worker has an opt-in run
executor (`WORKER_RUN_EXECUTOR`, default `inline`; see `.env.example`), and the Keycloak
provisioning scripts in `chart-scripts/` add the entitled `collector:admin` mapper on
the MCP scopes (`res:mcp`, `graph:read`) as well as `res:api`.

Cloud first-provision (`release_catalog`) may only approve a version that exists
as a **published GitHub Release in this repository**. Helm chart tags this repo
has not released (for example helm `v0.8.54`) are not catalog rows. Approval
lives in **Deskree Ops**: auto-approve (`/api/cron/approve-public-install`) or
Support › Releases › Approve. This public repo has no ingest/finalize secrets
and does not call helm `OPS_RELEASE_FINALIZE_TOKEN`. Cutting a new public tag
+ Release is what makes a new lock eligible.

---

## Before you start

| Need | Notes |
|------|-------|
| A Deskree **license token** | Required to pull images from `registry.deskree.com`. Ask your Deskree representative. |
| `OPENAI_API_KEY` | Used for embeddings / semantic search. Compose prompts for it; Helm can set it later in the SPA. |
| Network to `ops.deskree.com` | License verify keys and the short-lived registry credential are minted here. |

Images tagged `deskree/*` pull through **`registry.deskree.com`**, Deskree's
pull-through proxy. The credential is minted from your `LICENSE_TOKEN` and is
valid for **at most an hour**. Third-party images (PostgreSQL/pgvector, Neo4j,
Meilisearch, SeaweedFS, OpenBao) keep their own public origins.

To evaluate **without** a license token, pull first-party images from Docker Hub
instead (see each path below).

---

## Kubernetes — Helm (production)

The chart is an **OCI artifact**. Install it with Helm — do not clone a chart
source tree.

Requires Helm 3.8+, Kubernetes 1.23+, a StorageClass, a public DNS record, and
TLS (cert-manager ClusterIssuer **or** a pre-created TLS secret).

```bash
helm upgrade --install tetrix \
  oci://registry-1.docker.io/deskree/tetrixaidb-chart \
  --version 1.1.54 \
  --namespace tetrix --create-namespace \
  --timeout 25m --wait=false \
  --set ingress.host=metafour.yourcompany.com \
  --set ingress.tls.certManager.clusterIssuer=letsencrypt-prod \
  --set-file secrets.licenseToken=./license.jwt
```

Do **not** pass `--wait` or `--atomic` on a default install. Post-install hooks
(schema, Keycloak, OpenBao) run after the main workloads; `--wait` blocks on
collectors becoming Ready before those hooks finish. Watch Jobs with
`kubectl -n tetrix get jobs`.

A starter values file is in [`helm/values-example.yaml`](helm/values-example.yaml).
A commented customer-safe skeleton is [`helm/values-reference.yaml`](helm/values-reference.yaml).
The curated parameter catalog (every typical key, Table 1.8-G secret keys, unlicensed
path, external DBs, opt-in collectors) is **[`HELM.md`](HELM.md)**.
You can also `helm show values oci://registry-1.docker.io/deskree/tetrixaidb-chart --version 1.1.54`
for the machine-readable full catalog.

**Without a license token** (Docker Hub / air-gapped / your own mirror).
First-party `deskree/*` images on Docker Hub are **private** — create a pull
secret first or pods stay in `ImagePullBackOff`:

```bash
helm upgrade --install tetrix \
  oci://registry-1.docker.io/deskree/tetrixaidb-chart --version 1.1.54 \
  --namespace tetrix --create-namespace \
  --timeout 25m --wait=false \
  --set ingress.host=metafour.yourcompany.com \
  --set ingress.tls.certManager.clusterIssuer=letsencrypt-prod \
  --set global.imageOrigin="" \
  --set adminApi.updater.registryBroker.enabled=false \
  --set 'global.imagePullSecrets[0].name=your-dockerhub-secret'
```

Passwords auto-generate on first install and are reused on upgrade. Pin any
secret explicitly with `--set secrets.<name>=…` if you need to.

---

## Docker Compose — evaluation and single-host

Requires Docker + Compose v2.24+, `openssl`, `curl`, `python3` and `envsubst`.
`envsubst` comes from GNU gettext and is not on a stock macOS: `brew install gettext`
(Debian/Ubuntu: `apt-get install gettext-base`). `setup.sh` stops with this hint
if it is missing.

### 1 — Get these files

**Newest release:** `--latest` installs the newest published release of this
repository. The command doesn't change from release to release:

```bash
curl -fsSL https://raw.githubusercontent.com/deskree-inc/metafour-install/main/scripts/download.sh \
  | bash -s -- --latest ~/metafour-docker
cd ~/metafour-docker
```

It reads `version` and `bundle_sha256` from that release's `public-release.json`,
prints the version it resolved, then downloads and verifies the bundle exactly as
`--version` does. It stops without downloading the bundle if that file can't be
fetched or doesn't hold a valid version and checksum. The checksum comes from the
**same** GitHub release as the bundle, so it catches a broken or truncated
download, not a tampered release.

**Pinned version (stricter):** pass the exact version and a SHA-256 you took from
the release page or from Deskree. It is the `bundle_sha256` field of the release's
`public-release.json` asset. This example pins 1.1.54 from the
[v1.1.54 Release](https://github.com/deskree-inc/metafour-install/releases/tag/v1.1.54). To pin a
later release, take both values from that release's `public-release.json`:

```bash
curl -fsSL https://raw.githubusercontent.com/deskree-inc/metafour-install/main/scripts/download.sh \
  | bash -s -- --version 1.1.54 --sha256 3e097683e5cb3d8a4258e3be4a1ebb97c563f2e8f94257e10b0e2215fc4c725b ~/metafour-docker
cd ~/metafour-docker
```

In this mode `download.sh` refuses to run unless it gets **both** `--version` and
`--sha256`. It verifies the checksum before extracting anything. `--latest` cannot
be combined with `--version`, `--sha256` or `--dev-main`.

Already cloned this repo? `cd` into it — the repository root **is** the compose
bundle.

<details>
<summary><strong>Development only:</strong> track the default branch</summary>

`--dev-main` copies this repository's `main` branch. It is **unversioned** — no
release, no checksum — so use it only while developing *on* this bundle, never
for a deployment you have to support:

```bash
curl -fsSL https://raw.githubusercontent.com/deskree-inc/metafour-install/main/scripts/download.sh \
  | bash -s -- --dev-main ~/metafour-docker
```

`--dev-main` cannot be combined with `--version` / `--sha256` or `--latest`.

</details>

### 2 — Run setup

```bash
chmod +x scripts/setup.sh
./scripts/setup.sh
```

Put your Deskree license token in `.env` as `LICENSE_TOKEN=…` **before** setup
(or the `deskree/*` image pulls will fail). The script will:

- Create `.env` from `.env.example` if missing
- Record the Compose project name in `.env` as `COMPOSE_PROJECT_NAME`: `metafour` for a new
  install, and for an install set up before `setup.sh` recorded the name the project it ran
  under, so an existing stack keeps its volumes: `tetrix`, or the `name:` its
  `docker-compose.override.yml` or a `COMPOSE_FILE` overlay sets. A name already in `.env` is
  kept. Never change it afterwards. A re-run refuses when the containers created from this
  directory all belong to another project, such as a name once exported and no longer set; the
  message lists them
- On a first setup in this directory, refuse and write nothing when Docker is not running, or
  when the host already holds another install's volumes, network or containers: of `tetrix` or
  `metafour` when this directory names no project, or of the project it names in `.env` or the
  environment. The refusal lists them and the ways forward. A directory `setup.sh` has already
  run in goes ahead with its own name, even while Docker is down. What counts is a non-empty
  `POSTGRES_PASSWORD=` line in `.env`, the form `setup.sh` writes; `export POSTGRES_PASSWORD=…`
  or a line with blanks before the name or around `=` does not. `runtime/` or `certs/` alone do
  not count either. A password you pin in `.env` before the first setup counts too: that
  directory is set up as `tetrix` and is **not** checked against the host, so it would share
  an existing install's data. Pin `POSTGRES_PASSWORD` only on a host with no other install.
  To have such an install born `metafour`, also set `COMPOSE_PROJECT_NAME=metafour`, again
  only when no `metafour` install is on the host
- Refuse, in any directory, when `COMPOSE_PROJECT_NAME` in the environment and in `.env` name
  different projects
- **Prompt only for `OPENAI_API_KEY`** (or `export OPENAI_API_KEY=sk-...` first)
- Auto-generate unset passwords / Keycloak secrets into `.env`
- Generate TLS certs and Traefik routes
- Add `tetrix.local` to `/etc/hosts` (sudo prompt)
- Fetch Deskree license verify keys
- Mint the `registry.deskree.com` credential and run `docker compose up -d`

Wait 3–6 minutes, then open **https://tetrix.local/**. If setup ends with `Install FAILED`
instead, read the error above it. An image pull that failed with `EOF` or a timeout only needs
`./scripts/setup.sh` to be run again: it reuses everything it generated.

**One install per project name.** The Compose project name also names the volumes
(`metafour_postgres-data`, …), the containers and the network. `setup.sh` records it in `.env` on
the first run and keeps it from then on. A new directory that names no project is refused when
the host holds `tetrix` or `metafour` state, and one that names a project in `.env` or the
environment is refused when the host holds that project's state. The refusal says how to proceed.
A second install on the same Docker host needs a `COMPOSE_PROJECT_NAME` of its own, one no
install on the host uses, in `.env` before its first setup.

| What | URL |
|------|-----|
| Web UI | https://tetrix.local/ |
| Sign-in (Keycloak) | https://tetrix.local/auth |
| Collectors API | https://tetrix.local/api/v1 |
| MCP | https://tetrix.local/mcp |
| Daemon (CLI/SDK) | tcp://localhost:7779 |

**SPA login:** `KEYCLOAK_OWNER_EMAIL` / `KEYCLOAK_OWNER_PASSWORD` in `.env`
**Daemon SDK:** `AIDB_USERNAME` / `AIDB_PASSWORD` in `.env`

Accept the self-signed certificate in your browser on first visit.

**Bootstrap only (no start):** `./scripts/setup.sh --no-start`

Every first-party image is multi-arch (`linux/amd64` + `linux/arm64`) and the
compose file pins no platform, so Docker runs the host's native variant on Apple
Silicon and Intel/AMD64 alike. To force a platform (emulation), add a `platform:`
key for that service in `docker-compose.override.yml`.

**Pulling from Docker Hub instead** — set `TETRIX_IMAGE_ORIGIN=` and
`TETRIX_BROKER_ENABLED=false` in `.env`, then use your own `docker login` if
needed.

---

## Day-to-day (Compose)

```bash
docker compose logs -f keycloak daemon remote frontend collectors-api
docker compose down                  # stop (keeps data)
docker compose down -v               # stop + wipe data
```

Registry credentials expire within the hour. Before a later `docker compose pull`:

```bash
./scripts/registry-login.sh
```

On a long-lived host, install a 30-minute refresh:

```bash
./scripts/install-credential-timer.sh
```

Full reset:

```bash
docker compose down -v
rm -rf runtime/* certs/*
./scripts/setup.sh
```

---

## Upgrades (Compose)

**In-app (Owner):** Settings → System → Platform, after enabling the opt-in
`updater` compose profile:

```bash
docker compose --profile updater up -d updater
```

**Manual:** download the next `deploy-docker-<version>.tgz` from this repo's
[Releases](https://github.com/deskree-inc/metafour-install/releases), then run these commands in
the directory the stack was installed into. A release unpacked into a second directory holds none
of the stack's secrets. If that directory names no project, `setup.sh` refuses to set up there
while the host holds `tetrix` or `metafour` volumes, network or containers. If it names the
stack's project, `setup.sh` refuses while the host holds that project's state. Any other name
starts a separate, empty install, and `setup.sh` copies nothing from the old directory.

```bash
cd ~/metafour-docker   # or ~/tetrix-docker for an older install
cp .env .env.backup
tar -xzf deploy-docker-<version>.tgz --strip-components=1
./scripts/setup.sh --no-start
./scripts/registry-login.sh
docker compose pull
docker compose up -d --remove-orphans
```

`setup.sh` never rotates existing secrets and never overwrites a non-empty pin.

An installed directory keeps the project it ran under, including a `name:` its
`docker-compose.override.yml` or a `COMPOSE_FILE` overlay sets. One case is not caught: a stack
first set up with `COMPOSE_PROJECT_NAME` exported, and never named in `.env`, is recorded as
`tetrix` if `setup.sh` is re-run without that export after its containers were removed or while
Docker is stopped. Keep exporting the name for such a stack, or set it in `.env` first. The
container check can miss when compose and `setup.sh` reach this directory through different
spellings of its path, such as a symlink; keep `COMPOSE_PROJECT_NAME` in `.env`. A `.env` that
still names the legacy Logto-era `COMPOSE_FILE` overlay, whose file no longer exists, is refused
until that `COMPOSE_FILE` line is removed.

**Collectors `sha-1361407` is a one-way schema advance from anything older than `sha-fea66c8`.** The
migrate job runs `alembic upgrade head`. `sha-1361407` adds no migration of its own; the schema stays at `0052_sandbox_refusal_counts`. `sha-fe43ac0` adds `0050_source_pack_record`, `0051_pack_leases` and `0052_sandbox_refusal_counts` (additive, no backfill). `sha-89ea7fa`, `sha-52b0d41` and `sha-41aaa36` add no migration of their own. `sha-fea66c8` adds `0049_source_packs` (one new table, no backfill). `sha-948ecb6`, `sha-975a9f6`, `sha-9058736` and `sha-2c700ce` add no migration of their own. `sha-7055373` adds `0047_finding_result_watermark` and
`0048_findings_members_gin` (additive, no backfill). `sha-ba4a0b0` added `0046_whole_read_refusals` (two nullable columns on
`graph_snapshots`, no backfill). `sha-0c3bce5` added `0044_graph_snapshot_shards` and
`0045_graph_snapshot_shards_vacuum` (new tables and their autovacuum settings, no backfill).
`sha-60087ad` added `0043_graph_snapshot_refusals` (a new empty table, no backfill); `sha-61ad14a`, `sha-19e9c7b`, `sha-3319b28` and `sha-6e4d334` add no migration of their own.
From `sha-6e4d334` / `sha-1723847` that applies `0042_inbox_processed_at` and then `0043_graph_snapshot_refusals`.
`0042_inbox_processed_at` is one plain index on `inbox.processed_at`, no backfill. From `sha-f3ac783` / `sha-8b8037f` that applies
`0040_observability_failure_acks` and `0041_observability_indexes` (an additive table and
indexes, no backfill). From `sha-8b8037f` / `sha-d43cbb8` that applies `0038_infra_event_dedupe`
and `0039_resource_samples` (additive tables, no backfill). From `sha-a21e125` that applies `0037_snapshot_build_started`
(additive nullable `graph_snapshots.build_started_at`, no backfill). From `sha-a6affe4`
that applies `0033_graph_snapshot_stale`, `0034_runs_read_indexes`,
`0035_graph_snapshot_content_sha` and `0036_run_loop_ticked_at` (additive nullable
columns and indexes, no backfill). An install older than `sha-d8aa8ee` also applies
`0032_checkpoint_digest`. An install older than `sha-74a4d83` also applies
`0030_redact_git_tokens` (it rewrites GitHub tokens already stored in the run ledger; the
downgrade is a no-op, and any token it redacts was already readable and must be rotated)
and `0031_findings` (additive tables). After that, `alembic_version` is
`0046_whole_read_refusals`. Restoring an older collectors pin and running
`docker compose up -d` does not bring collectors back: that image does not know the new
revision, the migrate command exits, and every collectors service waits on it. Put
`sha-ba4a0b0` back, or restore the `control_plane` database. The only signal that 0030
scrubbed anything is a count line on that one-shot's stdout.

**Identity salt (`TETRIX_IDENTITY_SALT`).** Every collectors service reads the
same one from `.env` (empty by default = unsalted, as every compose install has
run so far). Leave it empty on an existing install that holds admin-mapped
emails: setting it re-keys every stored email hash (the hash is one-way, so
those mappings must be re-entered). For a **new** install, set it once
(`openssl rand -hex 32`) before the first `up`.

**Keeping this compose in step with the Helm chart.** This `docker-compose.yml`
is maintained by hand next to the chart's own Compose twin. For the collectors
platform-health and identity keys (`TETRIX_MCP_API_BASE_URL`,
`TETRIX_API_SERVICE_READYZ_URLS`, `TETRIX_MCP_API_TIMEOUT_S`,
`TETRIX_IDENTITY_SALT`) CI fails when the two drift:
`scripts/assert-chart-compose-collectors-env.sh` compares them with the chart
values recorded in `scripts/chart-compose-collectors-env.lock.json`. After
mirroring a chart change, refresh the lock with
`scripts/assert-chart-compose-collectors-env.sh --chart-ref vX.Y.Z --update-lock`
(needs read access to the chart repository).

---

## Troubleshooting

| Problem | Fix |
|---------|-----|
| `pull access denied` / `unauthorized` for `deskree/*` | Credential expired (≤ 1 h). `./scripts/registry-login.sh`, then retry. Install `./scripts/install-credential-timer.sh` on long-lived hosts. |
| No licence, or air-gapped host | Set `TETRIX_IMAGE_ORIGIN=` and `TETRIX_BROKER_ENABLED=false` in `.env` |
| Blank UI / crypto errors | Re-run `./scripts/setup.sh` (fixes `/etc/hosts` + certs) |
| `REFUSING TO SET UP: setup.sh has not run in this directory before` | This directory is new, and the host holds another install's volumes, network, containers, or an `/opt/tetrix` or `/opt/metafour` directory other than this one, which the message lists. A project name set in `.env` or the environment is refused too when the host holds that project's state. To upgrade that install, run `setup.sh` in its own directory. To move it here, copy its `.env` and `runtime/` (`runtime/vault.env` holds the only copy of the Vault unseal key). For a separate install, set a `COMPOSE_PROJECT_NAME` in `.env` that no install on the host uses (the message suggests one). Never `docker compose down -v` here to get past it: that deletes the other install's data. |
| `REFUSING TO SET UP: COMPOSE_PROJECT_NAME is '<a>' in your environment and '<b>' in .env` | `setup.sh` would run under one project and a later `docker compose` without the variable under the other, each with its own volumes, and either may be another install's. The message lists the projects of the containers created from this directory. Set `COMPOSE_PROJECT_NAME` in `.env` to the one this directory runs, then `unset COMPOSE_PROJECT_NAME` or export the same name, and re-run `./scripts/setup.sh`. |
| `REFUSING TO SET UP: setup.sh has run in this directory and nothing names its Compose project` | Neither `.env` nor the environment names a project, but the containers created from this directory belong to the ones listed, usually a name exported at setup and no longer set. Recording the compose file's name would move this directory onto another project's volumes. Set `COMPOSE_PROJECT_NAME` in `.env` to the project this directory runs, then re-run `./scripts/setup.sh`. |
| `ERROR: setup.sh has run in this directory, but docker compose cannot read its compose files` | The project this directory ran under comes from its compose files (an override or a `COMPOSE_FILE` overlay can set `name:`), and compose cannot read them: a file does not parse, or `COMPOSE_FILE` names a file that is gone. Run `docker compose config` here to see why, fix it, then re-run `./scripts/setup.sh`. |
| `ERROR: COMPOSE_PROJECT_NAME in the environment is not a valid Compose project name` | The exported name must use lowercase letters, digits, `-` or `_`, and start with a letter or digit. Fix it or `unset COMPOSE_PROJECT_NAME`, then re-run `./scripts/setup.sh`. |
| `ERROR: Docker is not answering, and setup.sh has not run in this directory before` | Start Docker, then re-run `./scripts/setup.sh`. A first setup needs Docker to check the host for another install. |
| `ERROR: docker compose cannot read <directory>/.env` | Compose cannot parse `.env`. The message gives the line number, but not compose's own text, which can quote a secret. Run `docker compose config` in this directory to see it, fix that line, then re-run `./scripts/setup.sh`. If the message says the project name is not valid, `COMPOSE_PROJECT_NAME` must use lowercase letters, digits, `-` or `_`, and start with a letter or digit. |
| `Install FAILED: 'docker compose up -d' exited … before it started anything` | Usually an image pull. `EOF`, timeout or reset: re-run `./scripts/setup.sh`. `unauthorized`: `./scripts/registry-login.sh`, then re-run. |
| `Get "https://registry.deskree.com/token?…": EOF` on image pulls (often several at once) | The registry login request was too large for a network that drops big first packets (broken path-MTU discovery). Fixed on Deskree's side on 2026-12-10: credentials issued since then are about half the size. Run `./scripts/registry-login.sh` to get a fresh one, then re-run `./scripts/setup.sh`. On Helm, the credential refresh replaces it within the hour. If it still fails with a fresh credential, ask your network team to check MTU / MSS clamping on the path to `registry.deskree.com`. |
| `password authentication failed` | This `.env` does not match the volumes' passwords. Usually `.env` here belongs to a different install than the volumes. Run `docker compose config \| grep '^name:'` and check that it names the stack you mean: another install's data sits under that name. Only for this directory's own stack, and only to discard its data: `docker compose down -v`, then `./scripts/setup.sh` |
| Keycloak not ready | `docker compose logs keycloak keycloak-provision` |
| Collectors worker / OpenBao | `docker compose logs vault-init vault-unseal collectors-worker` |
| License paste fails with `unknown_kid` | Re-run `./scripts/setup.sh`, recreate `licensing`, then re-paste |
| Setup fails fetching ops keys | Need network to `ops.deskree.com` |
| `exec format error` / `Exited (255)` on frontend or collectors-* | Bundles up to 0.9.0 pinned those services to `linux/arm64`; on an x86-64 host without QEMU binfmt they cannot start. Upgrade the bundle — nothing to set in `.env` (stale `FRONTEND_PLATFORM`/`COLLECTORS_PLATFORM` lines are ignored). |
| `unknown flag: --quiet` / `docker compose` not a command / `'docker compose' is not available` | Install the Compose v2 plugin, v2.24 or later: `docker-compose-v2` with Ubuntu's `docker.io`, `docker-compose-plugin` with Docker's own packages. Then re-run `./scripts/setup.sh`. It needs the plugin from its first step, to read the project name. Do not pass `--quiet` to `docker compose pull`. |

Paste a real Deskree-issued license token in the SPA after sign-in (or set
`LICENSE_TOKEN` in `.env` and recreate `licensing`).
