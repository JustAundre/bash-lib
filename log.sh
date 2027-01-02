#!/usr/bin/env bash
log() {
	local OPTIND=1 opt alt_stdin=''
	while getopts 'u:' opt; do
		case ${opt} in
		# Does NOT imply reading from stdin
		u)
			if [[ ! "${OPTARG}" =~ ^[0-9]+$ ]]; then
				log e 'invalid file descriptor, must be a non-negative integer.'
				return 2
			elif [[ ! -e "/dev/fd/${OPTARG}" ]]; then
				log e 'invalid file descriptor; it must be open.'
				return 3
			fi
			alt_stdin="${OPTARG}"
			;;
		*)
			return 1
			;;
		esac
	done
	shift "$((OPTIND - 1))"
	if [[ -n ${FUNCNAME[1]:-} && ${FUNCNAME[1]} != 'main' && ${FUNCNAME[1]} != 'source' ]]; then
		local _BASH_LIB_LOG_BASE_NAME="${FUNCNAME[1]}"
	elif [[ -z ${_BASH_LIB_LOG_BASE_NAME:-} && -n ${BASH_SOURCE[1]:-} ]]; then
		local _BASH_LIB_LOG_BASE_NAME="${BASH_SOURCE[1]##*/}"
	elif [[ -z ${_BASH_LIB_LOG_BASE_NAME:-} ]]; then
		local _BASH_LIB_LOG_BASE_NAME="${0##*/}"
	fi
	[[ ${FUNCNAME[0]}${FUNCNAME[1]:-}${FUNCNAME[2]:-} == "${FUNCNAME[0]}${FUNCNAME[0]}${FUNCNAME[0]}" ]] &&
		echo "${ansii[rev]}${ansii[red]}E: ${_BASH_LIB_LOG_BASE_NAME}: recursive error detected.${ansii[reset]}" >&2 && return 1
	#
	# Catch positional arguments (or stdin if none found)
	local type="${1:-}" input=()
	shift 1
	if (($#)); then
		input=("${@}")
	elif [[ -n ${alt_stdin} ]]; then
		mapfile -t -u "${alt_stdin}" input
	elif [[ ! -t 0 ]]; then
		mapfile -t input
	fi
	#
	# If no input, silently return with success.
	((${#input[@]})) || return 0
	#
	# Parse input
	case "${type}" in
	i) echo "${ansii[rev]}${ansii[cyan]}i: ${_BASH_LIB_LOG_BASE_NAME}: ${input[*]}${ansii[reset]}" ;;
	w) echo "${ansii[rev]}${ansii[yellow]}W: ${_BASH_LIB_LOG_BASE_NAME}: ${input[*]}${ansii[reset]}" >&2 ;;
	e) echo "${ansii[rev]}${ansii[red]}E: ${_BASH_LIB_LOG_BASE_NAME}: ${input[*]}${ansii[reset]}" >&2 ;;
	*)
		log e "unknown log type ${type@Q}."' Valid options are "i" (info), "w" (warning), or "e" (error).'
		return 4
		;;
	esac
}
export -f log
