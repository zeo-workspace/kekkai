#!/usr/bin/env bash
# Materialise the kekkai source tree: upstream at the pinned tag, plus the series.
#
#     prepare-tree.sh [<version>] [--force] [--baseline-only] [--upto <patch>]
#
# Extracts upstream into work/kekkai-<version>/, commits it as the baseline (branch
# `baseline`), then applies every patch of the series as its own commit on branch
# `series`. A fix to a patch is then a commit away: edit, build, test, regenerate.
#
# The source is the archive Portage already fetched (DISTDIR); without it, the fork clone
# exports the pinned commit. Nothing here downloads.
#
# Exit: 0 prepared or reused · 1 a patch did not apply · 2 environment problem.

set -euo pipefail

# shellcheck source=scripts/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

usage() {
	printf 'usage: %s [<version>] [--force] [--baseline-only] [--upto <patch>]\n' "${0##*/}" >&2
	exit 2
}

main() {
	local version="" force="no" baseline_only="no" upto="" expect="" arg
	for arg in "$@"; do
		if [[ "${expect}" == "upto" ]]; then
			upto="${arg}"
			expect=""
			continue
		fi
		case "${arg}" in
		--force) force="yes" ;;
		--baseline-only) baseline_only="yes" ;;
		--upto) expect="upto" ;;
		--upto=*) upto="${arg#--upto=}" ;;
		-h | --help) usage ;;
		-*) die 2 "unknown option: ${arg}" ;;
		*)
			[[ -z "${version}" ]] || die 2 "more than one version given: ${version} and ${arg}"
			version="${arg}"
			;;
		esac
	done
	[[ -z "${expect}" ]] || die 2 "--upto needs a patch name"

	kk_resolve "${version}"

	local -a patches=()
	if [[ "${baseline_only}" == "no" ]]; then
		mapfile -t patches < <(kk_read_series "${KK_SERIES}")
		((${#patches[@]} > 0)) || die 2 "the series names no patches: ${KK_SERIES}"
		if [[ -n "${upto}" ]]; then
			local -a cut=() p found="no"
			for p in "${patches[@]}"; do
				cut+=("${p}")
				[[ "${p}" == "${upto}" ]] && found="yes" && break
			done
			[[ "${found}" == "yes" ]] || die 2 "--upto ${upto}: not in the series"
			patches=("${cut[@]}")
		fi
	fi

	if [[ -d "${KK_TREE}/.git" && "${force}" == "no" ]]; then
		printf 'reusing the prepared tree at %s (pass --force to rebuild it)\n' "${KK_TREE}"
		return 0
	fi

	rm -rf "${KK_TREE}"
	mkdir -p "${KK_WORKROOT}"
	kk_extract "${KK_TREE}"
	printf 'extracted %s -> %s\n' "${KK_SOURCE}" "${KK_TREE}"
	kk_git_init "${KK_TREE}" "baseline: ${KK_NAME} ${KK_TAG} (${KK_COMMIT})"

	((${#patches[@]} > 0)) || {
		printf 'prepared the baseline only, at %s\n' "${KK_TREE}"
		return 0
	}

	git -C "${KK_TREE}" checkout -q -b series
	local name i=0 rc
	for name in "${patches[@]}"; do
		i=$((i + 1))
		rc=0
		kk_apply "${KK_TREE}" "${KK_SERIES_DIR}/${name}" -s || rc=$?
		if ((rc != 0)); then
			die 1 "[${i}/${#patches[@]}] ${name} did not apply (patch exited ${rc}); the tree stops at the patch before it"
		fi
		kk_commit_patch "${KK_TREE}" "${KK_SERIES_DIR}/${name}"
		printf 'applied [%d/%d] %s\n' "${i}" "${#patches[@]}" "${name}"
	done
	printf 'prepared %s: %d patches on %s, branch series at %s\n' \
		"${KK_TREE}" "${#patches[@]}" "${KK_TAG}" "$(git -C "${KK_TREE}" rev-parse --short HEAD)"
}

main "$@"
