#!/usr/bin/env bash
# Exercise the tooling end to end against a synthetic upstream, in a scratch directory.
#
#     selftest.sh
#
# A two-release fake upstream (v1.0, v1.1) stands in for the fork clone, and a two-patch
# series for the real one, so every script runs in well under a second and nothing under
# work/, patches/ or the real fork is touched.
#
# Exit: 0 every case passed · 1 a case failed.

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRATCH="$(mktemp -d "${TMPDIR:-/tmp}/kekkai-selftest.XXXXXX")"
# shellcheck disable=SC2064  # the path is fixed at trap time, deliberately
trap "rm -rf '${SCRATCH}'" EXIT

PASS=0
FAIL=0
check() {
	local label="$1"
	shift
	if "$@" >"${SCRATCH}/last.log" 2>&1; then
		printf 'ok    %s\n' "${label}"
		PASS=$((PASS + 1))
	else
		printf 'FAIL  %s\n' "${label}"
		sed 's/^/      /' "${SCRATCH}/last.log"
		FAIL=$((FAIL + 1))
	fi
}
check_fails() {
	local label="$1"
	shift
	if "$@" >"${SCRATCH}/last.log" 2>&1; then
		printf 'FAIL  %s (expected a failure)\n' "${label}"
		FAIL=$((FAIL + 1))
	else
		printf 'ok    %s\n' "${label}"
		PASS=$((PASS + 1))
	fi
}

# --- fixtures -------------------------------------------------------------------------

FAKE_UPSTREAM="${SCRATCH}/upstream"
git init -q -b master "${FAKE_UPSTREAM}"
git -C "${FAKE_UPSTREAM}" config user.name t
git -C "${FAKE_UPSTREAM}" config user.email t@localhost
printf 'one\ntwo\nthree\n' >"${FAKE_UPSTREAM}/a.txt"
printf 'alpha\n' >"${FAKE_UPSTREAM}/b.txt"
git -C "${FAKE_UPSTREAM}" add -A
git -C "${FAKE_UPSTREAM}" commit -q -m v1.0
git -C "${FAKE_UPSTREAM}" tag -a v1.0 -m v1.0
printf 'zero\none\ntwo\nthree\n' >"${FAKE_UPSTREAM}/a.txt"
git -C "${FAKE_UPSTREAM}" commit -q -am v1.1
git -C "${FAKE_UPSTREAM}" tag -a v1.1 -m v1.1
V10="$(git -C "${FAKE_UPSTREAM}" rev-parse 'v1.0^{commit}')"

REPO="${SCRATCH}/kekkai"
mkdir -p "${REPO}/patches/kekkai-1.0" "${REPO}/work"
cat >"${REPO}/upstream" <<EOF
repo=file://${FAKE_UPSTREAM}
name=fake
version=1.0
tag=v1.0
commit=${V10}
archive=fake-1.0.tar.gz
EOF
S="${REPO}/patches/kekkai-1.0"
cat >"${S}/fake-two.patch" <<'EOF'
Header line one of fake-two.
It must survive a refresh byte for byte.

diff --git a/a.txt b/a.txt
--- a/a.txt
+++ b/a.txt
@@ -1,3 +1,3 @@
 one
-two
+TWO
 three
EOF
cat >"${S}/fake-b.patch" <<'EOF'
--- a/b.txt
+++ b/b.txt
@@ -1 +1 @@
-alpha
+ALPHA
EOF
printf '# test series\nfake-two.patch\n\nfake-b.patch # trailing comment\n' >"${S}/series"

export KK_REPO="${REPO}" KK_FORK="${FAKE_UPSTREAM}" KK_DISTDIR="${SCRATCH}/no-distdir"

# --- cases ----------------------------------------------------------------------------

check "verify: the series applies to v1.0" bash "${HERE}/verify.sh"
check "prepare-tree: builds the tree" bash "${HERE}/prepare-tree.sh"
check "prepare-tree: one commit per patch on top of the baseline" \
	test "$(git -C "${REPO}/work/kekkai-1.0" rev-list --count HEAD)" = 3
check "prepare-tree: the commit body is the patch header" \
	grep -q 'survive a refresh' <(git -C "${REPO}/work/kekkai-1.0" log --format=%B)
check "prepare-tree: the result holds both edits" \
	grep -qx TWO "${REPO}/work/kekkai-1.0/a.txt"
