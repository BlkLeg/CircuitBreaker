# Changelog

All notable changes to Circuit Breaker are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html)
while pre-1.0 (a `0.MINOR.PATCH` bump can still carry a breaking change).

**Policy:** starting with 0.4.2, entries here are generated from each
release's notes going forward, cut by cut. Some earlier releases have
narrative write-ups under [`docs/updates/`](docs/updates/); 0.4.2 has one
there as well as the entry below. The releases between them (v0.3.4,
v1.0.0-rc.1 through rc.4, and v0.4.0) have neither. The most recent heading holds whatever has landed since the last
cut and is *not yet* released — when it actually ships, that heading takes
the release date and a fresh `[Unreleased]` section opens above it for the
next round.

## [0.4.7] — unreleased

The first signed release, and safer native upgrades. Every release from this
one on publishes a signed `SHA256SUMS` and build-provenance attestations, and
both `install.sh` and the Proxmox helper check the signature before they trust
anything in the bundle. A native upgrade now takes a full snapshot first, keeps
the release it replaces, and puts that release back if the new one does not
come up healthy. Installs, upgrades, removals and the mutating `cb` commands
share one host-wide lock. The npm installer CLI, `@blkleg/circuitbreaker`,
is built, signed and attached to this release, but not yet published to npm.
It fixes a root execution in the piped installer that dates back to v0.3.1,
`cb backup` and `cb restore` on native installs, and a re-run after a fresh
install that stopped part-way. It also updates backend, agent and frontend
dependencies for published advisories.

### Fixed

- `cb backup` and `cb restore` work on native installs, Proxmox LXC included.
  On 0.4.6 both stopped with "Unknown mode 'native'", although the command
  reference listed them as supported there. They now use the installed
  runtime and `/etc/circuitbreaker/.env`, and a native restore restarts
  `circuitbreaker.target`.
- Re-running the installer after a fresh install stopped part-way now resumes
  that install and keeps the secrets it had already generated. Before, the
  `.env` it left behind made the re-run treat the host as an upgrade, and the
  upgrade's backup then failed against a database that had never been
  created. The installer counts a host as installed only if it has an install
  identity, a running backend, or an `.env` beside an initialised database. A
  fresh install that fails now tells you to re-run the installer, not to
  restore a release.
- Native installs on Debian and Ubuntu that fetch PostgreSQL 15 from the
  PostgreSQL project's apt repository work on minimal images without
  `lsb_release`: the release codename comes from `/etc/os-release`. The
  installer also checks that apt.postgresql.org serves that release before
  adding it, and says so if it does not, or if `postgresql-15` fails to
  install. Before, apt failed later with an error that named neither cause.
- Fresh native installs on Arch Linux no longer stop at "Preparing database"
  with "su: User account has expired". systemd 262 creates the `postgres`
  system account with an expiry date so that nobody can log in as it, and
  `su` refuses an expired account. The installer and `cb restore` now switch
  to the PostgreSQL account with `runuser`, which root can use on such an
  account, and use `su` only where `runuser` is missing. Other distributions
  will create accounts the same way as they move to systemd 262.
- A native upgrade works on a host with no `/usr/bin/python3`, such as a
  minimal Debian or Arch install. The installer's lifecycle journal runs on
  Python, and on such a host the upgrade stopped with exit code 7 before
  changing anything. Fresh installs already fell back to the verified Python
  inside the release bundle. Upgrades now do the same. An upgrade that is
  reverted also removes the bundle it unpacked, which used to be left in a
  temporary directory.
- `install.sh --version v0.4.5` works. A leading `v` was kept, so the
  installer asked GitHub for the tag `vv0.4.5` and found nothing.
- The node hover card opens again after its close button has been used.
  Closing the card pauses hover for the node underneath until the pointer
  leaves it. Safari and React could skip that leave event, so the node's card
  never opened again. The pause now ends on the first pointer movement
  anywhere off that node.
- `cb info` run without root no longer prints "Permission denied". `cb` now
  reads `/etc/circuitbreaker/.env` only when it is readable.
- In the Proxmox helper, a release that cannot be downloaded or verified no
  longer leaves an empty, started container behind. A second install from the
  menu would have orphaned that container. The helper now fetches and checks
  the release before it creates the container.

### Changed

- Installs, upgrades, removals and the mutating `cb` commands now take one
  host-wide lifecycle lock, so two of them can no longer run over each other.
  The mutating commands are `restart`, `update`, `backup`, `restore`,
  `vault-recover` and `migrate upgrade`. The scripts that run when a deb, rpm
  or apk package is installed or upgraded take the same lock. A second
  operation stops with exit code 10 and changes nothing; read-only commands
  are unaffected.
- The lock is root-only. The native, binary and package paths, the native
  installer and `uninstall.sh` of a native or packaged install re-run
  themselves through `sudo` before taking it; piped, use
  `curl ... | sudo bash`. Without `sudo`, or when `sudo` refuses, they stop
  with exit code 6 before changing anything. When `cb backup` runs that way,
  the backup files it creates are handed back to you.
- Docker mode never uses `sudo`: `install.sh --docker`, a Docker-only
  `uninstall.sh` and the docker and compose branches of the mutating `cb`
  commands run as the invoking user, as before. Run as root they take the
  lock; run without root they skip it, silently.
- A sudoers rule that allows only the `cb` command, such as
  `NOPASSWD: /usr/local/bin/cb`, must be used as `sudo cb …` for native and
  binary installs. A plain `cb …` re-runs itself as `sudo env … bash cb …`,
  which such a rule does not allow.
- The re-run through `sudo` no longer carries the whole environment
  (`sudo -E`). It passes `HOME`, `TERM`, `NO_COLOR`, `CB_AIRGAP`,
  `CB_VERBOSE` and `CB_ASSUME_YES`, and nothing else, so a variable such as
  `CB_BINARY` or `CB_CONFIG_DIR` left in a shell no longer steers a root run.
  This also works under a sudoers rule without `SETENV`.
