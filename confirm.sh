#!/usr/bin/env bash
confirm() {
	local response='' break=0
	until [[ ${response} =~ ^[YyNn]$ ]]; do
		if ((break >= 5)); then
			log w 'invalid submission recieved more than 5 times, assuming no...'
			break
		fi
		read -r -e -p "${ansii[rev]}${ansii[lime]}Q: ${1}? [y/n]: ${ansii[reset]}" response
		((break++))
	done
	[[ ${response} =~ ^[Yy]$ ]]
}
export -f confirm
