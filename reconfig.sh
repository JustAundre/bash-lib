#!/usr/bin/env bash
reconfig() {
	local OPTIND=1 opt delimiter=' ' default_delimiter=1 exception='abort' create_nonexistent=0 key value file lines=() found=0 i stripped
	while getopts 'd:x:p' opt; do
		case ${opt} in
		d)
			delimiter="${OPTARG}"
			default_delimiter=0
			;;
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
	mapfile lines <"${file}" || return 3
	for i in "${!lines[@]}"; do
		# Match spaces or tabs by default. Explicit delimiters remain literal.
		stripped=${lines[i]#"${lines[i]%%[![:space:]]*}"}
		if ((default_delimiter)); then
			[[ ${stripped} == "${key}"[[:blank:]]* ]] || continue
		else
			[[ ${stripped} == "${key}${delimiter}"* ]] || continue
		fi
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
				lines[i]="${key}${delimiter}${value}"$'\n'
				;;
		esac
	done
	if ((found)) && [[ ${exception} == 'replace' ]]; then
		printf '%s' "${lines[@]}" >"${file}" || return 3
	else
		if ((${#lines[@]})) && [[ ${lines[-1]} != *$'\n' ]]; then
			printf '\n' >>"${file}" || return 3
		fi
		printf '%s\n' "${key}${delimiter}${value}" >>"${file}" || return 3
	fi
}
export -f reconfig