- Interrupting an install, upgrade, removal or mutating `cb` command with
  Ctrl-C or a TERM signal works the same as before until it changes anything.
  After that, it waits for the running step to finish, keeps the lock until
  then, and prints one line saying changes had already begun, with a pointer
  to `cb doctor`.
- A native upgrade (`install.sh --upgrade`, Proxmox LXC included) can now be
  undone. Before it replaces anything, it takes a full snapshot of the
  database, uploads, configuration and vault key into
  `/var/backups/circuitbreaker`, and it prints where the snapshot is and the
  `cb restore` command for it. It then moves the running release aside to
  `/opt/circuitbreaker.previous` and installs the new one. Then it checks that
  `/readyz` answers and that the installed version is the one requested. If
  that check fails, the installer puts the previous release back and restarts
  it. Restoring the database is left to you, with the command it printed.
  Upgrades from 0.4.6 work: the snapshot is taken with the new release's
  `cb`, because older ones cannot. This was checked with real 0.4.6 to 0.4.7
  upgrades in an Ubuntu 22.04 systemd container and in a Proxmox LXC.
- Each upgrade keeps one previous release tree, and one failed tree when an
  upgrade is reverted, in place of a new tree per run; uninstalling removes
  them. Snapshots in `/var/backups/circuitbreaker` are not pruned. Each
  upgrade adds a full one, so delete the old ones you no longer need. An
  uninstall keeps them, and `--purge` deletes them with the rest of the data.
- The database dump a native upgrade takes before migrating is now always
  attempted, and its failure stops the upgrade with exit code 7. Before, it
  was skipped with a warning whenever PgBouncer was not running. The backup
  directory is now private (mode 0700).
- `install.sh --local-bundle` refuses a tarball that has neither `SHA256SUMS`
  nor `SHA256SUMS.sig` beside it. It used to warn and install it anyway. To
  install a bundle you built yourself, pass `--skip-checksum`. That flag has
  existed since v0.2.8, so scripts can add it without checking the installer
  version.
- The Proxmox helper needs Proxmox VE 8 or later to install v0.4.7 and later.
  It now verifies the release signature on the Proxmox host, which needs
  OpenSSL 3. Proxmox VE 7 ships OpenSSL 1.1.1 and can install only the
  pinned, unsigned v0.4.6. The helper always installs the newest release, so
  Proxmox VE 7 hosts can no longer use it once 0.4.7 is out.
- The installer's progress line shows the current phase, its elapsed time and,
  where it can be measured, how far through that phase it is. It no longer
  shows an overall percentage or an estimated time left. It honours
  `NO_COLOR`, and `CB_REDUCED_MOTION=1` turns motion off.
- `cb help` groups commands by task. `cb status`, `cb doctor`, `cb resources`
  and `cb logs` are restyled. `cb status` lists the application's services
  apart from the shared nginx and shows when each became active. `cb doctor`
  counts passed, failed, warning and skipped checks, including the
  authenticated checks it skipped. Piped output, `NO_COLOR` and `--json`
  results are unchanged.
- The web app's styling now builds with Tailwind 4, in place of Tailwind 3.
  Nothing should look different: the browser suite's visual baselines did not
  change. If a screen looks wrong after upgrading, please report it.

### Added

- An npm installer CLI, `@blkleg/circuitbreaker`, which provides the
  `circuitbreaker` command. This release builds it and attaches the tarball,
  `blkleg-circuitbreaker-0.4.7.tgz`, to the GitHub release, covered by the
  signed `SHA256SUMS` and its own build-provenance attestation. It is not
  published to the npm registry: npm is not an installation channel until the
  CLI has passed its release gates, and a later release will publish it. It needs Linux and Node.js 22
  (22.22.2 or later), 24 (24.15.0 or later) or 26 and later; Node 23 and 25
  are not supported. It has one runtime dependency, Sigstore, at a pinned
  version, and no install scripts. The user guide does not list it as an
  installation path. `install.sh`, the packages and the mono image remain the
  supported ways to install.
- `circuitbreaker install --plan` downloads a release, checks it and reports
  the result without changing the host or asking for `sudo`. It runs four
  checks: the Ed25519 signature over `SHA256SUMS`, against a key list that
  ships in the package; the bundle's SHA-256; build provenance, verified with
  Sigstore against the project's release workflow on `main`; and a scan of
  the archive for paths that escape it, unsafe links and unsafe file types.
  The scan runs before anything is extracted. Downloads go to a private cache,
  resume where an interrupted one stopped, and honour `HTTPS_PROXY`. A
  download that fails a check is discarded. The CLI accepts only a release
  for the version it asked for.
- On a native install, `circuitbreaker install --yes` and `update --yes` apply
  a verified release through the same native installer. `update --check` only
  reports whether a newer release exists. `rollback` returns to the release a
  native update replaced and keeps your current data unless you add
  `--restore-data`. `uninstall` keeps data by default; `uninstall --purge`
  needs the typed phrase `DELETE circuitbreaker` or `--yes`. `history` lists
  the installs, updates and rollbacks recorded on the host and changes
  nothing. Other commands (`status`, `doctor`, `logs`, `backup`, `restore` and
  the rest) are passed to the native `cb` unchanged. Docker and package
  installs keep their own update tools. Root is requested only at the step
  that needs it.
- For scripts, `--json` prints one final JSON result on stdout. For `install`,
  `update` and `rollback`, `--events=jsonl` writes progress events to stderr
  and nothing else there. Exit codes are stable. In a terminal, progress shows
  measured phases and a download bar; `NO_COLOR`, `--no-animation` and
  `CB_REDUCED_MOTION=1` are honoured. Narrow terminals and terminals without
  Unicode get a plainer layout.

### Security

