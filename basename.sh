#!/usr/bin/env bash
basename() {
	[[ ${1:-} != -- ]] || shift
	(($#)) || return 1
	local path="${1}"
	local suffix="${2:-}"
	while [[ ${path} == *'/' && ${path} != '/' ]]; do
		path="${path%/}"
	done
	local name="${path##*/}"
	if [[ -n ${suffix} && ${name} == *"${suffix}" && ${name} != "${suffix}" ]]; then
		name="${name%"${suffix}"}"
	fi
	[[ ${path} != / ]] || name=/
	printf '%s\n' "${name}"
}
export -f basename
