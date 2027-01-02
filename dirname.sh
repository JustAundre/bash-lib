#!/usr/bin/env bash
dirname() {
	[[ ${1:-} != -- ]] || shift
	(($#)) || return 1
	local path="${1}"
	while [[ ${path} == *'/' && ${path} != '/' ]]; do
		path="${path%/}"
	done
	local dir="${path%/*}"
	if [[ ${dir} == "${path}" ]]; then
		echo '.'
	elif [[ -z ${dir} ]]; then
		echo '/'
	else
		while [[ ${dir} == */ && ${dir} != / ]]; do
			dir="${dir%/}"
		done
		printf '%s\n' "${dir}"
	fi
}
export -f dirname
