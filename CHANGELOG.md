# Changelog

All notable changes to kekkai. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/);
a version is the upstream ai-jail release the series applies to, so `3.7.1` is ai-jail v3.7.1
plus everything below. Reconstructed on 2026-12-01 from the patch headers and the bentoo
overlay's history of `sys-apps/ai-jail`, where the series shipped before it had a name.

## [Unreleased]

## [3.10.3] — 2026-12-30

Packaged as `sys-apps/kekkai-3.10.3`. The ebuild fetches the series as the release asset
`kekkai-3.10.3-patches.tar.xz` of the tag `v3.10.3`.

### Security

- **`--protect-git-metadata` covers more**, with ai-jail v3.10.3: an absent `config.worktree`, submodules,
  sibling worktrees, and nested repositories that exist when the jail starts. The option is off unless asked
  for, and Zeo does not pass it.

### Changed (series `patches/kekkai-3.10.3/`, the pin `upstream` promoted to v3.10.3)

- **Carried onto ai-jail v3.10.3** (`cc4128c`). `status` and `--verbose` now warn about a bubblewrap older than
  0.12.0. On macOS, maps given through a symlink, `--docker` and the tools of the selected Xcode work. No
  dependency and no option changed: the ebuild's `CRATES` are 3.10.2-r1's.
- **`ai-jail-hostname`** is smaller: upstream took the jail's own `/etc/hostname` (`akitaonrails/ai-jail#314`)
  and creates its private files with mode 0600 from the start.
- **A symlinked `/etc/hostname`** still has its target covered in every jail, as in 3.10.2-r1. Upstream leaves
  it alone, which shows the host's name; that part of the patch stays ours.

### Evidence

- On the build host (2026-12-30), in the small machine of 3.10.1's evidence, nothing skipped and
  `test-hooks` on: 2241 passed, none failed, 16 ignored. Without `test-hooks`: 2190 passed, none failed.
- fmt and clippy `-D warnings` clean, with and without `test-hooks`; each of the 20 patches compiles at its
  place in the series. The same clippy for macOS, types only: nothing was linked or run on a Mac.
- `/etc/hostname` in real jails, as a regular file, as a symlink inside `/etc` and as one that leaves it: the
  jail's name (with `--minimal-etc` and a symlink, no name), never the host's, as with 3.10.2-r1. The two test
  files that read it also pass on a machine where it is a symlink, and fail there with upstream's rule.
- With the options that Zeo passes, in a real jail: 23 checks from the inside answer as they do with
  3.10.2-r1, and `--help` is 3.10.2-r1's, line by line.
- `sys-apps/kekkai-3.10.3` through Portage on the build host, from an archive built off a scratch tag:
  prepare, compile, test (1872 passed) and install.
- `verify.sh` 20/20, `selftest.sh` 34/34, `check-sync.sh` clean. `osv-scanner`: nothing known.

## [3.10.2-r1] — 2026-12-26

Packaged as `sys-apps/kekkai-3.10.2-r1`. The ebuild fetches the series as the release asset
`kekkai-3.10.2-r1-patches.tar.xz` of the tag `v3.10.2-r1`. The pin stays ai-jail v3.10.2.

### Added

- **`--secret-if-set KEY=host`**: `--secret` for a key the command can do without. When `KEY` is not
  set in the host environment, the jail starts without it and says so; `--secret` still refuses. It is
  for a program in front of the jail that lets a person choose, one by one, which secrets a launch
  gets: azukari 0.4 does, and Zeo's agents start with it.

### Evidence

- On the build host (2026-12-26): the suite passed, 2184 tests, none failed.
- `sys-apps/kekkai-3.10.2-r1` through Portage on the desktop, from an archive built off a scratch tag:
  prepare, compile, test (1868 passed) and install.
- The packaged binary in a real jail: with a key that is not set, `--secret-if-set` starts the command
  without it and `--secret` refuses; with a key that is set, the command gets a stand-in, not the value.
- `verify.sh` 20/20, `check-sync.sh` clean. `--help` is 3.10.2's but for the new option.

## [3.10.2] — 2026-12-26

Packaged as `sys-apps/kekkai-3.10.2`. The ebuild fetches the series as the release asset
`kekkai-3.10.2-patches.tar.xz` of the tag `v3.10.2`.

### Security

Both fixes came with ai-jail v3.10.2. Every earlier kekkai has the first defect, and those since 3.8.0
the second:

