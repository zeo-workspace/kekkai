# `kekkai/` — ai-jail as a patch series

How kekkai connects to Zeo and the rest of the chain is written in the hub's `CLAUDE.md`
(`../CLAUDE.md`), and only there. This file describes the inside.

## What is here

| Path | Is |
|---|---|
| `upstream` | the pin: upstream tag, tag object, commit, archive name. The one place a version lives |
| `patches/kekkai-<v>/series` | apply order; comments allowed. The first twelve mirror `sys-apps/ai-jail-3.7.1-r2` byte for byte, except `ai-jail-secret-https` (one test added in 3.7.1-r1) |
| `patches/kekkai-<v>/*.patch` | prose header (the *why*), then a git diff. No mbox: the header is everything above the first `diff --git` or bare `--- a/` + `+++ b/` pair |
| `scripts/lib.sh` | shared resolution; modelled on `../zeo-patches/scripts/lib.sh`, not shared with it (Zed pins a commit through an ebuild, kekkai a tag through `upstream`) |
| `packaging/gentoo/sys-apps/kekkai/` | the ebuild + metadata. No `files/`, here or in the overlay: the ebuild fetches the series as the release asset `kekkai-<pvr>-patches.tar.xz` of its revision's tag, which `release-tarball.sh <tag>` builds from the tag. **A revision is tag, then GitHub Release with the asset, then the ebuild's Manifest** — an ebuild whose tag has no asset cannot fetch |
| `work/` | prepared trees, gitignored and disposable |
| `docs/`, `PROGRESS.md` | workspace-internal records (upstream PR/issue drafts, gates, handoffs, the hub diff), gitignored: kept on disk, never published |

## Rules

- **A patch's header carries its reasoning, and refresh.sh preserves it.** Never put the
  only explanation of a patch on a branch: `work/` is disposable and so are the
  `kekkai-pr/*` branches `patch-branches.sh` derives in `fork/` (a gitignored clone).
- **The rename patch stays last.** Everything above it is written against ai-jail so it can
  go upstream; a fix to an `ai-jail-*` or `kekkai-sys-allowlist` patch must not depend on
  the rename.
- **`kekkai` also names an encrypted volume on this machine** (a Zeo patch header mentions
  it). Grep for `kekkai-rename`, `sys-apps/kekkai` or `compat::NAME`, never a bare `kekkai`,
  when the answer matters.
- **Heavy work runs on bentoo-lab**: `~/.config/lab/projects/kekkai-371.toml` points at
  `work/kekkai-3.7.1` (tasks `check`, `test`). The lab container fails some HOME-dependent
  tests on any tree whose parent is `/` (a tree synced to `/work`): compare failure *lists*
  against a baseline built the same way (both as worktrees under `/work/target`), never
  absolute counts.
- **Never write into the overlay editing checkout** (`../zeo-patches/.zp-overlay`): it is
  committed and pushed by an autoupdate within the hour. `stage-ebuild.sh` refuses it.
- Written artefacts are in English. `.epico/` is never committed.

## Before committing

- `shellcheck -x scripts/*.sh` · `shfmt -d scripts` · `scripts/selftest.sh`
- `scripts/verify.sh` · `scripts/check-sync.sh <ebuild> [--prefix]` (for an ebuild that fetches the archive it rebuilds the tag's archive: a series edited after the tag is a drift, and means a new revision)
- In the prepared tree, on the lab: `lab check` (fmt + clippy `-D warnings`), `lab test`
- `pkgcheck scan --cache=-git` on a staged scratch overlay
