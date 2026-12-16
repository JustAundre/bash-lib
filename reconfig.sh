#!/usr/bin/env bash
reconfig() {
	local OPTIND=1 opt delimiter=' ' exception='abort' create_nonexistent=0 key value file lines=() found=0 i stripped
	while getopts 'd:x:p' opt; do
		case ${opt} in
		d) delimiter="${OPTARG}" ;;
		x) exception="${OPTARG}" ;;
		p) create_nonexistent=1 ;;
		*) return 1 ;;
		esac
	done
	shift "$((OPTIND - 1))"
	if (($# != 3)); then
		log e 'Insufficient arguments.'
		return 1
	fi
	key=${1} value=${2} file=${3}
	if [[ ! ${exception} =~ ^('replace'|'append'|'abort')$ ]]; then
		log e "invalid -x argument ${exception@Q}"
		return 1
	fi
	if [[ ! -e ${file} ]]; then
		if ((create_nonexistent)); then
			{ [[ ${file} != */* ]] || mkdir -p -- "${file%/*}/"; } && : >>"${file}" || return 3
		else
			log e "${file@Q}: No such file or directory."
			return 3
		fi
	elif [[ ! -f ${file} ]]; then
		log e "${file@Q}: Is a directory."
		return 3
	fi
	mapfile -t lines <"${file}" || return 3
	for i in "${!lines[@]}"; do
		# Strip leading whitespace, then match key+delimiter as a literal prefix
		stripped=${lines[i]#"${lines[i]%%[![:space:]]*}"}
		[[ ${stripped} == "${key}${delimiter}"* ]] || continue
		found=1
		case ${exception} in
			abort)
				log e "aborted: ${key@Q} is already defined in ${file@Q}."
				return 2
				;;
			append)
				break
				;;
			replace)
				lines[i]=${key}${delimiter}${value}
				;;
		esac
	done
	if ((found)) && [[ ${exception} == 'replace' ]]; then
		for i in "${!lines[@]}"; do
			echo "${lines[i]}"
		done >"${file}" || return 3
	else
		echo "${key}${delimiter}${value}" >>"${file}" || return 3
	fi
}
export -f reconfig
