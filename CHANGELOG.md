# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [2.7.14] - 2026-12-29

### Changed

- Update NetBird server and the optional reverse proxy from `0.86.0` to
  `0.86.1` with pinned image digests (package 2.7.14; upstream patch release
  with no server or proxy configuration changes). Dashboard stays at `v2.103.1`
  and Cloudron base at `6.0.2`.

## [2.7.13] - 2026-12-25

### Changed

- Update NetBird server and the optional reverse proxy from `0.85.2` to
  `0.86.0` with pinned image digests (package 2.7.13; includes exit nodes API,
  optional reverse-proxy rate limiting, header-auth credential throttling, QUIC
  reliable control streams, and management/proxy reliability fixes). Dashboard
  stays at `v2.103.1` and Cloudron base at `6.0.2`.

## [2.7.12] - 2026-12-23

### Changed

- Update the Cloudron base image from `6.0.1` to `6.0.2` with a pinned digest
  (package 2.7.12).
- Update NetBird dashboard from `v2.101.0` to `v2.103.1` with a pinned image
  digest (superseding unpublished `v2.102.1` on `main`; includes upstream
  dependency and CA certificate security updates, table column settings, and
  more than three nameservers per group; runtime `envsubst` placeholder contract
  verified unchanged). NetBird server and reverse proxy stay at `0.85.2`.
- Verify the pinned `netbirdio/dashboard` image via `assert_release_image` in
  `test/package-test.sh` and ignore `netbirdio/dashboard` in Dependabot so
  future dashboard releases flow through `cloudron-package-monitor`
  `secondary_upstreams` and the standing release policy.

## [2.7.11] - 2026-12-18

### Changed

- Update NetBird server and the optional reverse proxy from `0.85.1` to
  `0.85.2` with pinned image digests (package 2.7.11). Dashboard stays at
  `v2.101.0` and Cloudron base at `6.0.1`.

## [2.7.10] - 2026-12-13

### Changed

- Update NetBird dashboard from `v2.99.0` to `v2.101.0` with pinned image
  digest (package 2.7.10). NetBird server and reverse proxy stay at `0.85.1`
  and Cloudron base at `6.0.1`.
- Scope Docker Dependabot updates to `netbirdio/dashboard` (ignoring matched
  `netbird-server`/`reverse-proxy` images and `cloudron/base`, which are
  managed by `cloudron-package-monitor`).

## [2.7.9] - 2026-12-13

### Changed

- Update NetBird server and the optional reverse proxy from 0.84.1 to 0.85.1
  with pinned image digests (package 2.7.9). Dashboard stays at v2.99.0 and
  Cloudron base at 6.0.1.

## [2.7.8] - 2026-12-02

### Changed

- Update NetBird server and the optional reverse proxy from 0.84.0 to 0.84.1
  with pinned image digests (package 2.7.8). Dashboard stays at v2.99.0 and
  Cloudron base at 6.0.1.

## [2.7.7] - 2026-11-28

### Changed

- Update NetBird server and the optional reverse proxy from 0.83.2 to 0.84.0
  with pinned image digests (package 2.7.7). Dashboard stays at v2.97.0 and
  Cloudron base at 6.0.1.

## [2.7.6] - 2026-11-21

### Changed

- Update NetBird server and the optional reverse proxy from 0.83.1 to 0.83.2
  with pinned image digests (package 2.7.6). Dashboard stays at v2.97.0 and
  Cloudron base at 6.0.1.

## [2.7.5] - 2026-11-14

### Added

- [MCP server guide](docs/MCP-SERVER.md) for NetBird's optional MCP endpoint
  (`/api/mcp`): opt-in with `NB_MCP_ENABLED`, a read-only `NB_MCP_TOOLS`
  allowlist, client setup, identity and token choice, restart and session
  behaviour, revocation, audit entries and Cloudron limits.
- Startup logs whether the MCP server is on, and warns when `NB_MCP_ENABLED` is
  not a boolean.

### Fixed

- The three root MCP OAuth discovery documents
  (`/.well-known/oauth-protected-resource/api/mcp` and the two
  `/.well-known/*/api/mcp/auth` paths) now reach management. The dashboard
  fallback previously answered them with `200` and HTML. They return JSON when
  MCP is on and `404` when it is off.

## [2.7.4] - 2026-11-14

### Changed

