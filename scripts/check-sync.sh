#!/usr/bin/env bash
# Answer whether a Gentoo ebuild ships exactly this series.
#
#     check-sync.sh <ebuild> [--version <v>] [--prefix] [--files <dir>]
#
# An ebuild takes its patches one of two ways, and the check follows the one it uses:
#
#   files     "${FILESDIR}"/x.patch -- the patches sit in the overlay's files/
#   archive   "${WORKDIR}/${MY_PATCHES}"/x.patch -- the patches come from the release asset
#             kekkai-<pvr>-patches.tar.xz, which release-tarball.sh builds from the tag v<pvr>
#
# Three relations:
#
#   1. series <-> ebuild   the ebuild's patches, in PATCHES order, against the series order
#                          (${PN}, ${P}, ${PV} expanded from the file name)
#   2. series <-> shipped  files:   every patch the ebuild applies is byte-identical in its
#                                   files/ (or --files <dir>) and in patches/kekkai-<version>/
#                          archive: the archive rebuilt from the tag v<pvr> holds `series` and
#                                   every applied patch byte-identical to patches/kekkai-<version>/
#                                   (a series edited after the tag needs a new revision), and
#                                   the Manifest beside the ebuild, when it names the archive,
#                                   names that size and BLAKE2B
#   3. files/, spare       files/ holds no *.patch that the ebuild does not apply (archive:
#                          none at all)
#
# --prefix accepts an ebuild that applies only the head of the series, in order: that is
# how kekkai checks itself against sys-apps/ai-jail-3.7.1-r2, which predates the kekkai-*
# patches. Without it the two lists must match exactly.
#
# Exit: 0 everything agrees · 1 a relation drifted · 2 environment problem.

set -euo pipefail

# shellcheck source=scripts/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

usage() {
	printf 'usage: %s <ebuild> [--version <v>] [--prefix] [--files <dir>]\n' "${0##*/}" >&2
	exit 2
}

DRIFT=0
report() {
	printf '%-6s %s\n' "$1" "$2"
	[[ "$1" == "ok" ]] || DRIFT=1
}

# ebuild_mode <ebuild> -- "files" or "archive": where the ebuild's patches come from.
ebuild_mode() {
	local text files=0 archive=0
	text="$(sed -e 's/#.*$//' -e 's/"//g' "$1")"
	# shellcheck disable=SC2016  # literal ${...}: the ebuild's text, not ours to expand
	grep -qE '\$\{FILESDIR\}/[^[:space:])]+\.patch' <<<"${text}" && files=1
	# shellcheck disable=SC2016
	grep -qE '\$\{WORKDIR\}/\$\{MY_PATCHES\}/[^[:space:])]+\.patch' <<<"${text}" && archive=1
	((files + archive == 1)) ||
		die 2 "$1 must take its patches from \${FILESDIR} or from \${WORKDIR}/\${MY_PATCHES}, one of the two"
	if ((archive == 1)); then printf 'archive'; else printf 'files'; fi
}

# ebuild_patches <ebuild> -- the patch names the ebuild applies, in order, with
# ${PN}/${P}/${PV} expanded. Lines inside comments are ignored.
ebuild_patches() {
	local ebuild="$1" base pf pn pv p
	base="${ebuild##*/}"
	pf="${base%.ebuild}"
	pn="${pf%%-[0-9]*}"
	pv="${pf#"${pn}"-}"
	pv="${pv%-r[0-9]*}"
	p="${pn}-${pv}"
	# shellcheck disable=SC2016  # literal ${FILESDIR}: the ebuild's text, not ours to expand
	sed -e 's/#.*$//' -e 's/"//g' "${ebuild}" |
		grep -oE '\$\{(FILESDIR|WORKDIR\}/\$\{MY_PATCHES)\}/[^"[:space:])]+\.patch' |
		sed -e 's|^\${FILESDIR}/||' -e 's|^\${WORKDIR}/\${MY_PATCHES}/||' \
			-e "s|\\\${PN}|${pn}|g" -e "s|\\\${P}|${p}|g" -e "s|\\\${PV}|${pv}|g"
}

# check_archive <ebuild> <patch>... -- relation 2 for an ebuild that fetches the release asset.
# The asset is rebuilt from the tag (release-tarball.sh is reproducible), so nothing is
# downloaded and an asset that was never uploaded cannot hide a drift.
check_archive() {
	local ebuild="$1" base pvr tag tmp root name bad=0
	shift
	base="${ebuild##*/}"
	base="${base%.ebuild}"
	pvr="${base#"${base%%-[0-9]*}"-}"
	tag="v${pvr}"
	tmp="$(mktemp -d)"
	if ! "$(dirname "${BASH_SOURCE[0]}")/release-tarball.sh" "${tag}" --out "${tmp}" >"${tmp}/build.log" 2>&1; then
		report "DRIFT" "series <-> archive: no archive for ${tag} ($(tail -n1 "${tmp}/build.log"))"
		rm -rf "${tmp}"
		return 0
	fi
	root="${tmp}/kekkai-${pvr}-patches"
	tar -xJf "${root}.tar.xz" -C "${tmp}"
	for name in series "$@"; do
		if [[ ! -f "${root}/${name}" ]]; then
			report "DRIFT" "the archive of ${tag} lacks ${name}"
			bad=1
		elif ! cmp -s "${root}/${name}" "${KK_SERIES_DIR}/${name}"; then
			report "DRIFT" "${name} changed since ${tag}: the archive no longer matches patches/kekkai-${KK_VERSION}/ (cut a new revision)"
			bad=1
		fi
	done
	((bad == 1)) || report "ok" "series <-> archive: ${tag} holds series and every applied patch byte-identical"

	local manifest="${ebuild%/*}/Manifest" line size hash
	line="$(grep -E "^DIST kekkai-${pvr}-patches\\.tar\\.xz " "${manifest}" 2>/dev/null || true)"
	if [[ -z "${line}" ]]; then
		printf '%-6s %s\n' "note" "Manifest: no line for kekkai-${pvr}-patches.tar.xz beside the ebuild to compare"
	else
		size="$(stat -c %s "${root}.tar.xz")"
		hash="$(b2sum "${root}.tar.xz" | cut -d' ' -f1)"
		if [[ "${line}" == "DIST kekkai-${pvr}-patches.tar.xz ${size} BLAKE2B ${hash} "* ]]; then
			report "ok" "Manifest: the archive's size and BLAKE2B are the tag's"
		else
			report "DRIFT" "Manifest names another kekkai-${pvr}-patches.tar.xz than ${tag} builds (${size} bytes, BLAKE2B ${hash:0:16}...)"
		fi
	fi
	rm -rf "${tmp}"
}