check "prepare-tree: reuses an existing tree" \
	grep -q reusing <(bash "${HERE}/prepare-tree.sh")

check "ci-tree: builds the tree from the pin's repo alone" \
	env KK_FORK="${SCRATCH}/no-fork" bash "${HERE}/ci-tree.sh" "${SCRATCH}/ci-tree"
check "ci-tree: the result holds both edits and no git metadata" \
	test "$(cat "${SCRATCH}/ci-tree/a.txt" "${SCRATCH}/ci-tree/b.txt"), $(ls -A "${SCRATCH}/ci-tree")" = "$(printf 'one\nTWO\nthree\nALPHA, a.txt\nb.txt')"
check_fails "ci-tree: refuses to build over an existing directory" \
	bash "${HERE}/ci-tree.sh" "${SCRATCH}/ci-tree"
sed -i "s/^commit=.*/commit=$(git -C "${FAKE_UPSTREAM}" rev-parse 'v1.1^{commit}')/" "${REPO}/upstream"
check_fails "ci-tree: a tag that is not at the pinned commit fails" \
	bash "${HERE}/ci-tree.sh" "${SCRATCH}/ci-tree-moved"
sed -i "s/^commit=.*/commit=${V10}/" "${REPO}/upstream"

EB="${SCRATCH}/ovl/sys-apps/fake"
mkdir -p "${EB}/files"
cp "${S}/fake-two.patch" "${S}/fake-b.patch" "${EB}/files/"
# shellcheck disable=SC2016  # an ebuild's literal text
printf 'PATCHES=( "${FILESDIR}"/${PN}-two.patch )\nPATCHES+=( "${FILESDIR}"/fake-b.patch )\n' >"${EB}/fake-1.0.ebuild"
check "check-sync: an ebuild applying the whole series agrees" bash "${HERE}/check-sync.sh" "${EB}/fake-1.0.ebuild"
# shellcheck disable=SC2016  # an ebuild's literal text
printf 'PATCHES=( "${FILESDIR}"/fake-two.patch )\n' >"${EB}/fake-1.0.ebuild"
rm "${EB}/files/fake-b.patch"
check_fails "check-sync: a shorter ebuild drifts without --prefix" bash "${HERE}/check-sync.sh" "${EB}/fake-1.0.ebuild"
check "check-sync: --prefix accepts the head of the series" bash "${HERE}/check-sync.sh" "${EB}/fake-1.0.ebuild" --prefix
printf '\n' >>"${EB}/files/fake-two.patch"
check_fails "check-sync: a byte of difference in files/ drifts" bash "${HERE}/check-sync.sh" "${EB}/fake-1.0.ebuild" --prefix

# The same series fetched as the release asset of the ebuild's tag: the repository becomes a
# git repository with a tag v1.0, as the real one has one tag per revision.
printf 'work/\n' >"${REPO}/.gitignore"
git -C "${REPO}" init -q -b main
git -C "${REPO}" config user.name t
git -C "${REPO}" config user.email t@localhost
git -C "${REPO}" add -A
git -C "${REPO}" commit -q -m series
git -C "${REPO}" tag v1.0
check "release-tarball: builds the archive of a tag, twice the same" \
	bash "${HERE}/release-tarball.sh" v1.0 --out "${SCRATCH}/rel"
check "release-tarball: the archive holds the series under its root" \
	grep -qx 'kekkai-1.0-patches/series' <(tar -tJf "${SCRATCH}/rel/kekkai-1.0-patches.tar.xz")
check_fails "release-tarball: a tag that does not exist fails" \
	bash "${HERE}/release-tarball.sh" v9.9 --out "${SCRATCH}/rel"
AB="${SCRATCH}/ovl/sys-apps/arch"
mkdir -p "${AB}"
# shellcheck disable=SC2016  # an ebuild's literal text
printf 'PATCHES=( "${WORKDIR}/${MY_PATCHES}"/${PN}-two.patch )\nPATCHES+=( "${WORKDIR}/${MY_PATCHES}"/fake-b.patch )\n' >"${AB}/fake-1.0.ebuild"
check "check-sync: an ebuild fetching the archive agrees" bash "${HERE}/check-sync.sh" "${AB}/fake-1.0.ebuild"
printf 'DIST kekkai-1.0-patches.tar.xz %s BLAKE2B %s SHA512 0\n' \
	"$(stat -c %s "${SCRATCH}/rel/kekkai-1.0-patches.tar.xz")" \
	"$(b2sum "${SCRATCH}/rel/kekkai-1.0-patches.tar.xz" | cut -d' ' -f1)" >"${AB}/Manifest"
