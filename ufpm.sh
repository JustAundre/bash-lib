#!/usr/bin/env bash
# query-owner emits one NUL-terminated result per path, empty for unknown owners.
ufpm() {
	local command="$1" path result status=0
	shift
	if [[ ${command} != query-owner ]]; then
		log e "unknown command: ${command@Q}"
		return 1
	fi
	for path in "$@"; do
		case "${pkg_backend}" in
		'apt-get')
			# Merged-/usr systems can still record the original path in dpkg.
			if ! result="$(dpkg -S -- "${path}" 2>/dev/null)"; then
				result=''
				if [[ ${path} == /usr/* ]]; then
					result="$(dpkg -S -- "${path#/usr}" 2>/dev/null)" || result=''
				fi
			fi
			# dpkg can list several owners on one line or return several matches.
			if [[ ${result} != *$'\n'* && ${result} == *': '* ]]; then
				result="${result%%:*}"
				[[ ${result} != *,* ]] || result=''
			else
				result=''
			fi
			;;
		'dnf'|'yum')
			result="$(rpm -qf --qf '%{NAME}\n' -- "${path}" 2>/dev/null)" || result=''
			;;
		'pacman')
			result="$(pacman -Qoq -- "${path}" 2>/dev/null)" || result=''
			;;
		'pkg')
			result="$(pkg which -q -- "${path}" 2>/dev/null)" || result=''
			;;
		*)
			log e "Unsupported package backend: ${pkg_backend@Q}" >&2
			return 2
			;;
		esac
		# Diagnostics and ambiguous output must never reach a removal menu.
		if [[ -z ${result} || ${result} == -* || ${result} == *[[:space:]]* ]]; then
			status=1
			result=''
		fi
		printf '%s\0' "${result}"
	done
	return "${status}"
}
export -f ufpm
