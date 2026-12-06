#!/usr/bin/env bash
# Assemble sys-apps/kekkai in a scratch overlay: the ebuild, metadata.xml and the series.
#
#     stage-ebuild.sh <overlay-dir> [<version>]
#
# The repository keeps the patches once, in patches/kekkai-<version>/. The ebuild fetches
# them as the release asset of its revision's tag (scripts/release-tarball.sh), so the
# overlay holds no files/; an ebuild that still names ${FILESDIR} gets the series copied
# there. This writes <overlay-dir>/sys-apps/kekkai/{ebuild,metadata.xml[,files/]}
# (and a minimal profiles/ + metadata/layout.conf when the directory is new), then runs
# check-sync.sh against the result. It never writes into an existing overlay's other
# packages, and it refuses the editing checkout named by ../zeo-patches/.zp-overlay: that
# one is committed and pushed by an autoupdate within the hour.
#
# Exit: 0 staged and in sync · 1 drift · 2 environment problem.

set -euo pipefail

# shellcheck source=scripts/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

main() {
	local dest="${1:-}" version="${2:-}"
	[[ -n "${dest}" && "${dest}" != -* ]] || die 2 "usage: ${0##*/} <overlay-dir> [<version>]"
	kk_resolve "${version}"

	local guard="${KK_REPO}/../zeo-patches/.zp-overlay" editing=""
	if [[ -r "${guard}" ]]; then
		editing="$(awk '!/^[[:space:]]*#/ && NF { print; exit }' "${guard}")"
	fi
	mkdir -p "${dest}"
	dest="$(cd "${dest}" && pwd)"
	if [[ -n "${editing}" && -d "${editing}" && "${dest}" == "$(cd "${editing}" && pwd)"* ]]; then
		die 2 "${dest} is the overlay editing checkout (autoupdated and pushed) -- stage into a scratch directory"
	fi

	# One ebuild per version, revision or not (kekkai-3.7.1.ebuild, kekkai-3.7.1-r1.ebuild):
	# a revision bump renames the file, so two at once is a leftover, not a choice to guess.
	local src="${KK_REPO}/packaging/gentoo/sys-apps/kekkai"
	local -a found=()
	local candidate
	for candidate in "${src}/kekkai-${KK_VERSION}.ebuild" "${src}/kekkai-${KK_VERSION}"-r[0-9]*.ebuild; do
		[[ -f "${candidate}" ]] && found+=("${candidate}")
	done
	((${#found[@]} > 0)) || die 2 "no ebuild for ${KK_VERSION} in ${src}"
	((${#found[@]} == 1)) || die 2 "more than one ebuild for ${KK_VERSION} in ${src}: ${found[*]##*/}"
	local ebuild="${found[0]}"

	if [[ ! -e "${dest}/profiles/repo_name" ]]; then
		mkdir -p "${dest}/profiles" "${dest}/metadata"
		printf 'kekkai-scratch\n' >"${dest}/profiles/repo_name"
		printf 'masters = gentoo\nthin-manifests = true\nsign-manifests = false\n' \
			>"${dest}/metadata/layout.conf"
	fi
	local pkg="${dest}/sys-apps/kekkai"
	rm -rf "${pkg}"
	mkdir -p "${pkg}"
	cp "${ebuild}" "${src}/metadata.xml" "${pkg}/"
	# An ebuild that fetches the series from the release asset wants no files/; one that
	# still names ${FILESDIR} gets the series copied there.
	# shellcheck disable=SC2016  # literal ${FILESDIR}: the ebuild's text
	if grep -qF '"${FILESDIR}"/' "${ebuild}"; then
		mkdir -p "${pkg}/files"
		local p
		while IFS= read -r p; do
			cp "${KK_SERIES_DIR}/${p}" "${pkg}/files/"
		done < <(kk_read_series "${KK_SERIES}")
	fi
	printf 'staged %s\n\n' "${pkg}"
	"$(dirname "${BASH_SOURCE[0]}")/check-sync.sh" "${pkg}/${ebuild##*/}" --version "${KK_VERSION}"
}

main "$@"
