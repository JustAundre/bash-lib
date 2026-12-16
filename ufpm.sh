#!/usr/bin/env bash
ufpm() {
	local command="${1}"
	shift
	case "${command}" in
	'query-owner')
		local path='' paths=("${@}") wip_result=''
		for path in "${paths[@]}"; do
			case "${pkg_backend}" in
			'apt-get')
				result="$(dpkg -S -- "${path}")"
				[[ -z ${result} && ${path:0:5} == '/usr/' ]] &&
					result="$(dpkg -S -- "${path#'/usr'}")"
					result="${wip_result%%[:,]*}"
				;;
			'dnf'|'yum')
				result="$(rpm -qf --qf '%{NAME}\n' -- "${path}")"
				;;
			'pacman')
				result="$(pacman -Q -o -q -- "${path}")"
				;;
			'pkg')
				result="$(pkg which -q -- "${path}")"
				;;
			esac
			[[ -n ${result} ]] && printf '%s%0' "${result}"
		done
		;;
	*)
		log e "unknown command: ${command@Q}"
		return 1
		;;
	esac
}
export -f ufpm
