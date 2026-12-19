#!/usr/bin/env bash
# Build the patched tree from the network alone: the pinned upstream tag, plus the series.
#
#     ci-tree.sh <dest> [<version>]
#
# For a CI runner, which has neither Portage's DISTDIR nor the fork clone prepare-tree.sh
# reads: the tag is fetched from the `repo` the pin names, and must still point at the
# pinned commit (a moved tag would be a different upstream). <dest> ends as plain source,
# without git metadata: what the series produces, ready for an analyser to read.
#
# Exit: 0 built · 1 a patch did not apply · 2 environment problem.

set -euo pipefail

# shellcheck source=scripts/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

main() {
	(($# >= 1 && $# <= 2)) || {
		printf 'usage: %s <dest> [<version>]\n' "${0##*/}" >&2
		exit 2
	}
	local dest="$1" repo fetched patch
	kk_resolve "${2:-}"
	repo="$(kk_pin_get "${KK_PIN}" repo)"
	[[ -n "${repo}" ]] || die 2 "${KK_PIN} names no repo"
	[[ "${KK_COMMIT}" =~ ^[0-9a-f]{40}$ ]] || die 2 "${KK_PIN}: commit is not a full sha"
	[[ ! -e "${dest}" ]] || die 2 "refusing to build over ${dest}"

	local -a patches=()
	mapfile -t patches < <(kk_read_series "${KK_SERIES}")
	((${#patches[@]} > 0)) || die 2 "the series names no patches: ${KK_SERIES}"

	git init -q "${dest}"
	git -C "${dest}" fetch -q --depth 1 "${repo}" "refs/tags/${KK_TAG}" ||
		die 2 "cannot fetch ${KK_TAG} from ${repo}"
	fetched="$(git -C "${dest}" rev-parse --verify --quiet 'FETCH_HEAD^{commit}' || true)"
	[[ "${fetched}" == "${KK_COMMIT}" ]] ||
		die 2 "tag ${KK_TAG} at ${repo} is '${fetched:-missing}', the pin says ${KK_COMMIT}"
	git -C "${dest}" checkout -q --detach "${KK_COMMIT}"

	for patch in "${patches[@]}"; do
		kk_apply "${dest}" "${KK_SERIES_DIR}/${patch}" >/dev/null ||
			die 1 "${patch} does not apply to ${KK_TAG}"
		printf 'applied %s\n' "${patch}"
	done
	# Upstream's history is not part of what the series produces.
	rm -rf "${dest}/.git"
	printf 'built %s: %s at %s (%s) + %d patches\n' \
		"${dest}" "${KK_NAME}" "${KK_TAG}" "${KK_COMMIT:0:12}" "${#patches[@]}"
}

main "$@"