- Fixed: run without root from a pipe (`curl ... install.sh | bash`), the
  native installer re-ran a file named `bash` from the current directory as
  root. Inside a function, bash names a piped script `bash`, and the installer
  passed that name to `sudo -E bash <name>`. So when the current directory
  held a file called `bash`, it ran that file as root, with the operator's
  environment, once the operator typed their sudo password. v0.3.1 through
  v0.4.6 are affected, as are v1.0.0-rc.1 to rc.4; `curl ... | sudo bash` and
  installs run from a downloaded file are not. The installer now records its
  own path at the top level, where bash leaves it empty for a piped script.
  The shared re-run (`cb_lifecycle_elevate`) re-runs only the canonical path
  of the file bash is executing, and refuses anything else with exit code 6.
- Release bundles are signed. Every release from 0.4.7 on publishes
  `SHA256SUMS.sig`, an Ed25519 signature over `SHA256SUMS`, and GitHub
  build-provenance attestations for its bundles. `SHA256SUMS` now covers
  every other release file, the SBOMs included. `install.sh` checks the
  signature before it trusts any hash, for downloads and for `--local-bundle`
  when both files sit beside the tarball. The check needs OpenSSL 3; on a
  host with an older OpenSSL, upgrade it or pass the new `--skip-signature`,
  which still checks the SHA-256.
- Without `--version`, the installer accepts an unsigned release only if it
  is byte-for-byte the published v0.4.6 bundle, pinned by SHA-256, so a forged
  release tagged `v0.4.6` is refused. An older release needs an explicit
  `--version X.Y.Z`. A release whose tag differs from the requested version is
  refused before anything is downloaded. Build provenance is checked when
  the GitHub CLI (`gh`) is installed and logged in. It is never checked
  air-gapped, and a failed check never blocks the install. Downloads are
  unpacked in a private directory.
- The Proxmox helper verifies the release on the Proxmox host before anything
  reaches the container. It used to download only the tarball and run the
  installer from inside it, so every Proxmox container was installed
  unverified, and a tampered tarball would have brought its own installer.
  It now downloads `SHA256SUMS` and `SHA256SUMS.sig` too, checks the
  signature and the hash without network calls, and passes all three files
  to the installer in the container. A release that fails is refused before
  the container is created.
- `install.sh`, `deploy/setup.sh` and `cb` turn shell tracing (`bash -x`) off
  unless `CB_ALLOW_XTRACE=1` is set. A trace printed the vault key, the JWT
  secret and every service password into the terminal and any log capturing
  it.
- Updated `pyasn1` to 0.6.5 for four high-severity advisories
  (GHSA-mm57-4v3p-rchx, GHSA-2qm8-x737-gmw5, GHSA-9m75-vc3g-4x39,
  GHSA-fm9c-5rcf-2q5p): decoding crafted ASN.1 could use quadratic or
  excessive CPU. `pyasn1` is used by the SNMP stack that SNMP discovery and
  polling rely on.
- Updated backend dependencies for newly published advisories: Pillow 13.0.0,
  dnspython 2.9.2, and certifi 2026.10.23, which drops the compromised emSign
  root certificates. dnspython 2.9.2 fixes GHSA-vvf4-9x63-8xvv, a
  high-severity advisory where a crafted WKS record in zone-file text could
  exhaust memory. Mako, which Alembic uses to render migration scripts, is
  updated to 1.4.3 for CVE-2026-102991, a medium-severity advisory. The
  build-time packages setuptools (84.2.1, GHSA-xmj3-9gf7-h52w) and filelock
  (4.4.1, 30 advisories) are updated too; neither ships in the images.
- The agent is built with Go 1.26.12 and `golang.org/x/net` 0.63.0 (with
  `x/crypto` 0.60.0 and `x/sys` 0.50.0), for eleven standard-library
  vulnerabilities in `net/http`, `crypto/tls`, `crypto/x509` and
  `net/textproto` that its code can reach, the latest being CVE-2026-97054.
  `x/net` also fixes two advisories in its `html` package (CVE-2026-78661,
  CVE-2026-97045), which the agent does not use. `gorilla/websocket` moves
  to commit d67f41855da4 for GO-2026-6278: v1.5.3 generated WebSocket mask
  keys with `math/rand`, and no tagged release has the fix yet. Update your
  agents along with the server.
- Updated frontend dependencies: `dompurify` 3.5.1 (two `SAFE_FOR_TEMPLATES`
  bypasses, GHSA-qm7q-q8h9-jg8q and GHSA-hrxw-jjj6-2g2j), `react-router`
  7.18.7, `i18next` 26.7.2 (GHSA-6jcc-5g8w-32mx) and `follow-redirects`
  1.16.2, which ship in the web app, and several build-time packages,
  including Vite 7.3.7 and `undici`. Moving to Tailwind 4 and lint-staged 17
  removes `braces`, for which every version carries a high-severity advisory,
  from the build tooling.

### Documentation

- The security verification checklist has a release-signature section. It
  covers what `install.sh` checks, when it accepts an unsigned release, and
  how to verify `SHA256SUMS.sig` by hand with OpenSSL 3. `SECURITY.md` says
  `SHA256SUMS` now covers the SBOMs.
- The air-gapped upgrade steps say to copy `SHA256SUMS.sig` along with the
  tarball and `SHA256SUMS`, when the release has one, and to keep the
  tarball's release file name.
- The Proxmox LXC guide requires Proxmox VE 8 or later for v0.4.7 and later.
  The uninstall guide covers the `sudo` re-run and the lifecycle lock, and its
  piped example uses `| sudo bash`.
- The `cb` command reference describes the new terminal output.
- The roadmap lists `cb-agent` on Windows (starting after v0.5.0) and on Apple
  silicon Macs, both as previews. The server stays Linux-only.
- A release bundle signing runbook for maintainers, in `docs/release/`.

## [0.4.6] — 2026-09-30

