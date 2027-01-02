#!/usr/bin/env bash





#
# Environment Setup
#
set -u
STRICT=0
MODE='all'
FIX=0
HELP_PATH="${0}.help.md"
for arg in "${@}"; do
	case "${arg}" in
		--staged) MODE='staged' ;;
		--strict) STRICT=1 ;;
		--fix) FIX=1 ;;
		*)
			echo "E: unknown option: ${arg@Q}" >&2
			exit 1
			;;
	esac
done





#
# Standardize File Permissions
#
files=()
while IFS='' read -r -d '' path; do
	[[ -L ${path} || -d ${path} ]] && continue
	[[ "$(stat -c %a -- "${path}")" == 700 ]] || files+=("${path}")
done < <(
	if [[ "${MODE}" == staged ]]; then
		git diff --name-only --cached -z --diff-filter=ACMRTUXB
	else
		git ls-files -z
	fi
)
((${#files[@]})) || exit 0
if ((FIX)); then
	chmod 700 -- "${files[@]}"
else
	printf '%s\0' "${files[@]}"
	if ((STRICT)); then exit 2; fi
fi