- **A cloud's metadata service could be reached** (`GHSA-g9fx-fm25-7pqp`). It hands out the
  machine's own credentials, and some clouds answer outside `169.254.0.0/16` (`fd00:ec2::254` on AWS,
  `100.100.100.200` on Alibaba Cloud). A host let through with `--allow-private-host`, or at the
  prompt, reached it when its name led there. The proxy now always refuses these addresses, also
  inside a NAT64 address. It matters on a machine in a cloud; any other has no such service.
- **`--protect-git-metadata` had ways around it** (`GHSA-xhv7-ff72-4jx9`): writing `.git/commondir`,
  rewriting a linked worktree's `.git` file and, on Linux, renaming `.git`. Git on the host then ran
  what the jailed process chose. The first two are read-only now and `.git` cannot be renamed. On Linux
  an absent `.git/commondir` is created with `./` in it, which changes nothing for git. Zeo does not
  pass this option.

### Changed (series `patches/kekkai-3.10.2/`, the pin `upstream` promoted to v3.10.2)

- **Carried onto ai-jail v3.10.2** (`d8de063`). It also lets `--ssh` reach the SSH agent on macOS,
  keeps `--harness` at the first run, and no longer lets a choice nobody reviewed there override a
  profile. No dependency and no option changed: the ebuild's `CRATES` are 3.10.1's.
- **`kekkai-forward-host`** refuses the metadata addresses through the egress proxy's own check and
  no longer keeps a list of its own.

### Removed

- **`kekkai-concurrent-launch`**: upstream has the whole fix (`akitaonrails/ai-jail#311`). The patch
  was a first version of it: 2 of 3200 launches at the same moment still failed, and a launch could
  take the mask on `.ai-jail` off a jail that was already running.

### Evidence

- On the build host (2026-12-26), in the small machine of 3.10.1's evidence, nothing skipped and
  `test-hooks` on: 2231 passed, none failed, 16 ignored.
- fmt and clippy `-D warnings` clean, with and without `test-hooks`; each of the 19 patches compiles at its
  place in the series. The same clippy for macOS, types only: nothing was linked or run on a Mac.
- Both defects, in real jails on the build host. A fake metadata service on eight addresses: 3.10.1 reached
  seven of them, 3.10.2 none, and an ordinary private host still answers. The three ways around
  `--protect-git-metadata` that the advisory names: none runs a command on the host.
- With the options that Zeo passes, in a real jail: 23 checks from the inside (denied files, `.git`, the
  limits, private hosts, `--forward-host`) answer as they do with 3.10.1, and `--help` is 3.10.1's, line by line.
- `sys-apps/kekkai-3.10.2` through Portage on the build host, from an archive built off a scratch tag:
  prepare, compile, test (1864 passed) and install.
- `verify.sh` 19/19, the series rebuilds the tested tree byte for byte, `selftest.sh` 34/34, `check-sync.sh`
  clean. `cargo audit` and `osv-scanner`: nothing known.

## [3.10.1] — 2026-12-24

Packaged as `sys-apps/kekkai-3.10.1`. The ebuild fetches the series as the release asset
`kekkai-3.10.1-patches.tar.xz` of the tag `v3.10.1`.

### Changed (series `patches/kekkai-3.10.1/`, the pin `upstream` promoted to v3.10.1)

- **Carried onto ai-jail v3.10.1** (`e9607ae`), a security release. The programs its supervisor
  runs outside the jail (`gh` for `--github`, `curl` for `--update-check`) come from trusted
  folders and no longer from `PATH`; `mise` trusts the project for the session and no longer
  writes that to the host's `~/.local/state/mise/trusted-configs`; host names that start with a
  hyphen are refused by the prompt and by restricted SSH. No dependency changed: the ebuild's
  `CRATES` are 3.10.0's. Every flag of v3.10.1 is in kekkai.

### Security

- **`ai-jail-resource-limits`, `ai-jail-ssh-proxy`**: `systemd-run` (`--memory`, `--max-tasks`,
  `--cpu-quota`) and `ssh-keygen` (an `--allow-host` with port 22) run outside the jail and were
  taken from `PATH`. With a folder of the project in `PATH` -- direnv's `PATH_add`,
  `node_modules/.bin`, `.venv/bin` -- a program that the jailed agent left there under one of
  those names ran on the host, as the user, at the next launch. Both are the system's trusted
  copies now, the rule v3.10.1 brings for `gh` and `curl`. Every earlier kekkai has the defect, and
  so had `sys-apps/ai-jail` with the same patches. Zeo starts kekkai with its own `PATH` and not
  the project's, so a folder of the project is in it only when Zeo itself was started from a
  terminal that had one.

