#!/usr/bin/env bash
# Shared resolution, series parsing and patch handling for the kekkai tooling.
#
# Sourced, never executed. Every other script starts with:
#
#     source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
#
# Modelled on zed-patches/scripts/lib.sh, but not shared with it: that library resolves
# a Zed snapshot from an ebuild's EGIT_COMMIT and a commit-named archive, while kekkai
# pins an upstream release tag in a file of its own (../upstream). Parameterising one
# library for both shapes would have cost more than the ~200 lines it saves.

set -euo pipefail

KK_DEFAULT_DISTDIR="/var/cache/distfiles"

# die <status> <message...> -- report on stderr and leave with <status>.
die() {
	local status="$1"
	shift
	printf 'error: %s\n' "$*" >&2
	exit "${status}"
}

# kk_repo_root -- the repository this script belongs to.
kk_repo_root() {
	local here="${BASH_SOURCE[0]%/*}"
	[[ "${here}" == "${BASH_SOURCE[0]}" ]] && here="."
	(cd "${here}/.." && pwd)
}

# kk_pin_get <pin-file> <key> -- the value of key=value in a pin file, or nothing.
kk_pin_get() {
	local file="$1" key="$2" line
	while IFS= read -r line || [[ -n "${line}" ]]; do
		[[ "${line}" =~ ^[[:space:]]*(#|$) ]] && continue
		if [[ "${line}" == "${key}="* ]]; then
			printf '%s' "${line#"${key}"=}"
			return 0
		fi
	done <"${file}"
	return 0
}

# kk_resolve [<version>] -- resolve one series and export what the scripts need.
#
# The pin is read from patches/kekkai-<version>/upstream when that file exists (refresh.sh
# writes one for a version not yet promoted), else from the repository's ./upstream.
#
# Exports KK_REPO KK_VERSION KK_SERIES_DIR KK_SERIES KK_PIN KK_NAME KK_TAG KK_COMMIT
# KK_ARCHIVE KK_DISTDIR KK_FORK KK_WORKROOT KK_TREE.
kk_resolve() {
	local version="${1:-}"
	KK_REPO="${KK_REPO:-$(kk_repo_root)}"
	if [[ -z "${version}" ]]; then
		[[ -r "${KK_REPO}/upstream" ]] || die 2 "no pin file: ${KK_REPO}/upstream"
		version="$(kk_pin_get "${KK_REPO}/upstream" version)"
		[[ -n "${version}" ]] || die 2 "${KK_REPO}/upstream names no version"
	fi
	KK_VERSION="${version}"
	KK_SERIES_DIR="${KK_REPO}/patches/kekkai-${KK_VERSION}"
	KK_SERIES="${KK_SERIES_DIR}/series"
	if [[ -r "${KK_SERIES_DIR}/upstream" ]]; then
		KK_PIN="${KK_SERIES_DIR}/upstream"
	else
		KK_PIN="${KK_REPO}/upstream"
	fi
	[[ -r "${KK_PIN}" ]] || die 2 "no pin file for ${KK_VERSION}"
	[[ "$(kk_pin_get "${KK_PIN}" version)" == "${KK_VERSION}" ]] ||
		die 2 "${KK_PIN} pins version $(kk_pin_get "${KK_PIN}" version), not ${KK_VERSION}"
	KK_NAME="$(kk_pin_get "${KK_PIN}" name)"
	KK_TAG="$(kk_pin_get "${KK_PIN}" tag)"
	KK_COMMIT="$(kk_pin_get "${KK_PIN}" commit)"
	KK_ARCHIVE="$(kk_pin_get "${KK_PIN}" archive)"
	[[ -n "${KK_NAME}" && -n "${KK_TAG}" && -n "${KK_COMMIT}" ]] ||
		die 2 "${KK_PIN} must set name, tag and commit"
	KK_DISTDIR="${KK_DISTDIR:-${KK_DEFAULT_DISTDIR}}"
	# The fork clone, used when the archive is not in DISTDIR and by patch-branches.sh.
	KK_FORK="${KK_FORK:-${KK_REPO}/../ai-jail/fork}"
	KK_WORKROOT="${KK_WORKROOT:-${KK_REPO}/work}"
	KK_TREE="${KK_WORKROOT}/kekkai-${KK_VERSION}"
	export KK_REPO KK_VERSION KK_SERIES_DIR KK_SERIES KK_PIN KK_NAME KK_TAG KK_COMMIT
	export KK_ARCHIVE KK_DISTDIR KK_FORK KK_WORKROOT KK_TREE
}

# kk_read_series <series> -- the patch file names in apply order, one per line.
# Blank lines and comments are skipped; every named file must exist beside the series.
kk_read_series() {
	local series="$1" dir line
	[[ -r "${series}" ]] || die 2 "no series file: ${series}"
	dir="${series%/*}"
	while IFS= read -r line || [[ -n "${line}" ]]; do
		line="${line%%#*}"
		line="${line#"${line%%[![:space:]]*}"}"
		line="${line%"${line##*[![:space:]]}"}"
		[[ -z "${line}" ]] && continue
		[[ -f "${dir}/${line}" ]] || die 2 "the series names ${line}, which is not in ${dir}"
		printf '%s\n' "${line}"
	done <"${series}"
}

# kk_header_lines <patch> -- how many lines precede the first diff.
#
# The diff starts at the first `diff --git ` line, or at a `--- ` line directly followed by
# `+++ ` (a bare unified diff, as the launcher patch is). Prose above it is the header.
kk_header_lines() {
	awk '
		/^diff --git / { print NR - 1; found = 1; exit }
		prev ~ /^--- / && /^\+\+\+ / { print NR - 2; found = 1; exit }
		{ prev = $0 }
		END { if (!found) print -1 }
	' "$1"
}

# kk_header <patch> -- the header text (possibly empty).
kk_header() {
	local n
	n="$(kk_header_lines "$1")"
	((n >= 0)) || die 2 "$1 contains no diff"
	((n == 0)) || head -n "${n}" "$1"
}

# kk_extract <dest> -- unpack the pinned upstream source into <dest> (which must not exist).
#
# The DISTDIR archive comes first: it is what Portage fetched and checksummed, so the tree
# is the one the ebuild builds. Without it, the fork clone exports the pinned commit, after
# checking the tag still names that commit (a moved tag would be a different upstream).
kk_extract() {
	local dest="$1" archive="${KK_DISTDIR}/${KK_ARCHIVE}" first root tmp
	[[ ! -e "${dest}" ]] || die 2 "refusing to extract over ${dest}"
	tmp="$(mktemp -d "${dest%/*}/.extract.XXXXXX")"
	if [[ -n "${KK_ARCHIVE}" && -f "${archive}" ]]; then
		first="$(tar -tzf "${archive}" 2>/dev/null | head -n1 || true)"
		root="${first%%/*}"
		[[ "${root}" == "${KK_NAME}-${KK_VERSION}" ]] || {
			rm -rf "${tmp}"
			die 2 "archive root is '${root}', expected '${KK_NAME}-${KK_VERSION}' -- extracting nothing"
		}
		tar -xzf "${archive}" -C "${tmp}"
		mv "${tmp}/${root}" "${dest}"
		KK_SOURCE="archive ${archive}"
	else
		[[ -d "${KK_FORK}" ]] || {
			rm -rf "${tmp}"
			die 2 "neither ${archive} nor the fork clone ${KK_FORK} is available"
		}
		local resolved
		resolved="$(git -C "${KK_FORK}" rev-parse --verify --quiet "refs/tags/${KK_TAG}^{commit}" || true)"
		[[ "${resolved}" == "${KK_COMMIT}" ]] || {
			rm -rf "${tmp}"
			die 2 "tag ${KK_TAG} in ${KK_FORK} is '${resolved:-missing}', the pin says ${KK_COMMIT}"
		}
		mkdir -p "${tmp}/src"
		git -C "${KK_FORK}" archive --format=tar "${KK_COMMIT}" | tar -xf - -C "${tmp}/src"
		mv "${tmp}/src" "${dest}"
		KK_SOURCE="fork ${KK_FORK} at ${KK_TAG} (${KK_COMMIT:0:12})"
	fi
	rmdir "${tmp}"
	export KK_SOURCE
}

# kk_git_init <tree> <message> -- make <tree> a repository with one baseline commit.
# Identity and diff format are local, so nothing depends on the user's global config.
kk_git_init() {
	local tree="$1" message="$2"
	git -C "${tree}" init -q -b baseline
	git -C "${tree}" config user.name "kekkai"
	git -C "${tree}" config user.email "kekkai@localhost"
	git -C "${tree}" config commit.gpgsign false
	git -C "${tree}" config diff.noprefix false
	# -f: an upstream .gitignore must not leave part of the source unrecorded.
	git -C "${tree}" add -A -f
	git -C "${tree}" commit -q -m "${message}"
}

# kk_apply <tree> <patch> [extra patch(1) options...] -- apply one patch strictly.
# Fuzz 0: a patch that only applies with fuzz has context that no longer matches, which
# is a refresh to do, not something to let eapply's default fuzz hide.
kk_apply() {
	local tree="$1" patch="$2"
	shift 2
	(cd "${tree}" && patch -p1 -f -F0 -N --no-backup-if-mismatch "$@" <"${patch}")
}

# kk_commit_patch <tree> <patch> -- commit the working tree as one commit per patch: the
# subject is the file name (unique and greppable), the body the patch's header, so
# `git log` in the prepared tree reads like the series.
kk_commit_patch() {
	local tree="$1" patch="$2" msg
	msg="$(mktemp)"
	{
		printf '%s\n\n' "${patch##*/}"
		kk_header "${patch}"
	} >"${msg}"
	git -C "${tree}" add -A -f -- . ':!*.orig' ':!*.rej'
	git -C "${tree}" commit -q --allow-empty -F "${msg}"
	rm -f "${msg}"
}