A security fix for session tokens, and a topology map patch: panels and menus
that would not close, a map that re-rendered continuously, and zoom that could
not show a large map whole. Also a themed approval dialog for new agents,
styling that had silently stopped applying across the app, clearer errors when
adding a Proxmox cluster, and a readable `cb resources`.

### Fixed

- The map no longer re-renders continuously. Since 0.2.x it re-rendered
  around a thousand times a second from page load, on every map, which cost
  CPU and made the panels below unreliable.
- The node details panel closes on the first click of its close button. It
  could take several clicks: the panel re-selected the node it had just
  closed, and a slight pointer movement during the click jumped the panel away
  from the button.
- The right-click menu on a node is laid out as a menu again. Its styles
  stopped being generated when the map moved in 0.4.2, so it stretched across
  the screen or did not appear at all. It, and the boundary and line menus,
  now close on a left click anywhere outside them, including on the canvas and
  on other nodes.
- The hover telemetry card opens beside the pointer rather than a few hundred
  pixels below it, and stays closed after its close button instead of
  reopening for whichever node was underneath.
- A large or wide map can be fitted into view whole. Automatic fits were held
  at 40% zoom and the canvas was bounded, so big maps could not be shown or
  panned in full. The saved zoom and position are now kept per map instead of
  one shared across every map.
- Adding a Proxmox cluster with the name, URL or API token left empty now says
  which field is missing. The Save button used to be disabled with no
  explanation, and the name's placeholder looked like a value already entered.
- The create-node dialog opens centred above the page. It fell into the lower
  half of the screen and needed a scroll, sat under the top bar and dock, and
  had bevelled buttons and inputs.
- Hover, focus and disabled states, translucent theme colours and borders apply
  again across the app. 35 style classes in 11 files, most of them in the map's
  menus and dialogs, were written in a form that produced no CSS at all, and
  bordered elements drew no border or the browser's bevel instead of the theme.
- The upgrade instructions for native and Proxmox LXC installs give the command
  that works, `install.sh --upgrade`. Several pages said `cb update`, which only
  updates the single-container image and refuses on a native install.

### Changed

- Approving a new agent happens in a themed dialog, from both the Add agent
  flow and Review on a pending row. It shows the agent's identity with a copyable
  fingerprint, flags a duplicate machine ID, and offers the hardware link and
  capability choices; it can also reject the agent. The approve step in Add
  agent used to approve with default capabilities only, and both screens
  rendered with unstyled browser controls.
- `cb resources` is readable. Output is grouped into usage, components, shared
  limits, attention, notices and what was not measured; CPU and memory show a
  capacity bar; each component's own RAM and CPU caps sit in its row instead of
  a separate list, and CPU sets or unlimited ceilings that constrain nothing are
  left out; totals missing some components say so once; low-level stalls below
  1% no longer raise attention; and services use one short name throughout. In
  a terminal it uses the web app's colours; piped output, `NO_COLOR` and
  `--json` are unchanged.

### Security

- Updated PyJWT to 2.15.1 for CVE-2026-101918. PyJWT signs and verifies the
  session tokens every sign-in issues, so this is the reason to upgrade.
- Updated `undici` (7.30.0) and `brace-expansion` (1.1.21, 5.0.12), both
  frontend development dependencies, for published denial-of-service and
  TLS-validation advisories. Neither ships in the application bundle.

### Documentation

- The README is rewritten around the current product, with new screenshots,
  the one-line install first, and the upgrade and `cb` command references
  corrected.
- ADR 0006 puts an npm installer CLI, `@blkleg/circuitbreaker`, on the road to
  1.0, superseding ADR 0004. Nothing is published to npm yet.

## [0.4.5] — 2026-09-29

Fixes a vault key rotation that cut off every enrolled agent, and adds
`cb resources` alongside the automation that now cuts and maintains each
release.

### Added

- `cb resources`: application resource accounting from the terminal — how much
  capacity the installation consumes, which components consume it, and whether
  resource limits are constraining it. It measures locally, so it still answers
  when the API or database is unhealthy, and reports what it could not measure
  as a coverage gap rather than hiding it. `--watch` for a live view, `--json`
  for scripts.
- A release is one dispatch and one approval: `make release-candidate` builds,
  gates and stages a draft, then waits for approval on the `release`
  environment before publishing — the tag is created last. A follow-up pull
  request then opens the next patch and rotates this file.
- A nightly ledger watch that keeps one `release-control` issue for ledger rows
  nearing expiry and overdue risk reviews, and a weekly cleanup of merged
  branches idle for more than 14 days.
- Discord notifications for workflow failures, recoveries and releases, and
  auto-merge for Dependabot patch and minor updates.

### Fixed

- Vault key rotation re-encrypts every value the vault holds. It previously
  re-encrypted an explicit list of locations and skipped the rest, so after the
  first automatic rotation (every 90 days) the server could no longer decrypt
  its own Noise static key and every agent `/link` handshake failed with
  `InvalidToken`. OPNsense and S3 backup credentials, OAuth and OIDC client
  secrets, integration API keys, certificate private keys, user OAuth tokens
  and hardware telemetry passwords were orphaned the same way. All of them are
  now re-encrypted in one transaction. **If you run enrolled agents on 0.4.4 or
  earlier, upgrade before your next rotation falls due.**
- OAuth and OIDC rotation failures log a fixed label rather than a value read
  out of the credential blob, closing a CodeQL data-flow alert.
- A malformed Discord mention id costs only the ping, not the notification.
- A failed login now takes the same time whether or not the email has an
  account. Real accounts ran one to three more bcrypt checks than a
  nonexistent email (the most with a custom client salt and MFA or a forced
  password change), and locked accounts ran none, so response time revealed
  which emails were registered.
- An account whose stored password hash predates the configurable client salt
  now gets its MFA challenge, or its forced password change, on the login that
  migrates it. That login previously issued a full session without either.
