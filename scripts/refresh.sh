#!/usr/bin/env bash
# Carry the series onto a new upstream release.
#
#     refresh.sh --from <version> --to <version> --tag <tag> [--commit <sha>] [--archive <file>]
#
# Copies patches/kekkai-<from>/ to patches/kekkai-<to>/, writes that directory's own
# `upstream` pin, prepares the new upstream as a baseline, then applies each patch and
# regenerates its diff against the new source. Each patch keeps its header -- everything
# above its first diff -- byte for byte; only the diff below it is rebuilt.
#
# --commit defaults to what <tag> resolves to in the fork clone (which must have fetched
# it); --archive to <name>-<to>.tar.gz. The source series is read-only throughout.
#
# Once the new series is verified, promote its pin: `mv patches/kekkai-<to>/upstream upstream`.
#
# Exit: 0 refreshed · 1 a patch conflicted (the .rej files are left in work/) · 2 environment.

set -euo pipefail

# shellcheck source=scripts/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

usage() {
	printf 'usage: %s --from <version> --to <version> --tag <tag> [--commit <sha>] [--archive <file>]\n' "${0##*/}" >&2
	exit 2
}

# regenerate <original> <diff> <out> -- the original's header, then the fresh diff.
regenerate() {
	local original="$1" diff="$2" out="$3"
	{
		kk_header "${original}"
		cat "${diff}"
	} >"${out}"
}

main() {
	local from="" to="" tag="" commit="" archive="" expect="" arg
	for arg in "$@"; do
		if [[ -n "${expect}" ]]; then
			printf -v "${expect}" '%s' "${arg}"
			expect=""
			continue
		fi
		case "${arg}" in
		--from | --to | --tag | --commit | --archive) expect="${arg#--}" ;;
		-h | --help) usage ;;
		*) die 2 "unexpected argument: ${arg}" ;;
		esac
	done
	[[ -z "${expect}" ]] || die 2 "--${expect} needs a value"
	[[ -n "${from}" && -n "${to}" && -n "${tag}" ]] || usage
	[[ "${from}" != "${to}" ]] || die 2 "--from and --to are the same version"

	kk_resolve "${from}"
	local src_dir="${KK_SERIES_DIR}" name="${KK_NAME}" repo
	repo="$(kk_pin_get "${KK_PIN}" repo)"
	local dst_dir="${KK_REPO}/patches/kekkai-${to}"
	[[ ! -e "${dst_dir}" ]] || die 2 "${dst_dir} already exists -- refusing to clobber a partial refresh"

	if [[ -z "${commit}" ]]; then
		commit="$(git -C "${KK_FORK}" rev-parse --verify --quiet "refs/tags/${tag}^{commit}" || true)"
		[[ -n "${commit}" ]] || die 2 "tag ${tag} is not in ${KK_FORK}: fetch it, or pass --commit"
	fi
	local tag_sha
	tag_sha="$(git -C "${KK_FORK}" rev-parse --verify --quiet "refs/tags/${tag}" || true)"

	cp -a "${src_dir}" "${dst_dir}"
	rm -f "${dst_dir}/upstream"
	{
		printf '# Pin for the series refreshed from %s on %s; promote to ../../upstream once verified.\n' \
			"${from}" "$(date -u +%Y-%m-%d)"
		printf 'repo=%s\nname=%s\nversion=%s\ntag=%s\n' "${repo}" "${name}" "${to}" "${tag}"
		[[ -z "${tag_sha}" ]] || printf 'tag_sha=%s\n' "${tag_sha}"
		printf 'commit=%s\narchive=%s\n' "${commit}" "${archive:-${name}-${to}.tar.gz}"
	} >"${dst_dir}/upstream"
	sed -i "s/^# Apply order for kekkai ${from//./\\.} = upstream ai-jail v${from//./\\.}/# Apply order for kekkai ${to} = upstream ai-jail ${tag}/" \
		"${dst_dir}/series"
	printf 'copied %s -> %s\n' "${src_dir}" "${dst_dir}"

	kk_resolve "${to}"
	local -a patches=()
	mapfile -t patches < <(kk_read_series "${KK_SERIES}")
	"$(dirname "${BASH_SOURCE[0]}")/prepare-tree.sh" "${to}" --force --baseline-only
	git -C "${KK_TREE}" checkout -q -b series

	local diff_file total="${#patches[@]}" i=0 rc p
	diff_file="$(mktemp)"
	# shellcheck disable=SC2064  # the path is fixed at trap time, deliberately
	trap "rm -f '${diff_file}'" EXIT
	for p in "${patches[@]}"; do
		i=$((i + 1))
		rc=0
		# Fuzz is allowed here, unlike verify.sh: the point is to land the hunk and then
		# rewrite its context from the new source, so the result applies at fuzz 0.
		(cd "${KK_TREE}" && patch -p1 -f --no-backup-if-mismatch -s <"${KK_SERIES_DIR}/${p}") || rc=$?
		if ((rc != 0)); then
			printf '\n%s conflicts against %s (patch exited %d); .rej files kept under %s\n' \
				"${p}" "${tag}" "${rc}" "${KK_TREE}" >&2
			printf 'not processed: %s\n' "${patches[*]:i}" >&2
			exit 1
		fi
		git -C "${KK_TREE}" add -A -f -- . ':!*.orig' ':!*.rej'
		git -C "${KK_TREE}" diff --cached --no-renames HEAD >"${diff_file}"
		regenerate "${KK_SERIES_DIR}/${p}" "${diff_file}" "${KK_SERIES_DIR}/${p}.new"
		mv "${KK_SERIES_DIR}/${p}.new" "${KK_SERIES_DIR}/${p}"
		kk_commit_patch "${KK_TREE}" "${KK_SERIES_DIR}/${p}"
		printf 'refreshed [%d/%d] %s\n' "${i}" "${total}" "${p}"
	done
	printf '\nall %d patches refreshed onto %s in %s\nnext: verify.sh %s\n' "${total}" "${tag}" "${dst_dir}" "${to}"
}

main "$@"
