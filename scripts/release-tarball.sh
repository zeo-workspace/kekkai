#!/usr/bin/env bash
# Build the release asset an ebuild fetches: the series at one tag, as one archive.
#
#     release-tarball.sh <tag> [--out <dir>]
#
# <tag> is a kekkai revision tag (v3.7.1-r2, or v3.8.0 for a first revision). The archive is
# <out>/kekkai-<pvr>-patches.tar.xz -- patches/kekkai-<version>/ as that tag recorded it
# (the patches and `series`), under the root kekkai-<pvr>-patches/ -- with a .sha256 beside
# it. <out> defaults to work/release/ (gitignored).
#
# Read from the tag, never from the working tree: an ebuild pins this archive by hash, so it
# must be what was tagged, not what happens to be checked out. Entry times are the tagged
# commit's and xz runs single-threaded, so the same tag gives the same bytes on a rerun
# (with the same xz); the script proves it by building twice.
#
# Exit: 0 written · 2 environment problem.

set -euo pipefail

# shellcheck source=scripts/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

# build_archive <tag> <tree-path> <prefix> <mtime> -- the compressed archive on stdout.
build_archive() {
	git -C "${KK_REPO}" archive --format=tar --mtime="$4" --prefix="$3/" "$1:$2" |
		xz -9 -T1 --check=crc64
}

main() {
	local tag="" out="" expect="" arg
	for arg in "$@"; do
		if [[ "${expect}" == "out" ]]; then
			out="${arg}" expect=""
			continue
		fi
		case "${arg}" in
		--out) expect="out" ;;
		-h | --help) die 2 "usage: ${0##*/} <tag> [--out <dir>]" ;;
		-*) die 2 "unknown option: ${arg}" ;;
		*)
			[[ -z "${tag}" ]] || die 2 "more than one tag given"
			tag="${arg}"
			;;
		esac
	done
	[[ -z "${expect}" ]] || die 2 "--${expect} needs a value"
	[[ "${tag}" =~ ^v([0-9][0-9.]*)(-r[0-9]+)?$ ]] ||
		die 2 "usage: ${0##*/} <tag> [--out <dir>] -- a tag looks like v3.7.1 or v3.7.1-r2"
	local version="${BASH_REMATCH[1]}" pvr="${tag#v}"

	KK_REPO="${KK_REPO:-$(kk_repo_root)}"
	local commit tree="patches/kekkai-${version}"
	commit="$(git -C "${KK_REPO}" rev-parse --verify --quiet "refs/tags/${tag}^{commit}" || true)"
	[[ -n "${commit}" ]] || die 2 "no tag ${tag} in ${KK_REPO}"
	git -C "${KK_REPO}" cat-file -e "${tag}:${tree}/series" 2>/dev/null ||
		die 2 "tag ${tag} holds no ${tree}/series"

	out="${out:-${KK_REPO}/work/release}"
	mkdir -p "${out}"
	out="$(cd "${out}" && pwd)"
	local prefix="kekkai-${pvr}-patches" mtime
	local archive="${out}/kekkai-${pvr}-patches.tar.xz"
	mtime="$(git -C "${KK_REPO}" show -s --format=%cI "${commit}")"

	build_archive "${tag}" "${tree}" "${prefix}" "${mtime}" >"${archive}"
	build_archive "${tag}" "${tree}" "${prefix}" "${mtime}" | cmp -s - "${archive}" ||
		die 2 "two builds of ${archive##*/} differ -- the archive is not reproducible here"
	(cd "${out}" && sha256sum "${archive##*/}" >"${archive##*/}.sha256")

	printf 'tag      %s (%s)\narchive  %s\nentries  %d\nbytes    %d\nsha256   %s\n' \
		"${tag}" "${commit:0:12}" "${archive}" \
		"$(tar -tJf "${archive}" | grep -vc '/$')" \
		"$(stat -c %s "${archive}")" \
		"$(cut -d' ' -f1 "${archive}.sha256")"
}

main "$@"