### Fixed

- **The tests compile on macOS again**: one of `kekkai-forward-host`'s called a function that
  exists on Linux only, and the first build of the tests on a Mac (2026-12-24) stopped there.
  What only the Linux jail uses is marked as such, so a check for macOS with warnings denied is
  clean, tests included.
- The two `signals::tests` that failed since cargo 1.100 pass: v3.10.1 finds the built program
  wherever cargo put it.

### Evidence

- On the build host (12 cores, 2026-12-24), in a container that is a small machine -- systemd, a
  user with a session of its own, bubblewrap, network namespaces -- so that no test is skipped:
  2171 passed, none failed; with `test-hooks` 2221 passed and one failed. That one,
  `run_summary_preserves_exit_status_and_has_private_permissions`, is upstream's and fails the
  same way in plain ai-jail v3.10.1 and in 3.10.0-r1: it counts the files of the user's folder, and
  without `XDG_CONFIG_HOME` the jail makes its own `~/.config` there. With the variable set it passes.
- fmt and clippy `-D warnings` clean, with and without `test-hooks`; each of the 20 patches compiles
  at its place in the series.
- The planted programs, with the packaged builds: 3.10.0-r1 ran both as the user outside the jail,
  3.10.1 neither. The two new tests fail on the old code.
- With the options that Zeo passes, in a real jail: 23 checks from the inside (denied files,
  `.git`, the limits, private hosts, `--forward-host`) answer as they do with 3.10.0-r1.
- For macOS, tests included: clippy `-D warnings` clean, with and without `test-hooks`. Type-checked
  on Linux; nothing was linked or run on a Mac.
- `sys-apps/kekkai-3.10.1` through Portage, from an archive built off a scratch tag: prepare, compile,
  test (1858 passed) and install. `--help` is 3.10.0-r1's, line by line.
- `verify.sh` 20/20, the series rebuilds the tested tree byte for byte, `selftest.sh` 34/34,
  `check-sync.sh` clean. No dependency changed.

## [3.10.0-r1] — 2026-12-23

Packaged as `sys-apps/kekkai-3.10.0-r1`. The ebuild fetches the series as the release asset
`kekkai-3.10.0-r1-patches.tar.xz` of the tag `v3.10.0-r1`. The pin stays ai-jail v3.10.0.

### Added

- **`kekkai-forward-host`**: `--forward-host LISTEN=HOST:PORT` (`forward_hosts` in the trusted
  global config) leads one port of the jail's loopback to one port of one host of the network,
  private addresses included, for programs that do not use the egress proxy. A database client
  was the case: `--allow-private-host` opens the proxy only, and the client got "Network is
  unreachable". `kekkai --forward-host 5432=db.lan:5432 claude`, and inside the database is
  `127.0.0.1:5432`.
  - One port of one host: no wildcard, range or omitted port. A name is resolved outside at
    each connection; a loopback, link-local, multicast or cloud metadata answer is never
    dialled. Only an entry that names such an address itself opens it.
  - Trusted layers only: a project file can take entries away and never add one. The jail is
    told the port and not where it leads. 256 connections at once per entry.
  - Refused at launch: with `--network`, for a port below 1024, and when another entry,
    `--forward-port` or `--publish-port` uses the port.
  - `status`, `--dry-run`, the effective-access review (OPEN) and the audit log show it. Linux
    only; `--help` leaves it out elsewhere.

### Fixed

- **Tests only**: the suite failed now and then, nine tests at a time. Upstream's test of the
  `--ssh` plan moves `TMPDIR` for the whole process into a folder it then deletes, and the tests
  of `ai-jail-state-root` and `kekkai-claude-dir-dest` that run beside it made their folders in
  there. They hold the environment lock now while they read `TMPDIR`.
- **Tests only**: `claude_dir_destination_is_checked` expected `--claude-dir SRC:DEST` to be
  accepted everywhere, and macOS refuses a destination on purpose. The first build on a Mac
  (2026-12-23: 3.10.0 compiled and 1521 of 1522 unit tests passed) stopped at it.

### Evidence

- On the build host (12 cores, 2026-12-23): fmt and clippy `-D warnings` clean, with and without
  `test-hooks`; the suite 2161 passed without them and 2212 with them. Only the two
  `signals::tests` that fail in 3.10.0 too failed. The new tests ran 20 times over, no failure.
  With the guards of `kekkai-forward-host` taken out, 30 tests fail.
