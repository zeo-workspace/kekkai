#!/usr/bin/env bash
# Prove the series applies cleanly, in order, to pristine upstream.
#
#     verify.sh [<version>]
#
# Works in a scratch directory, never in work/: the prepared tree may carry edits, and a
# verification that read them would prove nothing about what Portage will build.
#
# "Cleanly" means fuzz 0 and no leftover .rej/.orig. An offset is reported but passes --
# eapply accepts it and the hunk still lands on matching context.
#
# Exit: 0 every patch applies · 1 one did not · 2 environment problem.

set -euo pipefail

# shellcheck source=scripts/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

main() {
	[[ $# -le 1 ]] || die 2 "usage: ${0##*/} [<version>]"
	[[ "${1:-}" != -* ]] || die 2 "usage: ${0##*/} [<version>]"
	kk_resolve "${1:-}"

	local -a patches=()
	mapfile -t patches < <(kk_read_series "${KK_SERIES}")
	((${#patches[@]} > 0)) || die 2 "the series names no patches: ${KK_SERIES}"

	local scratch
	scratch="$(mktemp -d "${TMPDIR:-/tmp}/kekkai-verify.XXXXXX")"
	# shellcheck disable=SC2064  # the path is fixed at trap time, deliberately
	trap "rm -rf '${scratch}'" EXIT
	kk_extract "${scratch}/src"
	printf 'verifying %d patches against %s\n' "${#patches[@]}" "${KK_SOURCE}"

	local name out rc failed=0 i=0 leftovers
	for name in "${patches[@]}"; do
		i=$((i + 1))
		rc=0
		out="$(kk_apply "${scratch}/src" "${KK_SERIES_DIR}/${name}" 2>&1)" || rc=$?
		leftovers="$(find "${scratch}/src" \( -name '*.rej' -o -name '*.orig' \) -print -quit)"
		if ((rc != 0)) || [[ -n "${leftovers}" ]]; then
			printf 'FAIL  [%2d] %s (patch exited %d)\n' "${i}" "${name}" "${rc}"
			printf '%s\n' "${out}" | sed 's/^/        /'
			failed=1
			break
		elif grep -q 'with fuzz\|offset' <<<"${out}"; then
			printf 'ok    [%2d] %s (%d hunk(s) at an offset)\n' "${i}" "${name}" "$(grep -c offset <<<"${out}")"
		else
			printf 'ok    [%2d] %s\n' "${i}" "${name}"
		fi
	done
	((failed == 0)) || die 1 "the series does not apply to ${KK_TAG}"
	printf '\nall %d patches apply cleanly to %s %s\n' "${#patches[@]}" "${KK_NAME}" "${KK_TAG}"
}

main "$@"