- Re-running the installer no longer stops at "System dependencies" when a
  package upgrade ships a new version of a config file the host has changed
  (dpkg's conffile prompt, first seen with pgbouncer on Ubuntu).
- An installer that stops unexpectedly now says so, with the exit code, the
  phase, the failing file and line, the log tail and diagnostics, instead of
  returning to a bare prompt. Ctrl-C is reported as an interruption.
- The server no longer hangs on shutdown when the daily update check is
  cancelled mid-fetch.

## [0.4.4] — 2026-09-27

Replaces the PyInstaller onefile that 0.4.3 still shipped with a hermetic
python-build-standalone tree shared by the tarball, packages and mono image,
adds stage/activate/rollback for upgrades, and publishes through
nightly → candidate → stable channels (tag last).

### Added

- Hermetic native runtime: a pinned python-build-standalone tree under
  `/opt/circuitbreaker/` (own interpreter, wheels, launcher). Packages symlink
  `/usr/local/bin/circuit-breaker` into that tree; the mono image rebuilds from
  the same pins and must share `runtime_digest`.
- Installer stage → activate → verify → finalise, with `python.prev` held until
  `/readyz` succeeds; `install.sh --channel stable|candidate`; uninstall via
  install-identity on both layouts.
- Release channels: `:nightly` from green `dev`, draft `candidate`, and
  `stable` promote that retags the same digest (tag created last).

### Fixed

- A `stable` promote can see the draft release it verifies. The
  `promote-verify` job ran with `contents: read`, and GitHub lists draft
  releases only to tokens with push access, so every promote failed with
  "has no draft to promote".

## [0.4.3] — 2026-09-23

Fixes the defect that made 0.4.2 unusable, and closes the gap in the release
pipeline that let it ship.

`v0.4.2`'s native binary did not contain the application. PyInstaller builds
from a static import graph, and `app.main` was reached only through the string
`"app.main:app"` handed to `uvicorn.run`, so it was silently dropped. Every
release gate was green, because the only thing any of them executed was
`--version` — which `start.py` resolves from an embedded file and returns on
before the application is ever imported. The artifact was signed, attested,
SBOM'd, scanned and version-parity-checked, and empty.

### Fixed

- The native binary contains the application again. Verified by archive
  inspection: 3,630 modules with `app.main` present, against 3,261 without it
  in the published 0.4.2.
- PostgreSQL now starts on Arch. `pacman`'s `postgresql` package never creates
  `/run/postgresql`, unlike apt's `postgresql-common` and the PGDG dnf
  packages, so the server died immediately on its socket lock file. The
  directory is now this project's responsibility on every distro.
- nginx configuration is applied on Arch. Arch's `nginx` package ships neither
  `conf.d/` nor an include for it, so the installer's config was written to a
  directory that did not exist — and where the include was missing it would
  have been silently ignored rather than failing loudly.
- The installer's progress display no longer erases real output. The upgrade
  path's success banner, including the URL block, was being truncated.
- The remaining time estimate no longer reports "taking longer than expected"
  around three seconds into every run.
- The pre-flight phase is written to the install log. It previously reached no
  file at all, so a failure there named a log that did not exist.
- `cb info` and `cb doctor` tell a missing install identity apart from one
  they are not permitted to read, naming the path and suggesting `sudo`; the
  JSON output carries the unreadable path.
- A Docker socket proxy timeout at startup is a warning, no longer fatal: the
  proxy only feeds opt-in container telemetry.
- Worker services are granted the ambient capabilities they exec into, and a
  worker exiting no longer deletes the backend's runtime directory.
- The security scan distinguishes a scanner that failed from one that found
  something, rather than reporting an engine crash as findings.

### Added

- `circuit-breaker --selftest` resolves the ASGI target the way uvicorn does
  and imports every worker module and the migration entrypoint. It needs no
  database, broker or network. The build refuses to stage a binary that fails
  it, the release gate runs it on the installed artifact, and `cb doctor`
  exposes it to operators.
- A redesigned install experience: seven phase headlines with durations, a
  themed progress bar, and elapsed and remaining time. `--verbose` restores the
  previous per-step output, and non-interactive installs get plain timestamped
  lines. Every detail line still reaches the install log in all three modes,
  and a failed install now prints a phase ledger and replays the log tail
  before its diagnostics.
- `cb diag bundle` collects the install log, doctor output, self-test result,
  unit states, journal and redacted configuration into one file for reporting
  problems. It fails closed rather than emitting anything unredacted.
- Release verification: the tarball is smoked, the installed package is booted
  and probed at `/readyz`, the published release is re-downloaded and verified
  from its own URLs, and a release-readiness checklist blocks publication.
- The installer is now executed end to end in CI, across Ubuntu, Debian,
  Fedora, Arch and Rocky.
- Non-interactive uninstall options (`--purge`, `--keep-data`, `--help`),
  covering both native and packaged installs.
- A release dry run that exercises packaging, install, startup, authentication,
  upgrade and cleanup without publishing anything.

### Security

- `cb diag bundle` and `cb doctor` no longer emit credentials. Four shapes this
  codebase actually writes were escaping redaction: empty-userinfo URLs
  (`redis://:password@…`), driver-qualified schemes
  (`postgresql+asyncpg://…`), `http(s)://user:password@…`, and key names such
  as `CB_REDIS_PASSWORD`. Doctor evidence was also stored unredacted on its
  success path.

## [0.4.2] — 2026-09-20

> **This release is defective. Use 0.4.3.** The `v0.4.2` native binary was built
> without `app.main` in it, so every native install fails at startup with
> `Error loading ASGI app. Could not import module "app.main"`. Verified against
> the published artifact: its PyInstaller archive carries 3,261 modules and
> `app.main` is not among them. The cause and the gates that now prevent it are
> described under 0.4.3.

### Added

- The **Intelligence** page now delivers what its navigation entry always
  promised. It opens on a **Vulnerabilities** tab: the fleet vulnerability
  console, one assessment state per assessable entity (hardware, compute
  units, services) with fleet counts that keep readiness apart from findings —
  an entity that cannot be assessed is counted as **Needs identity**, never
  folded into a number that could read as clean. The counts and per-row states
  come from the same evaluation code as the entity panel behind them, so the
  two cannot drift. Rows expand to the full entity panel's findings and
  evidence, fetched by the same call; a rack of identical hosts is assessed
  once and reported on every row; and every degraded state — no feed, stale
  feed, capped pass, air-gapped install — renders as itself, never as an
  all-clear. The capacity and right-sizing content that used to be the whole
  page moves to an **Operations** tab, deep-linked with `?tab=`.
- An entity the console reads as **Needs identity** can be corrected without
  leaving the fleet. The revision-checked identity drawer opens from the row,
  accepts whatever the operator types, keeps every entered value on a failed
  save, and refetches the whole fleet on success so the summary above the
  table is never locally recomputed guesswork.
- Flapping hardware is visible for the first time. `run_flap_detection` has
  recorded and resolved flap incidents on every analytics pass since it
  shipped, and no endpoint or page ever read them. `GET /api/v1/intel/flap-incidents`
  now serves that history, and the Operations tab shows the flapping asset,
  its transition count and the window it flapped in. While there, a capacity
  forecast projected to saturate inside its warning threshold is finally
  distinguished on the page — the warning existed only as a `data-warning`
  attribute no stylesheet read — and the three analytics lists load
  independently, so one dead endpoint no longer blanks the other two panels.
- The metric alerting engine finally has a surface. Its catalog, CRUD,
  evaluation and scheduling shipped complete — routes mounted, worker
  registered, unit tests green — and every request an operator could make of
  it was unreachable: no page created a rule, showed one, or reported that one
  was firing. The Monitors page is now a two-tab shell, and its **Alert rules**
  tab lists rules with the six assessments the evaluator actually decides
  (not "OK"/"Alerting"), creates, edits and deletes them with the server's own
  gates mirrored — admin writes, destination required to enable,
  revision-checked saves that keep every entered value — and previews a
  prospective rule against the samples already stored before it is switched
  on. The two places the engine deliberately declines to fabricate a recovery
  (editing or deleting a firing rule) are stated where they happen instead of
  left as surprises. See [docs/metric-alerts.md](docs/metric-alerts.md).
- A rule that is not evaluating now says **why**. `metric_alert_states` recorded
  the assessment and discarded the evaluator's reason for it, so three separate
  problems — the host has never reported this metric, it has stopped reporting
  recently enough, or it reports with gaps too wide to measure a breach across
  — all surfaced as one word, with three different fixes behind it. The reason
  is persisted alongside the assessment and carried on the rule list, so every
  reader gets it rather than only an admin who opens the evaluation preview.
  Migration `0116_metric_alert_reason_code` adds the column; it is nullable
  with no backfill, and a rule the evaluator has not reached since the upgrade
  reads *"has not been evaluated yet"* rather than borrowing an explanation it
  was never given. The scheduled evaluator fills each rule in on its next pass.

### Changed

- The vulnerability panel on hardware, compute and service detail views no
  longer renders an empty result as **No known vulnerabilities**. It consumes
  the assessment contract the server already shipped: readiness first (feed
  missing/incomplete/stale, identity missing, version scheme unsupported),
  then the matched identity with its provenance and revision, then findings
  with the CPE evidence and version bounds that produced them. A completed
  assessment with no matches reads **No matches in this assessment**, with an
  explicit caveat that it is not a safety guarantee; a stale feed keeps its
  findings visibly stale. Editors can correct the identity in place — the
  save is revision-checked, keeps entered values on failure, and re-assesses
  immediately (plans 04; see `docs/business_intelligence.md`).
- The **Impact** panel now explains itself instead of showing bare counts.
  Every listed asset can show the typed, provenance-tagged path that connects
  it; a small focused graph (theme-aware, bounded) sketches the same shape;
  inferred relationships are opt-in and labelled when any exist; physical
  links and network memberships are listed separately as connectivity and are
  never counted as impact; and a traversal that stopped at a node/depth/edge
  limit says so — "no dependents found before the traversal limit" is not
  rendered as "nothing depends on this" (plan 06).

- An agent that removed itself with `cb-agent uninstall` now reads as
  **Uninstalled** rather than *Revoked* across the fleet table and the agent
  page, and no longer tells you to go and clean up a host that has already
  cleaned itself up. `AgentSummary` carries `revoked_at`, `revoke_reason` and a
  derived `revoked_by` to distinguish the two (`9f855ad6`).
- Saved map layouts are now versioned behind a `layoutCodec`
  (`schemaVersion: 2`). It reads both older on-disk shapes and writes view
  options nested and flat, so a self-hoster running a rebuilt frontend against
  an unrestarted server, or rolling back a release, keeps reading a layout it
  understands (`454f70c6`).
- `scripts/check_version_parity.py` gained `--write`, and `make version-sync`
  now propagates a `VERSION` bump to every registered file mechanically
  instead of by hand (`ef729552`).

### Fixed

- The Alert rules tab pointed at a place that does not exist. Its
  "no notification destination" banner named **Settings → Notifications**, and
  there is no such tab — destinations are created by the notifications manager
  that Settings renders inside **Integrations**, while `/notifications` is the
  delivery feed, where an operator following the instruction would have arrived
  unable to do what it asked. The banner and the editor's inert *Enabled*
  control now link straight to the page that creates one.

- The navigator's search field no longer draws a permanent outline. `main.css`
  sets `*:focus-visible { outline: ... !important }` as an app-wide baseline,
  and the field is focused the moment the overlay opens — a text input matches
  `:focus-visible` whenever it is focused — so the ring was always on and read
  as a border around the box rather than as a focus cue. The caret does that job
  for a text field, and it is the only element in the panel that has one; every
  other control keeps its ring.

- Secondary text is legible in every theme. `applyTheme` wrote each preset's
  `text` and `textMuted` straight through, so legibility was whatever the
  palette author's eye had settled on: across the shipped presets, 20 of 28
  preset/mode pairs put muted text below WCAG AA's 4.5:1 against the surface it
  sits on, 8 were below 3:1, monokai's dark muted was 1.74:1, and
  `solarized-dark` managed 3.19:1 with its primary text. Both tokens are now
  floored to AA against every surface they can land on, blending toward black or
  white only as far as the threshold requires — a colour that already passes is
  written through untouched, so palettes keep their hue wherever the hue was
  readable. The navigator showed this worst, being almost entirely group labels,
  row descriptions, category filters and footer hints, but nothing about it was
  navigator-specific. The axe suite now opens the navigator and scans it under
  the three worst presets; it had never scanned that surface at all, because
  every page scan runs with the overlay shut.

- `tests/build/test_install_docker_staging.py` no longer hangs forever. The
  harness runs the shipped `stage_docker_deploy` with `curl`, `docker` and `ip`
  stubbed, but not the `install … || sudo install …` pair that writes
  `/usr/local/bin/cb` — so the test reached a real `sudo` and blocked on a
  password prompt on any host that asks for one, taking `make verify-full` with
  it. Both are stubbed now, the sandbox's working directory is pinned so the
  shipped code's `$(pwd)` lookups do not depend on where pytest was invoked
  from, and a test asserts the escalation never happens. The file runs in under
  a second.
- `apps/backend/src/app/security/endpoint_inventory.json` records
  `GET /api/v1/admin/diagnostics`, which shipped in `67dbefb8` without being
  added to the inventory. `test_full_endpoint_inventory_matches_runtime_routes`
  had been failing at "recorded 472 vs runtime 473" ever since. The endpoint is
  gated by `require_role` and `require_auth_always`; recording it changes no
  policy.
- `test_cb_admin_surface.py`'s native-CLI cases work against the current `cb`.
  `67dbefb8` replaced `deploy/cli/cb` with the unified, identity-gated CLI, and
  the test still supplied the old `CB_BIN` variable and no install identity, so
  all four admin groups failed on the identity gate before reaching the binary.
  The test now provisions a `package`-mode identity through `CB_IDENTITY_PATH`
  — which also stops a host's own `/etc` identity leaking into the test — and a
  new case covers the gate refusing a host that has none.
- Playwright no longer runs the whole browser suite against a stranger. The
  preview port (4173) is reused outside CI without checking what answers on it,
  so an unrelated server holding that port silently became the system under
  test: every spec failed in `waitForRouteSettled`, which looks precisely like
  an application regression. A `globalSetup` now refuses that case up front and
  names what actually answered, and `CB_E2E_PORT` moves the suite to a free
  port.

- The global navigator's highlight now follows the pointer. It was driven by the
  arrow keys alone and rows had no hover treatment at all, so hovering gave no
  feedback and Enter opened whichever row the keyboard had last selected rather
  than the one under the cursor. Rows select on pointer movement — deliberately
  on `mousemove` rather than `mouseenter`, so a list scrolling under a
  stationary pointer cannot take the selection away from the keyboard.
- The navigator no longer discards your selection when asset results arrive.
  Entity search is debounced ~200ms, and its results re-ran the effect that
  snaps the highlight to the best local match, so arrowing down during a search
  was silently undone a moment later. The snap now happens once per question;
  the same question with more results keeps the selection. Switching between
  All pages and Recent also starts from the top rather than keeping an index
  that pointed into the previous list.
- The navigator's active row is now exposed to assistive technology. Rows
  carried `id="navigator-option-N"` attributes generated for an
  `aria-activedescendant` that was never wired up, so a screen-reader user was
  never told which row was highlighted. The search field now names the
  highlighted row, whether the keyboard or the pointer moved it. It stays a
  `searchbox` rather than becoming a `combobox` with a `listbox` popup: a
  listbox may not contain the per-row pin buttons, and axe rejects that
  structure outright.
- Arrow keys and Enter no longer disagree in the navigator. Arrows moved the
  highlight from anywhere in the panel while Enter only opened the highlighted
  row when the search field had focus, so after tabbing to a row the two
  diverged. Arrowing now returns focus to the search field.
- The navigator's selected row is no longer distinguished by colour alone; it
  carries an inset edge bar as well.

- The Docker sources panel no longer reports a source as **Synced** when it has
  no idea how the last sync went. `GET /discovery/docker/sources` returned only
  attempt/success timestamps, so a run's outcome was knowable exclusively to the
  browser session that had clicked Sync itself; every other page load fell
  through to "The daemon was reachable and reported 0 container(s)" — including
  for a daemon whose last enumeration failed, which is precisely the
  empty-versus-failed conflation the source-oriented surface was built to end.
  A source now carries its `last_run`, so first load tells the two apart, and an
  attempted source with no run available is reported as **Outcome unknown**
  rather than as success.
- A queued Docker sync no longer sticks at **Sync queued** forever. The panel
  fetched the run once at queue time and never refreshed it, so a completed run
  kept rendering as in-flight and its Sync button stayed disabled until a full
  page reload. Run state now comes from the server on every reload, and the
  locally queued run is dropped as soon as the server speaks for that source.
- A Docker source's container list that could not be *loaded* is no longer
  rendered as a source that reported *no containers*. The failed request is
  reported as unreadable, and the rest of the panel still renders.
- `POST /discovery/docker/sync` now accepts an optional `source_id`, and the
  per-source Sync button sends the source it belongs to. It previously accepted
  the source id from the card and discarded it, always syncing whichever daemon
  was configured at that moment. Posting no body still syncs the configured
  daemon, so the settings entry point and older clients are unaffected.
- Correcting a vulnerability assessment identity for the first time no longer
  fails with a spurious "The identity changed while you were editing." An
  identity read from inventory reported revision 1 while the server compares a
  correction against the operator-override row's revision, which is 0 until one
  exists — so every first correction conflicted with itself. An uncorrected
  identity now reports revision 0, and the panel shows no revision for one that
  has never been corrected, since the number counts corrections.
- The **Set identity** button in the vulnerability panel now opens a form. It
  rendered whenever an entity had no identity at all, but the form behind it was
  gated on an identity already existing, so the button did nothing.
- A notification delivery result now names the destination it belongs to. The
  Notifications page renders one shared result panel above the table and titled
  it by provider alone, which cannot distinguish one of several Slack
  destinations.
- `credential_unavailable`, `delivery_error`, and `request_failed` delivery
  outcomes now carry a next action. All three are emitted in practice and had no
  entry in the guidance table, so they reached the operator with a reason and
  nothing to do about it.
- The Notifications page read a tested sink's provider from a `type` field the
  API does not return (it is `provider_type`), so a failed test request was
  attributed to "The destination" rather than to the provider.

- An agent no longer tears down its own link while applying a self-update.
  The update used to run inline on the `/link` event-loop goroutine, so a
  download occupied the connection's only worker for up to two minutes:
  heartbeats stopped, inbound frames stopped being read, and the backend's
  60-second dead-link deadline routinely closed an otherwise usable
  connection mid-update. Updates now execute on a dedicated serialized worker
  — one at a time, a second instruction refused with an explicit
  `update already in progress` failure — and every `update.status` report
  crosses back to the event loop through a channel, so the one-writer rule
  and sequence ownership stay where they were. The `succeeded` report is
  also durable now: it used to be written to the socket immediately before
  `syscall.Exec`, where a connection drop discarded it with no process left
  to retry it, so the server could miss the outcome of an update that
  actually landed. The outcome is persisted before the live send and
  replayed by the re-exec'd process after its first accepted `hello.ack`;
  the backend accepts the replay idempotently, without a duplicate timeline
  event, and a genuinely new attempt at the same version still records
  normally. A `SIGTERM` mid-download now cancels the HTTP request instead of
  waiting out the two-minute timeout (see
  `docs/design/2026-09-16-agent-deployment-connection-plan.md`).
- The Sigma map renderer requested a `format: 'sigma'` payload the backend has
  never supported, so it silently rendered nothing (`45a49a66`).
- Map node deletion was restored: the delete-target lookup indexed a `Map`
  with bracket syntax, which always read `undefined` and silently disabled
  delete for every node (`abd59cc6`).
- Map tag and hardware-role filters are now composed as a single predicate;
  previously the hardware-role filter's effect ran after the tag filter's and
  overwrote its result for hardware nodes (`c60d2698`).
- `useMapDataLoad` now rejects a topology response superseded by a newer
  request instead of letting a slower, older response overwrite the canvas
  with stale nodes and edges (`97570315`).
- The Cloud View toggle no longer races the map's own topology re-fetch,
  which could apply the toggle's node transform twice with no ordering
  guarantee (`3a8c9213`).
- The Sigma map renderer is now scoped to the active map and its include
  tokens; it previously fetched an unscoped graph and built its type filter
  from the wrong keys, so it could show entities from other maps (`ab575787`).
- The UI no longer loads its web fonts from Google Fonts — all seven families
  are now self-hosted, so a `CB_AIRGAP=true` install no longer makes an
  outbound font request (`e0223e8b`).
- `cb-agent uninstall` reported "Notified the server (agent record marked
  revoked)" on every run while the server never revoked anything. The agent
  closed the WebSocket immediately after writing its uninstall frame, and the
  server's close handshake completed before it had read that frame, so the
  notification was discarded — an uninstalled agent stayed `active` forever.
  The command now waits for the server's delivery acknowledgement, says so
  truthfully when it does not arrive (naming the agent you have to revoke by
  hand), and exits non-zero in that case (`cae1df31`).
