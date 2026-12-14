#!/usr/bin/env bash
# The data generations a pull request leaves (spec 0003), for each bundle
# manifest at its head that declares database_schema_produces there or at its
# base. A bundle new at the head is compared with nothing, and one gone from
# it ships no release.
# morzer installs a release unattended only at the installed one's generation
# or lower, so an image's move must raise it. It fails when:
#
#   - an images entry's repo:tag moved, or an entry came or went (the digest
#     aside), and the generation is not the base's plus one;
#   - the generation went down, or was removed;
#   - database_schema_produces and database_schema_max differ;
#   - the base declared no generation and an image moved: the release that
#     first declares one keeps its images;
#   - the generation is above 1 and the manifest declares no upgrade_from.
#
# Each finding is printed before it fails. It reads the manifests' own shape,
# as each app's hooks/migrate does: two-space keys under compatibility and
# images.
#
#   generation.sh [<base> [<head>]]   HEAD^1 and HEAD by default: pr.yml checks
#                                     out the merge commit, whose first parent
#                                     is the base branch
set -euo pipefail
base=${1:-HEAD^1}
head=${2:-HEAD}

# A compatibility number of <path> at <rev>, or nothing.
field() { # <rev> <path> <field>
	{ git show "$1:$2" 2>/dev/null || true; } | sed -n "s/^  $3: *\([0-9][0-9]*\).*/\1/p"
}

# Each images entry of <path> at <rev> as name=repo:tag, the digest left out.
images() { # <rev> <path>
	{ git show "$1:$2" 2>/dev/null || true; } | awk '
		/^images:/ { f = 1; next }
		/^[^ #]/ { f = 0 }
		f && /^  [A-Za-z0-9_-]+:/ { sub(/^  /, ""); sub(/: */, "="); sub(/@sha256:.*/, ""); print }' | sort
}

# The entries only in the first list, without their names: "none" if none.
only() { # <list> <list>
	comm -23 <(printf '%s\n' "$1") <(printf '%s\n' "$2") | sed -n 's/^[^=]*=//p' | paste -sd, - | sed 's/^$/none/'
}

failed=0
flag() {
	echo "$*" >&2
	failed=1
}

checked=0
while read -r manifest; do
	bundle=${manifest#*/}
	bundle=${bundle%%/*}
	now=$(field "${head}" "${manifest}" database_schema_produces)
	was=$(field "${base}" "${manifest}" database_schema_produces)
	[ -n "${now}${was}" ] || continue
	checked=$((checked + 1))
	if [ -z "${now}" ]; then
		flag "${bundle}: its generation (database_schema_produces and database_schema_max) was removed; it was ${was}"
		continue
	fi
	max=$(field "${head}" "${manifest}" database_schema_max)
	[ "${max}" = "${now}" ] \
		|| flag "${bundle}: database_schema_produces is ${now} and database_schema_max ${max:-not declared}: both are its generation, always equal"

	if git cat-file -e "${base}:${manifest}" 2>/dev/null; then
		from=$(images "${base}" "${manifest}")
		to=$(images "${head}" "${manifest}")
		if [ "${from}" != "${to}" ]; then
			moved="from $(only "${from}" "${to}") to $(only "${to}" "${from}")"
			if [ -z "${was}" ]; then
				flag "${bundle}: its image moved ${moved} in the release that first declares its generation; that release keeps its images, and the move comes after it"
			elif [ "${now}" != "$((was + 1))" ]; then
				flag "${bundle}: its image moved ${moved}, so its generation (database_schema_produces and database_schema_max) goes from ${was} to $((was + 1))"
			fi
		fi
		if [ -n "${was}" ] && [ "${now}" -lt "${was}" ]; then
			flag "${bundle}: its generation went down from ${was} to ${now}; it never does"
		fi
	fi

	if [ "${now}" -gt 1 ] && ! git show "${head}:${manifest}" | grep -E '^  upgrade_from: *[^ #]' >/dev/null; then
		flag "${bundle}: its generation is ${now} and it declares no upgrade_from: set \">=\" the first release that declared a generation, so a machine on an older one updates to it first"
	fi
done < <(git ls-tree -r --name-only "${head}" | grep -E '^(cover-apps|utils)/[^/]+/bundle/manifest\.yaml$')

echo "generation.sh: ${checked} bundle(s) declare a generation"
exit "${failed}"
