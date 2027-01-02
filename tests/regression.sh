#!/usr/bin/env bash
# Exercise library contracts without a terminal, package database or root.
# shellcheck disable=SC1091,SC2329
set -eo pipefail
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }
for helper in ./*.sh; do
	source "$helper"
done

# d58c17b and 2f1b556. Preserve the caller's descriptors and option index.
OPTIND=7
exec {fd}<<<'alternate input'
log -u "$fd" w >"$tmp/out" 2>"$tmp/err" <<<'standard input'
[[ ! -s $tmp/out && $(<"$tmp/err") == *'alternate input'* && $OPTIND == 7 ]] || fail 'log descriptor'
log -u "$fd" i 'explicit message' >"$tmp/out"
[[ $(<"$tmp/out") == *'explicit message'* ]] || fail 'log argument precedence'
exec {fd}<&-
if log -u 9 e 9<&- 2>/dev/null; then fail 'closed descriptor accepted'; fi
OPTIND=1
(
	set -u
	log i 'strict caller' >"$tmp/out"
	log w </dev/null
	[[ $(<"$tmp/out") == *'strict caller'* ]] || fail 'log under nounset'
)

# 680a325 and Linsec a7e80d6. A key restarts the menu, a timeout continues.
REPLY=outer
pause 0 <<<x >/dev/null || fail 'indefinite pause rejected a key'
pause 10 <<<x >/dev/null || fail 'timed pause rejected a key'
if pause 10 </dev/null >/dev/null; then fail 'EOF treated as a key'; fi
[[ $REPLY == outer ]] || fail 'pause leaked REPLY'
confirm 'First' <<<y || fail 'affirmative response'
if confirm 'Second' </dev/null 2>/dev/null; then fail 'confirmation carried over'; fi
echo 'PASS logging, pauses and independent confirmations'

# 876ee30 and eaa0496. Exercise real keyboard parsing and output framing.
(
	clear() { :; }
	i=outer sel=outer
	exec {__cl_new_ui_fd}>"/dev/null"
	trap 'echo caller' INT
	original="$(trap -p INT)"
	cl-new -mo -- -one $'two\nlines' three <<< $' \e[B ' >"$tmp/choices"
	printf '%s\0' -one $'two\nlines' >"$tmp/expected"
	cmp "$tmp/expected" "$tmp/choices" || fail 'multi-select output'
	[[ $i == outer && $sel == outer ]] || fail 'menu variable leak'
	cl-new -o one two <<<'' >"$tmp/choices"
	[[ ! -s $tmp/choices ]] || fail 'cancelled menu retained selections'
	status=0
	cl-new one </dev/null || status=$?
	[[ $status == 1 ]] || fail 'EOF treated as SIGINT or success'
	parent=$BASHPID
	clear() { [[ $BASHPID == "$parent" ]] || kill -INT "$BASHPID"; }
	status=0
	cl-new one </dev/null || status=$?
	[[ $status == 130 ]] || fail 'interrupt treated as EOF'
	[[ $(trap -p INT) == "$original" ]] || fail 'menu leaked its interrupt handler'
)
echo 'PASS menu options, NUL framing, cancellation and EOF'

# 59a24d7 and 2f1b556. Comments and similar keys must survive replacement.
file="$tmp/with spaces/config"
if reconfig -d = key value "$file" 2>/dev/null; then fail 'missing file created without -p'; fi
reconfig -p -d = key value "$file"
printf '%s\n' -n -e >>"$file"
printf '#key=no\nkey_more=no\n key=two\n' >>"$file"
if reconfig -d = key ignored "$file" 2>/dev/null; then fail 'duplicate accepted'; fi
reconfig -d = -x replace key 'x/y&z' "$file"
[[ $(<"$file") == $'key=x/y&z\n-n\n-e\n#key=no\nkey_more=no\nkey=x/y&z' ]] || fail 'literal replacement'
reconfig -d = -x append key last "$file"
[[ $(tail -1 "$file") == 'key=last' ]] || fail 'append'
printf 'last=noeol' >"$file"
reconfig -d = -x append last val "$file"
[[ $(<"$file") == $'last=noeol\nlast=val' ]] || fail 'unterminated entry joined with new key'
printf ' PASS_MIN_DAYS\t0\n# PASS_MIN_DAYS 3\nPASS_MIN_DAYS_OTHER 0\n' >"$file"
reconfig -x replace PASS_MIN_DAYS 1 "$file"
reconfig -x replace PASS_MIN_DAYS 2 "$file"
[[ $(<"$file") == $'PASS_MIN_DAYS 2\n# PASS_MIN_DAYS 3\nPASS_MIN_DAYS_OTHER 0' ]] || fail 'tab-delimited login defaults'
echo 'PASS configuration creation, duplicate handling and literal replacement'

# af715f3, b35251b and 839a066. Work only on our own temporary files.
(
	cd "$tmp"
	touch -- -dash $'line\nbreak' untouched
	chmod 600 -- -dash $'line\nbreak' untouched
	ln -s untouched link
	perm-fix -m 640 -- -dash < <(printf 'untouched\0') >/dev/null
	printf '%s\0' link '' $'line\nbreak' | perm-fix -m 644 >/dev/null 2>&1
	[[ $(stat -c %a -- -dash) == 640 && $(stat -c %a untouched) == 600 ]] || fail 'argument or symlink handling'
	[[ $(stat -c %a $'line\nbreak') == 644 ]] || fail 'NUL input'
	perm-fix -s -m 600 </dev/null
	for path in missing link; do
		if perm-fix -s -m 640 "$path" 2>/dev/null; then fail "rejected path treated as empty input"; fi
	done
	if perm-fix -m 999 untouched 2>/dev/null; then fail 'invalid mode'; fi
	if perm-fix -m 644 -z untouched 2>/dev/null; then fail "unknown flag accepted"; fi
	[[ $(stat -c %a untouched) == 600 ]] || fail "invalid arguments changed file mode"
)
echo 'PASS permission arguments, NUL input, symlink refusal and mode validation'

# 169a837 and 18b0bd1. Never turn ambiguous ownership into a removal candidate.
dpkg() {
	case "$3" in
	/bin/one) echo 'one:amd64: /bin/one' ;;
	/two) echo 'first, second: /two' ;;
	/multiple) printf 'a: /multiple\nb: /multiple\n' ;;
	*) return 1 ;;
	esac
}
if pkg_backend=apt-get ufpm query-owner /usr/bin/one /two /multiple /missing /bin/one >"$tmp/owners"; then
	fail 'ambiguous packages treated as known'
fi
printf '%s\0' one '' '' '' one >"$tmp/expected"
cmp "$tmp/expected" "$tmp/owners" || fail 'wrong package or missing placeholder'
for backend in dnf yum pacman pkg; do
	rpm() { echo rpm-owner; }
	pacman() { echo pacman-owner; }
	pkg() { echo pkg-owner; }
	pkg_backend="$backend" ufpm query-owner /known >"$tmp/owners"
	expected="$backend"
	[[ $backend != dnf && $backend != yum ]] || expected=rpm
	printf '%s\0' "$expected-owner" >"$tmp/expected"
	cmp "$tmp/expected" "$tmp/owners" || fail "$backend query"
done
echo 'PASS package ownership and unambiguous removal candidates'

# c203f66. An ambiguous filename triggers a second query. The following
# record must not inherit the previous path, even if it contains a newline.
(
	cd "$tmp"
	touch tool 'tool cap_a=ep' next $'next\nfile'
	getcap() { printf '%s\n' 'tool cap_b=ep'; }
	printf '%s\n' 'tool cap_a=ep' $'next\nfile cap_c=ep' | getcap-parse >actual
	printf '%s\0' tool cap_b=ep $'next\nfile' cap_c=ep >expected
	cmp expected actual || fail 'capability records merged'
)
printf '%s = cap_a+ep\n' "$tmp/tool" "$tmp/untouched" | getcap-parse >"$tmp/caps"
printf '%s\0' "$tmp/tool" cap_a+ep "$tmp/untouched" cap_a+ep >"$tmp/expected"
cmp "$tmp/expected" "$tmp/caps" || fail 'legacy capability output'
echo 'PASS capability buffer reset and newline paths'

# dcb9339. Advisory lint findings must not hide a syntax error.
mkdir "$tmp/bin"
printf '#!/bin/sh\necho sample.sh\n' >"$tmp/bin/git"
printf '#!/bin/sh\nexit 1\n' >"$tmp/bin/shellcheck"
chmod 700 "$tmp/bin/"*
hook="$PWD/hooks/lint.sh"
(
	cd "$tmp"
	PATH="$tmp/bin:$PATH"
	echo 'true' >sample.sh
	bash "$hook" >/dev/null 2>&1 || fail 'advisory alone failed non-strict lint'
	echo 'if then' >sample.sh
	if bash "$hook" >/dev/null 2>&1; then fail 'advisory masked syntax error'; fi
)
echo 'PASS lint error precedence'

# 36aceae. On a menu restart these exported functions are inherited before
# main.sh locates its directory with dirname --.
bash -c '
	[[ $(dirname -- "/tmp/demo tree/main.sh") == "/tmp/demo tree" &&
		$(basename -- "/tmp/demo tree/main.sh" .sh) == main &&
		$(basename -- /tmp/-n) == -n && $(dirname -- /tmp///file) == /tmp ]]
' || fail 'exported path functions on restart'
echo 'PASS exported path helpers and option terminators'

# A previous top-level call must not change the prefix in a sourced file.
echo 'log e inside' >"$tmp/inner.sh"
bash -c 'source config.sh; source log.sh; log i outside; source "$1"' bash "$tmp/inner.sh" >"$tmp/out" 2>"$tmp/err"
grep -Fq 'inner.sh: inside' "$tmp/err" || fail 'stale caller name'
echo 'PASS caller attribution across sourced scripts'

# Use an isolated index. --staged must skip unstaged paths even with --fix.
(
	hook="$PWD/hooks/standardize-perms.sh"
	mkdir "$tmp/repo"
	cd "$tmp/repo"
	unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
	git init -q
	touch 'staged file' $'line\nbreak' unstaged
	chmod 600 'staged file' $'line\nbreak' unstaged
	git add -- 'staged file' $'line\nbreak'
	if bash "$hook" --staged --strict >/dev/null; then fail 'incorrect mode ignored'; fi
	bash "$hook" --staged --fix
	[[ $(stat -c %a 'staged file') == 700 && $(stat -c %a $'line\nbreak') == 700 &&
		$(stat -c %a unstaged) == 600 ]] || fail 'staged path handling'
)
echo 'PASS permission hook with staged and unusual filenames'