- Update NetBird server and the optional reverse proxy from 0.82.1 to 0.83.1
  and the dashboard from v2.96.0 to v2.97.0, with pinned image digests
  (package 2.7.4). Management runs a database migration on first start.
  Client profile-ownership changes need client updates separately. 0.83.1
  only changes a Windows client user lookup.
- Dashboard v2.97.0 moves Users from Team to the top of the sidebar. The
  post-install message, setup bootstrap log and guides now name the Users page.

### Fixed

- Dashboard runtime configuration now substitutes every variable in the pinned
  dashboard image's `init_react_envs.sh`. Previously the analytics, HubSpot,
  Matomo and announcement placeholders stayed in the bundle as literal text. The
  dashboard read them as set values, so it could show a permanent
  `$NETBIRD_ANNOUNCEMENT` banner and start Google Analytics, Tag Manager and
  Hotjar with placeholder IDs. They are now empty. Startup logs a warning if a
  later dashboard adds a placeholder the package does not fill in.

- Access reconciler: connector users with NetBird's `agent_network_admin` or
  `usage_viewer` role are now reconciled with their role preserved, instead of
  stopping the whole run. Owner, service and unknown roles still refuse before
  any write ([supported roles](docs/ACCESS-SYNC.md#scope)).
- `scripts/netbird-api-login.py` now selects the embedded local connector, so
  owner API login works when the Cloudron OIDC connector is registered.

### Documentation

- Production qualification (2.7.3): isolated restore clone, Docker-only restart,
  reboot with peer tunnels and proxied traffic, IPv6 and same-host neighbour
  isolation, bounded load, upstream peer loss and process-failure recovery were
  executed and recorded. Certificate renewal is deferred to the CA's renewal
  window ([execution record](test/QUALIFICATION.md#production-qualification-window-2026-11-11)).
- Reverse proxy limitations now cover the measured boot gap, same-host
  containers bypassing host ingress limits, and slow failure for offline
  targets ([recovery and limitations](docs/REVERSE-PROXY.md#recovery-and-limitations)).

- Release credential: use one reusable `CLOUDRON_RELEASE_PAT` across the
  owner's package repositories, kept once in the aidevops secret store and set
  per repository from there, instead of a new token per repository
  ([publishing](docs/PUBLISHING.md#release-credential)).
- Port 443 post-quantum status measured: Cloudron hosts on Ubuntu 26.04
  (OpenSSL 3.5) negotiate `X25519MLKEM768` by default, while 24.04 stays
  classic ([details](docs/POST-QUANTUM.md#dashboard-api-and-login-on-port-443)).
- Recorded the first host reboot, Cloudron upgrade and Ubuntu 24.04 -> 26.04
  qualification run, and listed what it did not cover
  ([record](test/QUALIFICATION.md#execution-records)).
- Ingress helper: validate HAProxy and nftables after a host release upgrade,
  before rebooting ([details](docs/REVERSE-PROXY.md#host-os-release-upgrades)).

## [2.7.3] - 2026-11-10

### Changed

- NetBird server and the bundled optional reverse proxy updated from v0.82.0
  to v0.82.1, with both multi-architecture image digests pinned. Includes the
  management fix enforcing the account ID on reverse-proxy updates and renewal
  of cached reverse-proxy ACME certificates.
- Dashboard v2.96.0 and Cloudron base 6.0.1 are unchanged. Upstream client SSH
  and firewall fixes require client updates separately.

## [2.7.2] - 2026-11-02

### Changed

- Set `packagerUrl` to this repository so the Community Apps Package link opens it.
  ca.cloudron.io builds the Package link (and the "By" link) from `packagerUrl`
  and ignores `packageUrl`, so the 2.7.1 change had no visible effect
  (marcusquinn/aidevops#36428). `packageUrl` and `minBoxVersion` 10.0.0 are unchanged.
- No change to the app; NetBird stays at 0.82.0 with dashboard v2.95.0.

## [2.7.1] - 2026-11-01

### Changed

- Set `packageUrl` so the Community Apps Package button opens this repository;
  `packagerUrl` still links the maintainer (issue #217).
- Require Cloudron 10.0.0 (`minBoxVersion`). Cloudron 9 rejects `packageUrl`
  anywhere in `CloudronVersions.json`, so 9.x servers can no longer read this
  catalog. NetBird stays at 0.82.0 with dashboard v2.95.0; no app change.

## [2.7.0] - 2026-10-30

### Changed

- NetBird server and the bundled optional reverse proxy updated from v0.81.5
  to v0.82.0, with both multi-architecture image digests pinned. Includes
  reverse-proxy account validation, management log credential masking, query
  improvements, and relay protocol negotiation.
- Reverse-proxy access logs use a separate database connection pool by default,
  retaining the main Cloudron PostgreSQL database. Upstream MySQL removal does
  not affect this package. No configuration changes or automatic proxy/SSO
  reconfiguration are introduced.
- Dashboard v2.95.0 and Cloudron base 6.0.1 are unchanged. Upstream latency-aware
  HA routing, `netbird status --table`, and SSH fixes require client updates
  separately; they are not installed by this server package update.
- Rosenpass is deprecated upstream but remains supported in v0.82.0. Existing
  connection flags and post-quantum native TLS defaults are preserved; this
  release does not remove or weaken either protection.

## [2.6.4] - 2026-10-27

### Changed

- NetBird server and the bundled optional reverse proxy updated from v0.81.4
  to v0.81.5, with both multi-architecture image digests pinned.
- Dashboard v2.95.0 and Cloudron base 6.0.1 are unchanged. No configuration
  changes or automatic proxy/SSO reconfiguration. Upstream v0.81.5 validates
  and bounds SSH session requests/channels, bounds the SSH session request
  queue, and prevents resizes from blocking the session loop. These are
  client-side fixes; update clients separately to receive them.

## [2.6.3] - 2026-10-25

### Changed

- NetBird server and the bundled optional reverse proxy updated from v0.81.3
  to v0.81.4, with both multi-architecture image digests pinned. The upstream
  security update uses Go 1.26.10 to reject compromised eMudhra CA keys.
- Dashboard v2.95.0 and Cloudron base 6.0.1 are unchanged. No configuration
  changes or automatic proxy/SSO reconfiguration. The upstream SSH
  privilege-dropping fix is client-side and requires updating clients separately.

## [2.6.2] - 2026-10-22

### Changed

- NetBird server and the bundled optional reverse proxy updated from v0.81.2
  to v0.81.3, with both multi-architecture image digests pinned. Upstream
  v0.81.3 updates quic-go to v0.64.0 for clients and the relay; its Signal
  registration fix is client-side and requires updating clients separately.
- Dashboard updated from v2.94.0 to v2.95.0 (digest pinned): certificate
  posture check editor for NetBird 0.81, per-target HTTP access controls for
  reverse-proxy services, policy duplication and peer search by MAC. The image
  now ships a deny-all `robots.txt`. Its runtime `envsubst` variable list is
  unchanged, so the package's allowlist is unchanged.
- Cloudron base image updated from 6.0.0 to 6.0.1 (digest pinned), as now
  required by the Cloudron package compatibility preflight. No configuration
  changes or automatic proxy/SSO reconfiguration.

### Fixed

- Ingress helper (`scripts/netbird-ingress.py`, optional second-IP reverse
  proxy): after first activation, `up` restores the owned nftables guard
  before preflight and HAProxy checks, and repairing a failed unit also
  restores it. A readiness failure after reboot now fails closed instead of
  leaving the published backend port reachable (#167). The host helper is
  installed separately: copy the released file to
  `/etc/netbird-ingress/netbird-ingress.py`; unit files are unchanged.

## [2.6.1] - 2026-10-18

### Changed

- NetBird server and the bundled optional reverse proxy updated from v0.80.0
  to v0.81.2, with both multi-architecture image digests pinned. v0.81.0 adds
  certificate posture checks; v0.81.1 and v0.81.2 are client fixes.
- Dashboard v2.94.0 and Cloudron base 6.0.0 are unchanged, so dashboard
  features from v2.95.0 are not included. Proxy and SSO configuration remain
  operator-controlled.

## [2.6.0] - 2026-10-15

### Added

- Automatic Cloudron SSO on new installs with the SSO addon
  ([details](docs/SSO-SWITCH.md#automatic-registration-on-new-installs-with-sso)).
  The owner's first `POST /api/setup` goes through a loopback helper that asks
  NetBird for a one-day setup token (`NB_SETUP_PAT_ENABLED`), requires new-user
  approval, adds a `Cloudron` OIDC provider unless one exists, deletes the token,
  confirms it no longer works, and strips it from the browser response. Nothing
  runs at startup; failures leave setup and the embedded login intact.
- `NETBIRD_CLIENT_ROSENPASS` (`permissive` default, `strict`, `off`) sets the
  Rosenpass flags in the dashboard's Add Peer `netbird up` command. Only the
  command literal is changed; the management URL shown to apps is untouched.

### Changed

- Setup commands in the README, post-install message and post-quantum guide use
  `--enable-rosenpass --rosenpass-permissive`, which keeps connections to
  devices without Rosenpass.

## [2.5.0] - 2026-10-15

### Changed (breaking for old clients)

- The native client listener (`NETBIRD_PORT`) accepts only TLS 1.3 with the
  hybrid post-quantum `X25519MLKEM768` key exchange. Recorded management,
  signal and relay traffic can't be decrypted later by a quantum computer.
  NetBird clients 0.61.0 and later (built with Go 1.24+) support it by default.
  Older clients fail the handshake.
- New opt-in `NETBIRD_TLS_ALLOW_CLASSIC=true` (Cloudron app environment) also
  allows TLS 1.2 and the classic groups `X25519`, `prime256v1` and `secp384r1`.
  Any value other than `true` or `false` stops startup with an error.

### Added

- [Post-quantum protection](docs/POST-QUANTUM.md): what each port protects, why
  port 443 (Cloudron's host nginx with OpenSSL 3.0) stays classic, Rosenpass
  strict and permissive modes, the migration order for existing networks,
  device-management keys, and peer audits for client version and Rosenpass.
- Setup commands in the README and post-install message use
  `--enable-rosenpass`.
- The runtime smoke test checks that hybrid ML-KEM is accepted and that classic
  X25519 and TLS 1.2 are refused.

## [2.4.4] - 2026-10-14

- [External monitoring](docs/MONITORING.md): add the IPv6 `<closed>` check for
  the proxy backend port and IPv6 checks to the API example. Docker publishes
  app ports over IPv6 too, so on an IPv6 server the backend must be checked
  on both address families. Documentation only; runtime behaviour is unchanged.

## [2.4.3] - 2026-10-14

- Fix IPv6 detection for the native client listener. 2.4.2 tested
  `/proc/net/if_inet6` with `[[ -s ]]`, but procfs files always report size 0,
  so the `[::]:33074` listener was never enabled and the log always said
  "IPv4 only". Detection now checks the file has content.

## [2.4.2] - 2026-10-14

- Accept native client connections over IPv6. Docker publishes `NETBIRD_PORT`
  over IPv6 on IPv6-enabled Cloudrons, but nginx only listened on IPv4, so
  IPv6 connections were refused and clients had to fall back to IPv4. The
  `[::]:33074` listener is added only when the container has IPv6, so hosts
  without IPv6 keep starting normally.
- Add [external monitoring](docs/MONITORING.md): a recommended updown.io check
  plan covering the app, native port (per address family), proxy ingress, and
  an inverted check that alerts if the proxy backend port becomes reachable.

## [2.4.1] - 2026-10-14

- Fix the optional second-IP reverse-proxy ingress (`scripts/netbird-ingress.py`)
  not recovering after a host reboot. nftables state is not persisted, and the
  boot-time `up` refused to start because the app container already published
  `PROXY_PORT` on the backend port. That left public ingress down and the backend
  port reachable from outside. Only first activation now requires both ports to
  be unused; re-applying an activated configuration keeps its reviewed ports.
- `reconcile` (the 30-second timer) now queues a restart of a *failed* ingress or
  TLS bridge unit instead of treating it like an intentional stop. Intentional
  stops are still respected.
- Host files are not part of the app image: replace
  `/etc/netbird-ingress/netbird-ingress.py` with the released file to apply.

## [2.4.0] - 2026-10-14

- Use Cloudron's platform STUN service by default through the `turn` addon
  (required, because Cloudron disables optional addons at install). New installs no longer need a dedicated STUN UDP port; only
  unauthenticated STUN is used, so the TURN secret is never read and NetBird's
  built-in relay remains the fallback for peers that cannot connect directly.
- Make the dedicated `STUN_PORT` opt-in (disabled by default, default 3479).
  When bound, NetBird's embedded STUN server is used as before; existing
  installations keep their binding and behaviour after the update.
- Restrict `server.reverseProxy.trustedPeers` to loopback so only the
  in-container nginx and bundled proxy can supply forwarded client addresses.
  This removes NetBird's default-route `TrustedPeers` warning.
- Upgrade the final Cloudron base image from `5.1.0` to `6.0.0`, pinned to
  `sha256:9bed4c8fa880645f8e669041ee28febe941481d00e9445e3e5a5483cb541d09b`.
- Explicitly install `iproute2` to retain the `ss` utility used by startup after
  its removal from the base image. The package uses prebuilt NetBird binaries
  and dashboard assets, so no Node, PHP, Apache, pip/venv or mongosh migration
  is required. Retain the existing Cloudron `9.1.0` minimum.
- Update the dashboard to `v2.94.0`.

## [2.3.1] - 2026-10-09

- Update the combined NetBird server and optional reverse proxy from `v0.79.0`
  to `v0.80.0`, pinning both multi-architecture images by immutable digest.
- Retain dashboard `v2.93.0` and the pinned Cloudron base `5.1.0`; this update
  does not enable the optional proxy or change SSO configuration automatically.

## [2.3.0] - 2026-09-20

- Add an opt-in, one-shot Cloudron access reconciler using the effective
  user/group app-access API, with explicit apply and existing-user adoption.
- Bind external subjects to immutable Cloudron IDs; retain ownership tombstones,
  manual-block safeguards and recoverable pending revocation state.
- Preserve embedded recovery owners, other providers, existing peer ownership,
  user roles and NetBird group settings. No scheduler starts automatically.
- Move six operator guides into `docs/`, add an integration-contract index and
  update AI entrypoints, links and package checks.
- Document Cloudron's OpenVPN-only native VPN-provider gate and device migration
  requirements. Normal reconciliation was observed without authorization or peer
  changes; synthetic and live revocation scenarios were not run for this release.

## [2.2.0] - 2026-09-20

- Include optional new-install Cloudron OIDC onboarding and an explicit managed
  SSO switch for existing installs using supported custom-client/provider APIs.
- Preserve client/connector identity, embedded owner recovery and new-user
  approval. Disabling new SSO authorization does not revoke existing sessions.
- Add per-source/total ingress connection limits, an owned IPv4 denylist,
  validated protection updates with rollback, and status/counter reporting.
- Document HTTP-layer limits, optional reputation integration and host-update
  requirements separately from the Cloudron app image update.

## [2.1.0] - 2026-09-19

- Bundle the pinned NetBird proxy as an optional unprivileged service.
- Add a dedicated-IP host bridge with raw TLS, source identity preservation,
  isolated firewall rules, rollback and drift detection. No platform nginx edits.
- Persist proxy credentials and certificates; require explicit domain and trusted
  forwarding source. Disable arbitrary custom proxy ports.
- Route ProxyService gRPC and optionally restrict initial setup to app-local calls.
- Add live tests for peer registration, public certificate issuance, proxy traffic,
  header authentication and forwarded-IP spoof rejection.

## [2.0.18] - 2026-09-19

- Updated the combined NetBird server from `v0.78.2` to `v0.79.0`.

## [2.0.17] - 2026-09-16

- Updated the combined NetBird server from `v0.78.1` to `v0.78.2`.

## [2.0.16] - 2026-09-12

- Added a dedicated Cloudron TCP port with the `tls` addon so native NetBird
  clients retain end-to-end HTTP/2 for management and signal gRPC.
- Kept dashboard, REST API, and embedded IdP traffic on the normal Cloudron app
  URL while advertising the selected native port for signal and relay traffic.
- Added runtime coverage for the TLS certificate fixture, selected external port,
  fixed container listener, certificate verification, and HTTP/2 negotiation.
- Clarified that Cloudron TURN uses an incompatible shared-secret credential model
  and that NetBird Reverse Proxy clusters still require public TLS passthrough.

## [2.0.15] - 2026-09-11

- Fixed fresh installs falling into an unauthenticated OIDC login by applying the
  current dashboard runtime configuration to its exported assets.
- Fixed custom STUN ports by making NetBird listen on the same UDP port Cloudron
  exposes instead of retaining an incompatible fixed container port.
- Expanded runtime smoke coverage to create the initial owner through the real
  unauthenticated setup API and preserve setup state across restart.

## [2.0.14] - 2026-09-11

- Updated the combined NetBird server from `v0.77.1` to `v0.78.1` (#99).
- Updated the NetBird dashboard from `v2.90.10` to `v2.92.0` (#98).

## [2.0.13] - 2026-09-11

- Fixed `/setup` and `/setup/` returning 403 by preferring exported dashboard HTML
  over Next.js metadata directories (#105, #106).
- Added a bounded opt-in container smoke check for startup/restart, strict HTTP
  success, child privileges, persistent data, and safe cleanup (#104, #107).

## [2.0.12] - 2026-09-11

- Fixed Supervisor startup by restoring its privileged launcher for container
  log and PID-file access on fresh installs and restarts (#100, #101).
- Preserved unprivileged nginx and NetBird services and corrected the startup
  regression-test expectation.

## [2.0.11] - 2026-08-22

### Changed

- Updated the combined NetBird server from `v0.77.0` to `v0.77.1`.
- Retained the current dashboard at `v2.90.10`.

## [2.0.10] - 2026-08-16

### Changed

- Updated the combined NetBird server from `v0.76.3` to `v0.77.0`.
- Updated the dashboard from `v2.90.8` to `v2.90.10`.

## [2.0.9] - 2026-08-09

### Changed

- Updated the combined NetBird server from `v0.76.2` to `v0.76.3`.
- Retained the current dashboard at `v2.90.8`.

## [2.0.8] - 2026-08-08

### Changed

- Updated the combined NetBird server from `v0.76.1` to `v0.76.2`.
- Retained the current dashboard at `v2.90.8`.
- Updated the final Cloudron base image from `v5.0.0` to `v5.1.0`.

## [2.0.7] - 2026-08-01

### Changed

- Updated the combined NetBird server from `v0.76.0` to `v0.76.1`.
- Retained the current dashboard at `v2.90.8`.

## [2.0.6] - 2026-07-31

### Changed

- Updated the combined NetBird server from `v0.75.0` to `v0.76.0`.
- Updated the dashboard from `v2.90.7` to `v2.90.8`.

## [2.0.5] - 2026-07-30

### Added

- Added fail-closed publication after trusted package updates merge: the
  workflow builds an amd64 image, resolves its immutable GHCR digest, generates
  and verifies the catalog entry, and creates the matching tag and release.

### Changed

- Published the Cloudron 9.1 and 9.2 compatibility repair as a new immutable
  package version through the managed release lifecycle.

## [2.0.4] - 2026-07-24

### Fixed

- Restored Cloudron 9.1 and 9.2 installation and update compatibility by
  temporarily omitting `packageUrl` until Cloudron 10.0.0 is numerically
  available.

## [2.0.3] - 2026-07-24

### Changed

- Updated the combined NetBird server from `v0.74.7` to `v0.75.0`.
- Updated the dashboard from `v2.90.4` to `v2.90.7`.

## [2.0.2] - 2026-07-24

### Added

- Cloudron community catalog metadata, publishing runbook, improved icon, and
  privacy-reviewed 3:1 product hero.

### Changed

- Require Cloudron `9.1.0` for community-package publishing metadata.
- Generate dashboard runtime configuration under writable app data so the
  package starts correctly with Cloudron's read-only application code.
- Keep generated Nginx logs in writable runtime storage and document amd64
  builds so copied NetBird binaries match the Cloudron base image.
- Generate the embedded store encryption key as 32 random base64-encoded
  bytes, matching NetBird's encryption-key contract.
- Accept HTTP/1.1 on the Cloudron-facing Nginx listener so platform health
  checks and proxied dashboard/API requests receive valid HTTP responses.
- Use the embedded identity provider's discovery endpoint for Cloudron health
  checks so readiness requires both Nginx and the NetBird server.

## [2.0.1] - 2026-07-22

### Added

- Managed tag-triggered Cloudron package release validation.

### Changed

- Updated the combined NetBird server from `v0.65.3` to `v0.74.7`.
- Updated the dashboard from `v2.32.4` to `v2.90.4`.
- Pinned the final Cloudron base image and upstream server and dashboard image
  digests.
- Replaced moving or unavailable release downloads with deterministic
  multi-stage image copies.

### Security

- Added nginx security headers: `X-Frame-Options`, `X-Content-Type-Options`, `X-XSS-Protection`, `Referrer-Policy` to all responses.
- Changed `X-XSS-Protection` from `1; mode=block` to `0` — the XSS auditor is deprecated and can introduce vulnerabilities in older browsers (PR #10 review).
- Added `Permissions-Policy: interest-cohort=()` header to disable FLoC tracking (PR #10 review).
- nginx now runs as non-root user (`cloudron`) via supervisord, matching the netbird-server process.
- Added explicit `scgi_temp_path` and `uwsgi_temp_path` directives to ensure all nginx temp paths are in the writable `/run/nginx/` directory.

## [2.0.0] - 2026-02-26

### Breaking Changes

- Complete rewrite of server configuration from `management.json` (legacy multi-container format) to `config.yaml` (combined server format). Existing installations will need a fresh install.
- Removed `oidc` and `turn` addons from manifest. NetBird now uses its embedded IdP for authentication (with Cloudron OIDC available as a post-setup addition via the dashboard). TURN is handled by NetBird's built-in relay.
- STUN port moved from `tcpPorts` to `udpPorts` (STUN uses UDP, not TCP).
- Package version bumped to 2.0.0 to reflect the architectural rewrite.

### Fixed

- **Auth Catch-22 (critical)**: The embedded IdP (Dex) was never initialized because the old `management.json` format with `IdpManagerConfig.ManagerType: "none"` explicitly disabled it. The `/setup` page and `/oauth2/token` endpoint returned 401. Now uses `config.yaml` with `server.auth.*` which properly enables the embedded IdP.
- **gRPC routing**: Changed from `grpc_pass grpc://127.0.0.1:8081` to `grpc_pass grpc://netbird_server` with proper upstream, matching the upstream nginx configuration docs. Added `grpc_socket_keepalive on` and `1d` timeouts for long-lived connections.
- **WebSocket routing**: Added `/ws-proxy/` path routing for signal and management WebSocket connections (was missing entirely).
- **Dashboard auth config**: Dashboard now gets full OIDC configuration (`AUTH_AUDIENCE`, `AUTH_CLIENT_ID`, `AUTH_AUTHORITY`, `AUTH_REDIRECT_URI`, `AUTH_SILENT_REDIRECT_URI`) instead of just the API endpoint. Also generates `OIDCConfigResponse` file that the dashboard JS reads at load time.
- **Server command**: Changed from `--management-config management.json` to `--config config.yaml` (correct flag for combined server binary).
- **Health check**: Uses `/api/accounts` which the management API serves (the combined server's `/health` on port 9000 is not routed through nginx).
- **nginx timeouts**: Added `client_header_timeout 1d` and `client_body_timeout 1d` required for long-lived gRPC connections.
- **supervisord**: Removed `--nodaemon` from start.sh `exec` (was using `&` background which broke process supervision). Now uses `exec supervisord --nodaemon` correctly as PID 1.

### Changed

- Removed the post-start OIDC registration hack (PAT-based API calls). Cloudron OIDC is now a post-setup manual addition via the dashboard UI, which is the correct flow.
- Removed unused `config.template.yaml` and `nginx-netbird.conf` default files from the image (config is generated at runtime).
- Simplified Dockerfile by removing unnecessary COPY of template files.
- Updated architecture diagram in README to reflect correct port mappings.
- Updated README to document the new first-run flow (setup page, not OIDC auto-registration).

## [1.1.0] - 2026-02-22

### Added

- Cloudron OIDC addon integration for single sign-on (users log in with Cloudron credentials)
- Automatic OIDC provider registration on startup (when admin PAT is configured)
- Manual OIDC setup instructions printed to logs when PAT is not available
- Cloudron TURN addon integration for NAT traversal relay
- TURN server configuration alongside existing STUN for maximum connectivity

### Changed

- Manifest version bumped to 1.1.0
- start.sh restructured into clearer phases (4a-4d) for STUN/TURN, management, dashboard, and nginx config
- Updated description and post-install message to mention SSO support

## [1.0.0] - 2026-02-22

### Added

- Initial Cloudron app package for NetBird v0.65.3
- Combined `netbird-server` binary (management + signal + relay + STUN)
- PostgreSQL addon integration for production database
- nginx reverse proxy with gRPC, WebSocket, and HTTP routing
- supervisord multi-process management
- Auto-generated encryption key on first run
- Embedded IdP (Dex) for initial setup
- STUN port (UDP 3478) exposed via `tcpPorts` manifest option
- Dashboard static file serving
- Cloudron backup-compatible persistent data layout
- Logo from upstream NetBird dashboard assets
