#!/usr/bin/env bash
# Answer whether a Gentoo ebuild ships exactly this series.
#
#     check-sync.sh <ebuild> [--version <v>] [--prefix] [--files <dir>]
#
# Three relations:
#
#   1. series <-> ebuild   the ebuild's ${FILESDIR} patches, in PATCHES order, against the
#                          series order (${PN}, ${P}, ${PV} expanded from the file name)
#   2. series <-> files/   every patch the ebuild applies is byte-identical in its files/
#                          (or --files <dir>) and in patches/kekkai-<version>/
#   3. files/, spare       files/ holds no *.patch that the ebuild does not apply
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

# ebuild_patches <ebuild> -- the ${FILESDIR} patch names the ebuild applies, in order, with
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
		grep -oE '\$\{FILESDIR\}/[^"[:space:])]+\.patch' |
		sed -e 's|^\${FILESDIR}/||' \
			-e "s|\\\${PN}|${pn}|g" -e "s|\\\${P}|${p}|g" -e "s|\\\${PV}|${pv}|g"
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
	files="${files:-$(cd "${ebuild%/*}" && pwd)/files}"
	[[ -d "${files}" ]] || die 2 "no files directory: ${files}"

	kk_resolve "${version}"

	local -a series=() shipped=()
	mapfile -t series < <(kk_read_series "${KK_SERIES}")
	mapfile -t shipped < <(ebuild_patches "${ebuild}")
	((${#shipped[@]} > 0)) || die 2 "${ebuild} applies no \${FILESDIR} patches"

	printf 'series  %s (%d)\nebuild  %s (%d)\nfiles/  %s\n\n' \
		"${KK_SERIES}" "${#series[@]}" "${ebuild}" "${#shipped[@]}" "${files}"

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

	# 3. spare files
	local f spare=""
	for f in "${files}"/*.patch; do
		[[ -e "${f}" ]] || continue
		f="${f##*/}"
		printf '%s\n' "${shipped[@]}" | grep -qxF "${f}" || spare+="${f} "
	done
	if [[ -n "${spare}" ]]; then
		report "DRIFT" "files/ holds patches the ebuild does not apply: ${spare}"
	else
		report "ok" "files/: nothing spare"
	fi

	((DRIFT == 0)) || exit 1
}

main "$@"