- In real jails, on the desktop: `forward_host` 7 passed (and 20 times over), `port_forward` 11,
  `port_publish` 7, none skipped. From inside, the port of `--forward-host` answered; the host's
  own address, its port on `127.0.0.1` and the machine's loopback did not.
- The test fix: the nine failures came in 1 of 40 runs of 3.10.0's series, in 5 of 40 with
  `kekkai-forward-host` and in 0 of 40 with the fix. The two modules alone: 200 of 200, 198 of
  200 and 0 of 200. Left as it is: upstream's
  `unanswered_prompt_is_closed_with_sigint_not_killed` gives a script 300 ms and failed in 4 of
  those 120 runs, 3.10.0's series included.
- `verify.sh` 20/20, the series rebuilds the tested tree byte for byte, `selftest.sh` 34/34,
  `check-sync.sh` clean on an archive built from a scratch tag. No dependency changed.
- Not run: macOS, and the package's Portage phases.

## [3.10.0] — 2026-12-19

Packaged as `sys-apps/kekkai-3.10.0`. The ebuild fetches the series as the release asset
`kekkai-3.10.0-patches.tar.xz` of the tag `v3.10.0`.

### Changed (series `patches/kekkai-3.10.0/`, the pin `upstream` promoted to v3.10.0)

- **Carried onto ai-jail v3.10.0** (`70c7c47`), which brings `HOST:PORT` for
  `--allow-private-host`, the reset of xterm modifyOtherKeys on exit (Ctrl+D printed
  `;5;100~`), harness names in `capabilities --json`, the warning when `--claude-dir` hides
  the global `CLAUDE.md`, and three macOS profile fixes. No dependency changed: the ebuild's
  `CRATES` are 3.9.0's. Every flag of v3.10.0 is in kekkai.
- **Narrower than 3.9.0**: an `--allow-private-host HOST` without a port now reaches a
  private address on 443 and 80 only; another port (SSH's 22 included) must be named there.
- **`kekkai-claude-dir-dest`**: that warning reads the `SRC` of `SRC:DEST`, and stays quiet
  when `DEST` is `~/.claude`, where its advice would make the file import itself.
- **`ai-jail-resource-limits`**: `--run-summary` has `limits` and `cgroup` (peak memory, OOM
  kills, refused forks), so a wrapper learns that a run died at `--memory` without reading
  stderr. Both are null without limits; `schema_version` stays 1.

### Security

- **`ai-jail-resource-limits`**: with `--memory`, `--max-tasks` or `--cpu-quota`, systemd wrote
  the jail's whole command line to the user journal, a literal `--env NAME=VALUE` included.
  The scope is now described by its unit name. Lines written by earlier versions stay in the
  journal until it rotates: rotate any secret passed that way.
- **`ai-jail-secret-scope`**: the real value of a `--secret` could reach the sandbox in a
  response header. Only the first response head was scrubbed, and a request with
  `Expect: 100-continue` makes that the `100 Continue`, not the final one. Needs a bound host
  that repeats the credential in a header, such as a redirect keeping a `?param` secret. Every
  head is scrubbed now. 3.9.0 is affected.
- **`ai-jail-secret-scope`**: a placeholder in a `TRACE` or `TRACK` request is refused, since the
  answer repeats the request in its body.
- **Packaging**: the ebuild requires `>=sys-apps/bubblewrap-0.12.0`. Older ones follow parent
  symlinks out of the sandbox during setup (GHSA-pxhw-h44j-8pfx), and `--state-root` keeps a
  home the sandbox wrote between launches.

### Fixed

- **Launches at the same moment in one project** (an agent, its probes, notebook kernels) failed
  on each other's files: `--state-root: cannot create ...: File exists`, and two errors about the
  `.ai-jail` placeholder. `ai-jail-state-root` and the new patch `kekkai-concurrent-launch` accept
  what the other launch made, after the same checks as before. Measured with 8 at once on a new
  state root: 30 of 200 failed, now 0 of 392.
- **`ai-jail-secret-scope`**: three end-to-end tests of `--secret`
  (`tests/phantom_secrets.rs`) failed since the patch landed, 3.9.0 included: they sent the
  placeholder in a header the scope refuses. Unseen because they need
  `--features test-hooks`, which the runs recorded below did not pass. They use `x-api-key`
  now, and a new test proves another header answers 400. The shipped code was right and
  did not change.

### Evidence

- On the desktop (8 cores, 2026-12-19), in an isolated `HOME` with the target directory
  inside the tree, so the real-jail tests run: `cargo test --features test-hooks` 2164 passed
  against upstream v3.10.0's 1933, the same three failing in both (two `signals::tests`,
  `run_summary_preserves_exit_status_and_has_private_permissions`). `verify.sh` 18/18, the
  series rebuilds the tested tree byte for byte, `selftest.sh` 34/34, fmt, clippy
  `-D warnings`, shellcheck and shfmt clean. A real jail with the host view, the limits and
  `--claude-dir SRC:DEST` ran. `osv-scanner` and `cargo audit`: no findings on either lock.
  Not run: macOS.
