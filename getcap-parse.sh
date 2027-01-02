#!/usr/bin/env bash
getcap-parse() {
	local buf='' line='' path
	while IFS='' read -r -d $'\n' line; do
		buf+="${buf:+$'\n'}${line}"
		# A partial line may itself be an existing path.
		[[ ${buf} == *' '* ]] || continue
		path="${buf% *}"
		# Older getcap versions separate the path and capabilities with " = ".
		if [[ ${path} == *' =' && ! -e ${path} ]]; then
			path="${path% =}"
		fi
		if [[ -z ${1:-} && -e ${path} && -e ${buf} ]]; then
			getcap-parse rechecked < <(getcap "${buf}" "${path}")
			buf=''
		elif [[ -e ${path} ]]; then
			printf '%s\0' "${path}" "${buf##* }"
			buf=''
		fi
	done
	if [[ ${buf} == *' '* ]]; then
		printf '%s\0' "${path}" "${buf##* }"
		buf=''
	fi
}
export -f getcap-parse