main() {
	local ebuild="" version="" prefix="no" files="" expect="" arg
	for arg in "$@"; do
		case "${expect}" in
		version) version="${arg}" expect="" && continue ;;
		files) files="${arg}" expect="" && continue ;;
		esac
		case "${arg}" in
		--version) expect="version" ;;
		--files) expect="files" ;;
		--prefix) prefix="yes" ;;
		-h | --help) usage ;;
		-*) die 2 "unknown option: ${arg}" ;;
		*)
			[[ -z "${ebuild}" ]] || die 2 "more than one ebuild given"
			ebuild="${arg}"
			;;
		esac
	done
	[[ -z "${expect}" ]] || die 2 "--${expect} needs a value"
	[[ -n "${ebuild}" ]] || usage
	[[ -f "${ebuild}" ]] || die 2 "no such ebuild: ${ebuild}"
	local mode
	mode="$(ebuild_mode "${ebuild}")"
	files="${files:-$(cd "${ebuild%/*}" && pwd)/files}"
	[[ "${mode}" == "archive" || -d "${files}" ]] || die 2 "no files directory: ${files}"

	kk_resolve "${version}"

	local -a series=() shipped=()
	mapfile -t series < <(kk_read_series "${KK_SERIES}")
	mapfile -t shipped < <(ebuild_patches "${ebuild}")
	((${#shipped[@]} > 0)) || die 2 "${ebuild} applies no patches"

	printf 'series  %s (%d)\nebuild  %s (%d, from %s)\nfiles/  %s\n\n' \
		"${KK_SERIES}" "${#series[@]}" "${ebuild}" "${#shipped[@]}" "${mode}" "${files}"

	# 1. order and membership
	local i n="${#shipped[@]}" mismatch=""
	if [[ "${prefix}" == "no" ]] && ((${#series[@]} != n)); then
		mismatch="the ebuild applies ${n} patches, the series names ${#series[@]}"
	elif ((n > ${#series[@]})); then
		mismatch="the ebuild applies ${n} patches, more than the series' ${#series[@]}"
	else
		for ((i = 0; i < n; i++)); do
			if [[ "${shipped[i]}" != "${series[i]}" ]]; then
				mismatch="position $((i + 1)): ebuild ${shipped[i]}, series ${series[i]}"
				break
			fi
		done
	fi
	if [[ -n "${mismatch}" ]]; then
		report "DRIFT" "series <-> ebuild: ${mismatch}"
	elif [[ "${prefix}" == "yes" ]] && ((n < ${#series[@]})); then
		report "ok" "series <-> ebuild: the ebuild applies the series' first ${n} of ${#series[@]}, in order"
	else
		report "ok" "series <-> ebuild: ${n} patches, same order"
	fi

	# 2. contents
	local name bad=0
	if [[ "${mode}" == "files" ]]; then
		for name in "${shipped[@]}"; do
			if [[ ! -f "${files}/${name}" ]]; then
				report "DRIFT" "files/ lacks ${name}"
				bad=1
			elif [[ -f "${KK_SERIES_DIR}/${name}" ]] && ! cmp -s "${files}/${name}" "${KK_SERIES_DIR}/${name}"; then
				report "DRIFT" "${name} differs between files/ and patches/kekkai-${KK_VERSION}/"
				bad=1
			fi
		done
		((bad == 1)) || report "ok" "series <-> files/: every applied patch byte-identical"
	else
		check_archive "${ebuild}" "${shipped[@]}"
	fi

	# 3. spare files
	local f spare=""
	for f in "${files}"/*.patch; do
		[[ -e "${f}" ]] || continue
		f="${f##*/}"
		# In files mode a patch the ebuild applies belongs there; in archive mode none does.
		if [[ "${mode}" == "files" ]] && grep -qxF -- "${f}" < <(printf '%s\n' "${shipped[@]}"); then
			continue
		fi
		spare+="${f} "
	done
	if [[ -n "${spare}" ]]; then
		report "DRIFT" "files/ holds patches the ebuild does not apply: ${spare}"
	else
		report "ok" "files/: nothing spare"
	fi

	((DRIFT == 0)) || exit 1
}

main "$@"
