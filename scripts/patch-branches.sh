#!/usr/bin/env bash
# Derive one upstream-PR branch per patch in the fork clone.
#
#     patch-branches.sh [<version>] [--prefix <p>] [--dry-run] [--force]
#
# For each patch of the series, a branch <prefix><name> (default prefix `kekkai-pr/`,
# name = the file name without .patch) is built in the fork clone (../ai-jail/fork):
#
#   - standalone, on the upstream tag, when the patch applies to pristine upstream alone --
#     that branch is a PR as it stands;
#   - stacked, on the previous patch's branch, when it only applies on top of it -- the PR
#     has to wait for (or carry) its parent. The report names the parent.
#
# Each branch is one commit whose message is the patch's header. Branches are created or
# moved (with --force) locally only; nothing is pushed, and no existing branch outside the
# prefix is touched. Work happens in a temporary detached worktree that is removed after.
#
# Exit: 0 every branch built · 1 a patch applied neither way · 2 environment problem.

set -euo pipefail

# shellcheck source=scripts/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

usage() {
	printf 'usage: %s [<version>] [--prefix <p>] [--dry-run] [--force]\n' "${0##*/}" >&2
	exit 2
}

main() {
	local version="" prefix="kekkai-pr/" dry="no" force="no" expect="" arg
	for arg in "$@"; do
		if [[ "${expect}" == "prefix" ]]; then
			prefix="${arg}"
			expect=""
			continue
		fi
		case "${arg}" in
		--prefix) expect="prefix" ;;
		--dry-run) dry="yes" ;;
		--force) force="yes" ;;
		-h | --help) usage ;;
		-*) die 2 "unknown option: ${arg}" ;;
		*) version="${arg}" ;;
		esac
	done
	[[ -z "${expect}" ]] || die 2 "--prefix needs a value"
	kk_resolve "${version}"
	[[ -d "${KK_FORK}" ]] || die 2 "no fork clone at ${KK_FORK}"
	git -C "${KK_FORK}" rev-parse --verify --quiet "${KK_COMMIT}^{commit}" >/dev/null ||
		die 2 "${KK_FORK} lacks the pinned commit ${KK_COMMIT}"

	local -a patches=()
	mapfile -t patches < <(kk_read_series "${KK_SERIES}")

	local wt
	wt="$(mktemp -d "${TMPDIR:-/tmp}/kekkai-branches.XXXXXX")"
	rmdir "${wt}"
	git -C "${KK_FORK}" worktree add -q --detach "${wt}" "${KK_COMMIT}"
	# shellcheck disable=SC2064  # the path is fixed at trap time, deliberately
	trap "git -C '${KK_FORK}' worktree remove --force '${wt}' 2>/dev/null || rm -rf '${wt}'" EXIT
	git -C "${wt}" config user.name "kekkai"
	git -C "${wt}" config user.email "kekkai@localhost"

	local p branch parent="" parent_commit="" mode commit msg built=0
	msg="$(mktemp)"
	for p in "${patches[@]}"; do
		branch="${prefix}${p%.patch}"
		mode=""
		for base in standalone stacked; do
			if [[ "${base}" == "standalone" ]]; then
				git -C "${wt}" checkout -q --force --detach "${KK_COMMIT}"
			else
				[[ -n "${parent_commit}" ]] || break
				git -C "${wt}" checkout -q --force --detach "${parent_commit}"
			fi
			git -C "${wt}" clean -qfdx
			if kk_apply "${wt}" "${KK_SERIES_DIR}/${p}" -s >/dev/null 2>&1; then
				mode="${base}"
				break
			fi
		done
		if [[ -z "${mode}" ]]; then
			printf 'FAIL  %s: applies neither to %s nor on %s\n' "${p}" "${KK_TAG}" "${parent:-nothing}" >&2
			exit 1
		fi
		{
			printf '%s\n\n' "${p%.patch}"
			kk_header "${KK_SERIES_DIR}/${p}"
		} >"${msg}"
		git -C "${wt}" add -A -f
		git -C "${wt}" commit -q -F "${msg}"
		commit="$(git -C "${wt}" rev-parse HEAD)"
		if [[ "${mode}" == "standalone" ]]; then
			printf '%-11s %-44s on %s\n' "standalone" "${branch}" "${KK_TAG}"
		else
			printf '%-11s %-44s on %s\n' "stacked" "${branch}" "${parent}"
		fi
		if [[ "${dry}" == "no" ]]; then
			if git -C "${KK_FORK}" rev-parse --verify --quiet "refs/heads/${branch}" >/dev/null && [[ "${force}" == "no" ]]; then
				die 2 "${branch} already exists in ${KK_FORK} -- pass --force to move it"
			fi
			git -C "${KK_FORK}" branch -f "${branch}" "${commit}"
		fi
		parent="${branch}"
		parent_commit="${commit}"
		built=$((built + 1))
	done
	rm -f "${msg}"
	if [[ "${dry}" == "yes" ]]; then
		printf '\n%d branches computed, none written (--dry-run)\n' "${built}"
	else
		printf '\n%d branches written in %s (local only; nothing pushed)\n' "${built}" "${KK_FORK}"
	fi
}

main "$@"