- The `/link` stream now flushes a pending delivery acknowledgement before a
  status change ends the connection. The uninstall frame's own handling revokes
  the agent, so the connection was dropped before the acknowledgement for the
  frame it had just committed went out — reporting a completed uninstall as
  unconfirmed (`0290dc87`).
- An agent-initiated revoke now cancels the agent's in-flight discovery
  dispatches and pushes the status change to open fleet views, both of which the
  operator-initiated revoke already did (`2fa11b71`).
- A `/link` peer that disconnects during the hello exchange is now an ordinary
  disconnect rather than an unhandled ASGI exception with a full traceback per
  occurrence (`4f25e7cf`).

### Security

- `anyio` moved to 4.14.2, the fixed release for CVE-2026-63374 (`TLSStream`
  encoded host names with IDNA 2003, which can enable TLS certificate spoofing)
  and CVE-2026-64847 (process-pool workers could block indefinitely on undrained
  stderr). The lock had resolved `anyio>=4.0,<4.15` to 4.12.1 when that upper
  bound was added for Starlette's `TestClient`, and nothing re-resolved it once
  4.14.x shipped. The bound is still required — `starlette.testclient`
  references `anyio.abc.BlockingPortal`, which 4.15.0 deprecates, and with
  `filterwarnings = error` that is a collection failure rather than a warning —
  so the floor moved and the ceiling stayed (`727fe374`).

- The backend's three dependency files are now held to one story, because each
  is read by something different: CI installs from `pyproject.toml`, every
  shipped image installs `requirements.txt`, and the security gate's `pip-audit`
  step audits that same generated file. The vulnerable `anyio` was therefore in
  the containers while the environment the tests ran in had already resolved
  past it, and a floor raised in `pyproject.toml` alone would have left it
  there. `tests/build/test_backend_dependency_pins.py` now fails if
  `requirements.txt` stops matching what `scripts/gen_requirements.py` renders
  from `poetry.lock` — hand-editing the pins is the tempting way to green the
  gate, since that is the file `pip-audit` reads — or if any pin in it falls
  outside the constraint `pyproject.toml` declares (`727fe374`).