check "check-sync: a Manifest naming the tag's archive agrees" \
	grep -q "^ok .*Manifest: the archive's size" <(bash "${HERE}/check-sync.sh" "${AB}/fake-1.0.ebuild")
printf 'DIST kekkai-1.0-patches.tar.xz 1 BLAKE2B 00 SHA512 0\n' >"${AB}/Manifest"
check_fails "check-sync: a Manifest naming another archive drifts" bash "${HERE}/check-sync.sh" "${AB}/fake-1.0.ebuild"
rm "${AB}/Manifest"
mkdir "${AB}/files"
cp "${S}/fake-b.patch" "${AB}/files/"
check_fails "check-sync: a patch left in files/ of an archive ebuild drifts" bash "${HERE}/check-sync.sh" "${AB}/fake-1.0.ebuild"
rm -r "${AB}/files"
cp "${S}/fake-b.patch" "${SCRATCH}/fake-b.saved"
printf '# edited after the tag\n' | cat - "${SCRATCH}/fake-b.saved" >"${S}/fake-b.patch"
check_fails "check-sync: a series edited after the tag drifts" bash "${HERE}/check-sync.sh" "${AB}/fake-1.0.ebuild"
mv "${SCRATCH}/fake-b.saved" "${S}/fake-b.patch"
# shellcheck disable=SC2016  # an ebuild's literal text
printf 'PATCHES=( "${WORKDIR}/${MY_PATCHES}"/fake-two.patch "${FILESDIR}"/fake-b.patch )\n' >"${AB}/fake-1.0.ebuild"
check_fails "check-sync: an ebuild mixing both sources is refused" bash "${HERE}/check-sync.sh" "${AB}/fake-1.0.ebuild"

check "patch-branches: --dry-run computes both branches" bash "${HERE}/patch-branches.sh" --dry-run
check "patch-branches: writes branches under the prefix" bash "${HERE}/patch-branches.sh" --prefix t/
check "patch-branches: the standalone patch is a branch on the tag" \
	test "$(git -C "${FAKE_UPSTREAM}" rev-parse 't/fake-b~1')" = "${V10}"

# A patch that needs fake-two, after the standalone fake-b: the stack walks back past it.
cat >"${S}/fake-three.patch" <<'EOF'
--- a/a.txt
+++ b/a.txt
@@ -1,3 +1,3 @@
 one
-TWO
+2
 three
EOF
cp "${S}/series" "${SCRATCH}/series.saved"
printf 'fake-three.patch\n' >>"${S}/series"
check "patch-branches: a stacked patch skips a standalone one in between" \
	grep -qE '^stacked +u/fake-three +on u/fake-two$' <(bash "${HERE}/patch-branches.sh" --dry-run --prefix u/)
mv "${SCRATCH}/series.saved" "${S}/series"
rm "${S}/fake-three.patch"

check "refresh: carries the series onto v1.1" \
	bash "${HERE}/refresh.sh" --from 1.0 --to 1.1 --tag v1.1
check "refresh: the header survives byte for byte" \
	cmp <(head -n3 "${S}/fake-two.patch") <(head -n3 "${REPO}/patches/kekkai-1.1/fake-two.patch")
check "refresh: the new context comes from v1.1" \
	grep -q '^@@ -1,4 +1,4 @@' "${REPO}/patches/kekkai-1.1/fake-two.patch"
check "refresh: writes the new pin beside the series" \
	grep -qx 'tag=v1.1' "${REPO}/patches/kekkai-1.1/upstream"
check "verify: the refreshed series applies to v1.1" bash "${HERE}/verify.sh" 1.1
check_fails "refresh: refuses to clobber an existing series" \
	bash "${HERE}/refresh.sh" --from 1.0 --to 1.1 --tag v1.1

printf 'garbage\n' >"${S}/fake-b.patch"
check_fails "verify: a patch with no diff fails" bash "${HERE}/verify.sh"

printf '\n%d passed, %d failed\n' "${PASS}" "${FAIL}"
((FAIL == 0))
