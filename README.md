# kekkai

kekkai (結界, "barrier") is [ai-jail](https://github.com/akitaonrails/ai-jail) -- the
bubblewrap sandbox for AI coding agents -- with a patch series on top, renamed so the two
can no longer be mistaken for each other. It is what Zeo runs its agents in.

This repository holds no fork of the source. It holds:

- `upstream` -- the ai-jail release the series applies to (tag and commit);
- `patches/kekkai-<version>/` -- the series: a `series` file naming the apply order, and
  one patch per feature, each with its reasoning in the prose above its first diff;
- `scripts/` -- the tooling that proves and maintains the series;
- `packaging/gentoo/` -- the `sys-apps/kekkai` ebuild that ships it. It fetches the series as the release asset of its revision's tag, so the overlay keeps no patch.

## The series (3.10.0)

| Patch | What it adds |
|---|---|
| `ai-jail-chromium-launcher-caps` | the desktop launcher gets the network and a display |
| `ai-jail-resource-limits` | whole-sandbox `--memory`, `--max-tasks`, `--cpu-quota` |
| `ai-jail-state-root` | `--state-root`: the sandbox's `$HOME`, `/tmp` and Claude config on disk |
| `ai-jail-mask-host` | `--mask-host`: a host view sized to the sandbox's limits |
| `ai-jail-host-view-extra` | its identity layer, `--overlay-system` |
| `ai-jail-syscall-view` | `--syscall-view`: `uname(2)`/`sysinfo(2)` answered by the jail |
| `ai-jail-minimal-etc` | `--minimal-etc`: an allowlisted `/etc` |
| `ai-jail-hostname` | `--hostname` |
| `ai-jail-secret-https` | `--secret` into HTTPS through a per-launch CA |
| `ai-jail-ssh-proxy` | SSH through filtered egress |
| `ai-jail-secret-scope` | scoped secret substitution |
| `ai-jail-nested-ro-maps` | a read-only `--map` directly inside a `--rw-map` stays read-only |
| `kekkai-sys-allowlist` | `/sys` as an allow-list under `--mask-host`; `--kernel-release` |
| `kekkai-mask-host-leaks` | `--mask-host` hides the boot line, `/proc`'s buses and machine files, the session's `XDG_*`; `--minimal-etc` gets its own accounts and, with `--overlay-system`, no `/etc` mount names the disk |
| `kekkai-syscall-view-statfs` | `--syscall-view` answers `statfs(2)`/`fstatfs(2)` (`df`) and the 32-bit/x32 `uname` |
| `kekkai-claude-dir-dest` | `--claude-dir SRC:DEST`; no empty `DIR/claude` beside a given Claude folder |
| `kekkai-macos-capabilities` | off Linux, `--help` omits the options that build refuses |
| `kekkai-concurrent-launch` | launches at the same moment in one project share the `.ai-jail` placeholder instead of failing |
| `kekkai-forward-host` | `--forward-host LISTEN=HOST:PORT`: one port of one host of the network on the jail's loopback |
| `kekkai-rename` | the binary, package, store and data directory become `kekkai` |

The `ai-jail-*` patches are written against ai-jail and each is a candidate for an
upstream PR on its own; the other `kekkai-*` patches above the rename are too.
Only `kekkai-rename` is kekkai's alone, which is why it is last.

## Working on it

```bash
scripts/verify.sh                 # the series applies to pristine upstream, fuzz 0
scripts/prepare-tree.sh           # work/kekkai-3.10.0: baseline + one commit per patch
scripts/check-sync.sh <ebuild>    # an ebuild's PATCHES and what it ships (files/, or the tag's archive) match the series
scripts/refresh.sh --from 3.7.1 --to 3.8.0 --tag v3.8.0   # carry the series to a new release
scripts/patch-branches.sh --dry-run   # one upstream-PR branch per patch, in ./fork (gitignored clone)
scripts/stage-ebuild.sh /tmp/ovl  # sys-apps/kekkai in a scratch overlay, then check-sync
scripts/release-tarball.sh v3.7.1-r2  # the series at a tag as one archive + sha256 (the release asset)
scripts/ci-tree.sh <dest>         # the patched tree from the network alone (what CI's CodeQL job reads)
scripts/selftest.sh               # all of the above against a synthetic upstream
```

To change a patch: `prepare-tree.sh`, edit and test in `work/kekkai-<version>/` (on the
lab: `~/.config/lab/projects/kekkai-390.toml`), commit there, then regenerate that patch
from its commit, keeping the header (`git diff <parent> <commit> --no-renames`).

## Compatibility with ai-jail

See `src/compat.rs` in the patched tree. In short: the `ai-jail` store and data directory
keep working where they are (with a warning) until moved; `KEKKAI_QUIET` is read before
`AI_JAIL_QUIET`; the legacy `.ai-jail` project file keeps its name; the ebuild installs
`/usr/bin/ai-jail` as a symlink to `kekkai` for one release.

## License

The patches are derived from ai-jail and carry its license, GPL-3.0-only.