- The `--secret` fix: against a TLS server that answers `100 Continue` and then a redirect
  repeating the query, the sandbox got the real value before and gets the placeholder now;
  dropping the loop fails the new test.
- With the fix for simultaneous launches, the whole series: 2170 passed, the same three
  failing; `verify.sh` 19/19, clippy and fmt clean; 8 launches at once, 25 rounds: 0 of 200 failed.
- **The package** (Portage phases without root, scratch overlay, archive built from a local tag):
  `prepare`, `compile`, `test` (1818 passed, none failing: unit tests only, as before) and
  `install` end clean, with the files of 3.9.0. Portage's build path must stay short: a socket
  path over 108 bytes fails six tests, which then poison others.
- **Zeo 0.64.0 on that binary** (private Xvfb, stub agents, a real ipykernel): two agents started
  in the same second on a new state root, four launches, no collision; their limits are on the
  cgroup; a host outside the list is refused and reported; a notebook cell ran in its jail and
  saw nothing outside the project; quitting Zeo left no process.
- **Run the suite with a private `HOME`**: upstream's `tests/sandbox_escape.rs` does not
  isolate it, and writes project records and `no_status_bar = true` into the real store.

## [3.9.0] — 2026-12-17

Packaged as `sys-apps/kekkai-3.9.0`. The ebuild fetches the series as the release asset
`kekkai-3.9.0-patches.tar.xz` of the tag `v3.9.0`.

### Added

- **The series as a release asset** (`scripts/release-tarball.sh <tag>`): one
  `kekkai-<pvr>-patches.tar.xz` per revision tag, read from the tag and reproducible, with
  its sha256. A GitHub Release carries it from `v3.7.1-r2` on.
- **`kekkai-macos-capabilities`**: off Linux, `--help` leaves out the options that build refuses
  or ignores (`--state-root`, `--memory`, `--max-tasks`, `--cpu-quota`, `--cpus`, the
  `--mask-host` family, `--hostname`, `--egress-log`, `--publish-port`), so Zeo's `--help`
  probe stops passing them on macOS. The parser is unchanged. Hub
  `docs/ZEO-PLATFORMS-PROPOSAL.md` P2.

### Changed (series `patches/kekkai-3.9.0/`, the pin `upstream` promoted to v3.9.0)

- **Carried onto ai-jail v3.9.0** (`4533e29`), skipping a 3.8.0 release (Zeo workspace parity
  round 28, item 286). **Security:** v3.9.0's lock moves serde_json from 1.0.149 to 1.0.157,
  which fixes RUSTSEC-2026-0650 (stack overflow on an untrusted `Value`), reachable in the
  installed 3.7.1-r2 through `--bootstrap` reading the agent-writable Claude folder on the
  host (a denial of service of the next launch), plus RUSTSEC-2026-0649 and -0659 (not
  reachable). webpki-roots moves to 1. Also brings upstream's Stow-linked global config,
  WSL2 GPU, `--env-from-file` precedence and `--no-browser` egress.
- Carried by cherry-picking the 3.8.0 series onto the new baseline (three-way merge) instead of
  `refresh.sh`'s `patch -f`, which failed 25 hunks in 10 patches. Hand-resolved: two
  interface-list lines (`ai-jail-resource-limits`, `ai-jail-mask-host`); the `RoOverlay` arm of
  `host_exposures` in `ai-jail-host-view-extra`, which now says `false` (read-only) in
  upstream's new `(source, dest, writable)` shape; `ai-jail-secret-https`'s Cargo hunk beside
  `webpki-roots = "1"`, and its lock entries pointed at v3.9.0's syn (the old references made
  `--locked` fail); `kekkai-rename`'s Cargo files. `ordered_mounts` stays at 32 groups, with its
  regression test. Headers carry a "Rebased onto ai-jail v3.9.0" paragraph where a hunk's
  meaning changed.
- **`kekkai-rename`**: the messages that tell the user which command to run say kekkai (the
  project-directory refusals Zeo surfaces, the PTY's `fg` hint, the nested-Seatbelt error);
  two new upstream tests read the kekkai store; and a test (item 289) that a Stow-linked
  global config is masked and refused as a map source whichever store is in use -- kekkai's,
  the legacy `ai-jail` one, or kekkai's when both exist.
- **`kekkai-claude-dir-dest`** (item 287): tests that `--claude-dir SRC:DEST` from the command
  line splits into SRC and DEST through the merge, and that `--bootstrap` writes under SRC.
  The header says what to change when upstream `091df11` (master) reaches a tag.
- `patches/kekkai-3.7.1/upstream` keeps the 3.7.1 pin, so that series and the published
  `3.7.1-r2` ebuild still resolve; `packaging/gentoo/sys-apps/kekkai/kekkai-3.9.0.ebuild` is
  the ebuild (CRATES from the new lock; `ai-jail-host-ports` out, `kekkai-macos-capabilities`
  in).
- Evidence (bentoo-lab, `~/.config/lab/projects/kekkai-390.toml`, job
  `20261217-020156-615d87`): `verify.sh` 18/18 at fuzz 0; fmt and clippy `-D warnings`
  clean; 2105 tests passed against upstream v3.9.0's 1877, the same two `signals::tests`
  failing on both (the container), none failing in kekkai only; Red seen for items 287 and
  289 with the code mutated. Dry run of `kekkai --mask-host --minimal-etc -- true` binds the
  host view (`--ro-bind …/cpuinfo /proc/cpuinfo`, 40 binds over `/proc` and `/sys`); a real
  launch cannot run in the lab container (`bwrap: Can't mount proc`). `osv-scanner
  --lockfile` and `cargo audit` (database fetched 2026-12-16): no findings. Nothing ran on
  macOS or on this desktop.
- Evidence, re-run on this desktop for the release (2026-12-17, a scratch clone of `ec665df`):
  `verify.sh` 18/18, `selftest.sh` 30/30, shellcheck and shfmt clean; fmt and clippy
  `-D warnings` clean; `cargo build --release --locked` ok; `cargo test` 2085 passed against
  upstream v3.9.0's 1857, with the same 22 failures in both (the run sat inside an agent
  sandbox: no user namespaces for `tests/sandbox_escape.rs`, plus `signals::tests` and one
  `forge_auth` credential test), none failing in kekkai only. `osv-scanner --lockfile` and
  `cargo audit`: no findings. `release-tarball.sh v3.9.0`: 19 entries, built
  twice with the same bytes.

### Changed (series `patches/kekkai-3.8.0/`, superseded by 3.9.0 before release)

- **Carried onto ai-jail v3.8.0** with `refresh.sh`, which brings upstream's two macOS fixes
  (#270, #275). Hand-resolved: one interface-list line in `ai-jail-state-root`, the mount-group
  count in `ai-jail-mask-host` and `ai-jail-minimal-etc` (upstream added a group, now 32), two
  README rows of `ai-jail-secret-https`, and `kekkai-rename`'s Cargo files plus two new
  `CARGO_BIN_EXE_ai-jail` uses in `tests/dry_run.rs`.
- **`ai-jail-host-ports` dropped**: upstream merged it as `31b67f2` and wired it into preflight
  in `5ee1cbc` (#278), same syntax, so Zeo is unaffected.
- **`ai-jail-minimal-etc` gains a regression test** (Zeo workspace parity round 27, item 248):
  `mask_host_view_stays_bound_between_the_sys_masks_and_the_etc_seal` -- the host view's mount
  group is emitted, after the `/sys` masks and before the `/etc` seal, and under `--mask-host
  --minimal-etc` the view's `/proc/cpuinfo` is still bound. This patch rewrites the group list;
  a dropped group would fail nothing else. Bentoo-lab job `20261211-083944-68193d`: fmt and
  clippy `-D warnings` clean, the 16 `mask_host` tests pass; Red seen with the two groups
  swapped (job `20261211-084013-e7785a`). Eight later patches regenerated, metadata only.
- Evidence (bentoo-lab, `~/.config/lab/projects/kekkai-380.toml`, job `20261211-015406-dc1c76`):
  `verify.sh` 18/18; fmt and clippy `-D warnings` clean; 2076 tests passed against upstream
  v3.8.0's 1852, the same two `signals::tests` failing on both (the container), none failing in
  kekkai only; Red seen with the `--help` filter disabled. Nothing ran on macOS.

### Changed

- **The ebuild fetches the series** (`${WORKDIR}/${MY_PATCHES}`, the release asset of the tag
  `v${PVR}`) instead of keeping 850 kB of patches in the overlay's `files/`. The installed
  files are the same, so `3.7.1-r2` is not bumped. `check-sync.sh` follows: for such an
  ebuild it rebuilds the tag's archive and compares it with the series and with the
  Manifest beside the ebuild; a series edited after its tag is a drift.

## [3.7.1-r2] — 2026-12-02

Packaged as `sys-apps/kekkai-3.7.1-r2`. Found by reading a
`-r1` jail, run with Zeo's flags, from the inside.

### Fixed

- **`--mask-host` hides the boot line, the buses and the machine files**
  (`kekkai-mask-host-leaks.patch`): `/proc/cmdline` reads
  `BOOT_IMAGE=/vmlinuz ro` whether or not the caller masks it;
  `/proc/{bus,acpi,fs,tty,irq}` are empty (`lspci` lists nothing), as is
  `/proc/asound` unless audio is on; `config.gz`, `iomem`, `ioports`, `dma`,
  `consoles`, `mdstat`, `vmstat` and `buddyinfo` read empty; `/proc/softirqs`
  has one zeroed column per jail CPU instead of one per host CPU.
- **`--minimal-etc` gets its own accounts, and no `/etc` entry names the host's
  disk** (same patch): `passwd` and `group` list `root`, the user and `nobody`
  only (no `wheel`, `kvm`, `docker`, `libvirt`); with `--overlay-system`, each
  directory entry is a read-only overlay and each file a launch-time copy, so
  the encrypted volume's mapper name no longer appears once per entry in
  `/proc/self/mountinfo` and `df`. The binds of host directories (caches, the
  project, `--rw-map`, the state root, the Claude folder) and the helper's own
  bind still name it: an overlay with the host directory as its upper layer was
  measured and rejected (see the patch header).
- **`--mask-host` narrows the `XDG_*` environment** (same patch): only the base
  directories and `XDG_RUNTIME_DIR` are inherited, and `XDG_DATA_DIRS` is the
  default `/usr/local/share:/usr/share`; the seat, session, VT and desktop
  variables are dropped. `LC_*` stays; `--env` and `--inherit-env` win.
- **`--syscall-view` answers `statfs(2)` and `fstatfs(2)`**
  (`kekkai-syscall-view-statfs.patch`): `df` shows at most 256 GiB per
  filesystem (a tmpfs at half the memory limit) instead of the host's 953 GiB
  at 87 %, never more free space than the host has; the type is kept and the
  filesystem id salted per jail. The 32-bit and x32 `uname` calls are trapped
  too.

### Added

- **`--claude-dir SRC:DEST`** (`kekkai-claude-dir-dest.patch`, Linux): the host
  folder `SRC` is bound at `DEST`; `CLAUDE_CONFIG_DIR` and the Landlock rule name
  `DEST`, `--bootstrap` still writes to `SRC`. A plain `--claude-dir PATH` is
  unchanged. With `--state-root`, a `--claude-dir` no longer leaves an empty
  `DIR/claude` behind.

## [3.7.1-r1] — 2026-12-01

Packaged as `sys-apps/kekkai-3.7.1-r1`, in the overlay since 2026-12-01.

### Fixed

- **A read-only `--map` nested directly inside a `--rw-map` stays read-only**
  (`ai-jail-nested-ro-maps.patch`): `--rw-map S --map S/hooks` no longer drops the
  writable `S` with "ignoring rw-map that overlaps a read-only map destination"; the child
  is mounted on top of its parent. The parent is still refused, with a warning naming both
  paths and the reason, when a read-only map inside it is deeper than one level, missing,
  missing its mount point, or a symlink. An `--rw-map` at or under a `--map` is still
  refused, and a project `.ai-jail` still cannot open a writable parent around a trusted
  read-only map. Carried from the fork's `feat/nested-ro-maps`, re-derived onto 3.7.1.

### Added

- **A trust-store regression test** in `ai-jail-secret-https.patch`: without an extra
  root, a TLS chain to a root that is not in webpki-roots ends in a 502 and the secret is
  never sent. Carried from the fork's `chore/webpki-roots`. It makes this patch differ
  from the copy `sys-apps/ai-jail-3.7.1-r2` shipped.

## [3.7.1] — 2026-12-01

The first release under the kekkai name: the twelve patches `sys-apps/ai-jail-3.7.1-r2`
shipped, byte for byte, plus two of kekkai's own. Packaged as `sys-apps/kekkai-3.7.1`, in the
overlay since 2026-12-01.

### Added

- **`/sys` allow-list under `--mask-host`** (`kekkai-sys-allowlist.patch`): `/sys` is a
  read-only tmpfs holding the sandbox's own cgroup, the synthetic CPU tree and
  `/sys/kernel/mm/transparent_hugepage`, instead of the host's whole sysfs. With GPU
  passthrough it also holds `/sys/class/drm`, `/sys/bus/pci`, `/sys/dev/char`, the PCI roots
  and `/proc/driver/nvidia`. `/proc/modules`, `/proc/devices` (kept with the GPU) and
  `/proc/misc` read empty and `/proc/driver` is hidden.
- **`--kernel-release <STRING>`** (with `--mask-host`): the release the sandbox reads in
  `/proc/sys/kernel/osrelease`, `/proc/version` and, under `--syscall-view`, `uname(2)`.

### Changed

- **Renamed to kekkai** (`kekkai-rename.patch`): binary and package `kekkai`, the trusted
  store `$XDG_CONFIG_HOME/kekkai`, the data directory `~/.local/share/kekkai`, the systemd
  scope `kekkai-<pid>`, the `kekkai-chromium` launcher. An `ai-jail` store or data directory
  that exists alone is still used, with a deprecation warning; `KEKKAI_QUIET` is read before
  `AI_JAIL_QUIET`. The ebuild installs `/usr/bin/ai-jail` as a symlink for one release.

### Carried from `sys-apps/ai-jail` (the overlay's revisions, oldest first)

- 2026-09-07 — the desktop launcher grants the network and a display
  (`ai-jail-chromium-launcher-caps.patch`).
- 2026-11-21, 3.5.0-r1 — whole-sandbox `--memory`, `--max-tasks`, `--cpu-quota` in a
  systemd user scope, with the exit report (`ai-jail-resource-limits.patch`); `--state-root`
  for the sandbox's `$HOME`, `/tmp` and Claude config (`ai-jail-state-root.patch`).
- 2026-11-22, 3.5.0-r2 — `--mask-host`: synthetic CPU, memory, load and uptime sized to the
  limits, only the sandbox's own cgroup, no DMI, a kept machine id (`ai-jail-mask-host.patch`).
- 2026-11-23, 3.5.0-r3 — its identity layer (kernel strings, os-release, swap, disks,
  crypttab, NUMA, modules, boot id, a time namespace) and `--overlay-system`
  (`ai-jail-host-view-extra.patch`).
- 2026-11-23, 3.5.0-r4 — `--syscall-view`: `uname(2)` and `sysinfo(2)` answered through a
  seccomp user-notify filter (`ai-jail-syscall-view.patch`).
- 2026-11-24, 3.5.0-r5 — `--minimal-etc`: `/etc` as a tmpfs holding a run-time allowlist
  (`ai-jail-minimal-etc.patch`).
- 2026-11-24, 3.5.0-r6 — `--hostname`, and the sandbox's own `/etc/hostname`
  (`ai-jail-hostname.patch`).
- 2026-11-24, 3.7.0 — the stack rebased onto upstream v3.7.0; `--cpus` and `--rlimit` became
  upstream's (#253, #254).
- 2026-11-27, 3.7.1-r1 — explicit ports in `--allow-host` (`ai-jail-host-ports.patch`);
  `--secret` injected into HTTPS through a per-launch, name-constrained CA
  (`ai-jail-secret-https.patch`).
- 2026-11-27, 3.7.1-r2 — SSH through filtered egress for an allowlisted `HOST:22`
  (`ai-jail-ssh-proxy.patch`); scoped secret substitution after the Zeo 0.31.0 security
  review (`ai-jail-secret-scope.patch`).

[Unreleased]: https://github.com/zeo-workspace/kekkai/compare/v3.9.0...HEAD
[3.9.0]: https://github.com/zeo-workspace/kekkai/releases/tag/v3.9.0
[3.7.1-r2]: https://github.com/zeo-workspace/kekkai/releases/tag/v3.7.1-r2
[3.7.1]: https://github.com/akitaonrails/ai-jail/releases/tag/v3.7.1
