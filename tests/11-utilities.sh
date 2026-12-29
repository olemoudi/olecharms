#!/bin/bash
# The commands in bin/ and their links in ~/.local/bin, trash, running and
# murder, tryna, timer, jsonformat, url, line, scratch, ctlogs, canreach, thog, lingo; tempe and wt; zoxide,
# fzf's file lists and mise in the loader; installing mise and tldr's pages.
. "$(dirname "$0")/lib/sandbox.sh" || exit 1
H=$SB/home R=$SB/repo B=$SB/repo/bin L=$SB/home/.local/bin
export HOME=$H XDG_CONFIG_HOME=$H/.config PATH="$SB/bin:$PATH" CRON_FILE=$SB/crontab.txt
export OLECHARMS_WIN_VIM_HOME=$SB/winhome GIT_CONFIG_NOSYSTEM=1
unset XDG_CURRENT_DESKTOP
# The local servers are asked directly, whatever proxy this machine uses
unset http_proxy https_proxy all_proxy no_proxy HTTP_PROXY HTTPS_PROXY ALL_PROXY NO_PROXY
bash -c "source '$R/lib.sh'; config_ensure >/dev/null; config_set windows_integration off; config_set daily_doctor off" >/dev/null 2>&1
grep -q '^windows_integration=off' "$H/.config/olecharms/config" || { echo "ABORT: could not disable Windows integration"; exit 1; }
pass=0 fail=0
ok()  { echo "  PASS $*"; pass=$((pass+1)); }
bad() { echo "  FAIL $*"; fail=$((fail+1)); }
chk() { local d="$1"; shift; if "$@"; then ok "$d"; else bad "$d"; fi; }
plain() { sed 's/\x1b\[[0-9;]*m//g' | tr -d '\r'; }
lib() { bash -c "source '$R/lib.sh'; detect_os; config_ensure >/dev/null 2>&1; $1" 2>&1 | plain; }
OC="bash $R/olecharms.sh"
git config --global user.name tester; git config --global user.email t@t
mkdir -p "$SB/sys" "$SB/fake"
cd "$SB" || exit 1

echo "== 1. commands linked into ~/.local/bin"
lib 'install_bin_links' >/dev/null
chk "trash linked"                          test "$(readlink "$L/trash")" = "$B/trash"
chk "ssk linked"                            test "$(readlink "$L/ssk")" = "$B/ssk"
rm -f "$L/url"; echo mine > "$L/url"
lib 'install_bin_links' >/dev/null
chk "a file of yours with that name is kept" grep -qx mine "$L/url"
printf '#!/bin/sh\necho system-timer\n' > "$SB/sys/timer"; chmod +x "$SB/sys/timer"; rm -f "$L/timer"
PATH="$SB/sys:$PATH" lib 'install_bin_links' >/dev/null
chk "another program's name is not shadowed" test ! -e "$L/timer"
printf '#!/bin/sh\necho fdfind "$@"\n' > "$SB/sys/fdfind"; chmod +x "$SB/sys/fdfind"
rm -f "$L/fd"   # a host with fd-find already got fd → its own /usr/bin/fdfind above
PATH="$SB/sys:$PATH" lib 'install_bin_links' >/dev/null
chk "fd linked to Debian's fdfind"          test "$(readlink "$L/fd")" = "$SB/sys/fdfind"
ln -s /nonexistent/olecharms-old/bin/ssk "$L/ssk2" 2>/dev/null
ln -s /nonexistent/nvm/bin/node "$L/node"
rm -f "$L/trash"; ln -s "$SB/old-checkout/bin/trash" "$L/trash"
lib 'install_bin_links' >/dev/null
chk "link from a vanished checkout redone"  test "$(readlink "$L/trash")" = "$B/trash"
chk "a broken link of yours is left alone"  test -L "$L/node"
rm -f "$SB/sys/fdfind"
lib 'install_bin_links' >/dev/null
chk "shim whose program went away removed"  test "$(readlink "$L/fd")" != "$SB/sys/fdfind"
rm -f "$L/url" "$L/node" "$L/ssk2"
lib 'install_bin_links' >/dev/null
out=$($OC help 2>&1 | plain)
chk "help lists the commands"               bash -c 'grep -q "^  trash  *move files" <<< "$1" && grep -q "^  ssk  " <<< "$1"' _ "$out"
out=$($OC doctor </dev/null 2>&1 | plain)
chk "doctor: commands section"              grep -q "In ~/.local/bin: .*trash" <<< "$out"

echo "== 2. trash"
T=$SB/work; mkdir -p "$T/dir/sub" "$T/other"; echo a > "$T/a.txt"; echo b > "$T/dir/sub/b.txt"; echo c > "$T/other/c.txt"
out=$("$L/trash" "$T/a.txt" "$T/dir" "$T/other/c.txt" 2>&1 | plain); rc=$?
chk "trash a file, a folder, one elsewhere (rc=$rc)" test ! -e "$T/a.txt" -a ! -e "$T/dir" -a ! -e "$T/other/c.txt"
Q=$H/.local/share/olecharms/quarantine
chk "into the quarantine (no desktop trash here)" grep -q "quarantine" <<< "$out"
chk "one batch per folder, never merged"    test "$(ls "$Q" | wc -l)" -eq 2
chk "folder kept whole"                     bash -c 'ls "$1"/*/dir/sub/b.txt >/dev/null 2>&1' _ "$Q"
chk "each batch knows where it came from"   bash -c 'cat "$1"/*/.origin | sort | tr "\n" " " | grep -qx "$2 $2/other "' _ "$Q" "$T"
out=$("$L/trash" --list 2>&1 | plain)
chk "--list shows the batches"              grep -q "2 items from" <<< "$out"
out=$(printf '\n' | script -qc "OLECHARMS_NO_FZF=1 $L/trash --restore" /dev/null 2>&1 | plain)
chk "--restore puts the newest batch back"  test -f "$T/other/c.txt"
ln -s "$T/other" "$T/link"
"$L/trash" "$T/link" >/dev/null 2>&1
chk "a symlink goes, not what it points to" test ! -L "$T/link" -a -f "$T/other/c.txt"
for v in "$H" "$R" / "$SB" . "$H/.." /etc/hostname /mnt/c /usr; do
    out=$("$L/trash" "$v" 2>&1); rc=$?
    chk "refused: $v (rc=$rc)"              bash -c '[ "$2" -ne 0 ] && grep -qE "refusing|no such" <<< "$1"' _ "$out" "$rc"
done
chk "home and checkout untouched"           test -d "$H/.config" -a -f "$R/olecharms.sh"
out=$("$L/trash" "$T/nope" 2>&1); rc=$?
chk "a missing file: error, rc 1"           test "$rc" -eq 1
chk "no args: usage, rc 1"                  bash -c '! "$1" >/dev/null 2>&1' _ "$L/trash"

echo "== 3. running and murder"
sleep 3001 & p1=$!
sleep 3001 & p2=$!
python3 -c 'import signal,time; signal.signal(signal.SIGTERM, signal.SIG_IGN); signal.signal(signal.SIGINT, signal.SIG_IGN); time.sleep(3002)' & p3=$!
sleep 0.5
out=$("$L/running" "sleep 3001")
chk "running lists both"                    bash -c 'grep -q "^ *$2 " <<< "$1" && grep -q "^ *$3 " <<< "$1"' _ "$out" "$p1" "$p2"
chk "running does not list itself"          bash -c '! grep -q "running sleep" <<< "$1"' _ "$out"
out=$("$L/murder" "sleep 3001" </dev/null 2>&1); rc=$?
chk "a text matching two: refused without -y (rc=$rc)" bash -c '[ "$1" -ne 0 ] && kill -0 "$2" && grep -q "matches 2 processes" <<< "$3"' _ "$rc" "$p1" "$out"
"$L/murder" "$p1" >/dev/null 2>&1; sleep 0.5
chk "murder PID (TERM)"                     bash -c '! kill -0 "$1" 2>/dev/null' _ "$p1"
"$L/murder" -y "sleep 3001" >/dev/null 2>&1; sleep 0.5
chk "murder -y text"                        bash -c '! kill -0 "$1" 2>/dev/null' _ "$p2"
out=$("$L/murder" "$p3" 2>&1)
chk "one that ignores TERM and INT gets KILL" grep -q "Stopped $p3 (KILL)" <<< "$out"
out=$("$L/murder" 1 2>&1); rc=$?
chk "PID 1 refused"                         test "$rc" -ne 0
kill -9 "$p1" "$p2" "$p3" 2>/dev/null

echo "== 4. tryna, timer, jsonformat, url, line, scratch"
rm -f "$SB/count"
"$L/tryna" -d 0 -n 5 sh -c 'n=$(cat "$1" 2>/dev/null || echo 0); n=$((n+1)); echo $n > "$1"; [ $n -ge 3 ]' _ "$SB/count" 2>/dev/null; rc=$?
chk "tryna: succeeds on the 3rd try"        test "$rc" -eq 0 -a "$(cat "$SB/count")" = 3
out=$("$L/tryna" -d 0 -n 2 false 2>&1); rc=$?
chk "tryna -n 2: gives up, rc 1"            bash -c '[ "$2" -eq 1 ] && grep -q "gave up after 2 tries" <<< "$1"' _ "$out" "$rc"
out=$(OLECHARMS_NOTIFY=none "$L/timer" 1s tea 2>&1); rc=$?
chk "timer 1s rings and says it"            bash -c '[ "$2" -eq 0 ] && grep -q $'"'"'\a'"'"'"tea" <<< "$1"' _ "$out" "$rc"
"$L/timer" 5x >/dev/null 2>&1; rc=$?
chk "timer: bad duration, rc 2"             test "$rc" -eq 2
chk "jsonformat"                            test "$(echo '{"a":1}' | "$L/jsonformat" | tr -d ' \n')" = '{"a":1}'
chk "jsonformat: invalid JSON fails"        bash -c '! echo "{bad" | "$1" >/dev/null 2>&1' _ "$L/jsonformat"
out=$("$L/url" 'https://u:secret@ex.com:8443/a%20b?q=%C3%B1&x=#top')
chk "url: parts, decoded query, no password shown" bash -c 'grep -q "^host *ex.com" <<< "$1" && grep -q "q = ñ" <<< "$1" && grep -q "^port *8443" <<< "$1" && ! grep -q secret <<< "$1"' _ "$out"
chk "line 2"                                test "$(printf 'a\nb\nc\n' | "$L/line" 2)" = b
chk "line -1"                               test "$(printf 'a\nb\nc\n' | "$L/line" -1)" = c
chk "line 0 refused"                        bash -c '! printf "a\n" | "$1" 0 2>/dev/null' _ "$L/line"
out=$(EDITOR=true VISUAL= "$L/scratch" md 2>&1)
chk "scratch: an untouched file is not kept" test -z "$out"
out=$(EDITOR="sh -c 'echo note > \"\$1\"' _" VISUAL= "$L/scratch" md 2>&1)
chk "scratch: a written one is"             bash -c 'f=${1#Kept in }; [ -f "$f" ] && [ "${f##*.}" = md ]' _ "$out"

for sh in zsh bash; do
  out=$(printf 'a\nx&y\nb c\\d' | "$sh" -c ". '$R/shell/each.sh'; each 'printf \"<%s>\" {} {}'" 2>&1)
  chk "$sh: each: &, spaces, a last line without newline" test "$out" = '<a><a><x&y><x&y><b c\d><b c\d>'
done
( cd "$SB" && EDITOR="touch -c" zsh -c ". '$R/shell/mksh.sh'; mksh new-script.sh" ) >/dev/null 2>&1; rc=$?
chk "mksh: an editor with arguments"        test "$rc" = 0 -a -x "$SB/new-script.sh"
out=$("$L/url" http://h:99999/ 2>&1)
chk "url: a bad port is said, no traceback" bash -c 'grep -q "^url: " <<< "$1" && ! grep -q Traceback <<< "$1"' _ "$out"
mkdir -p "$SB/clipfake" "$SB/cliptmp"
printf '#!/bin/sh\ncat > "%s"\n' "$SB/clip.out" > "$SB/clipfake/clip.exe"; chmod +x "$SB/clipfake/clip.exe"
printf 'ca\361a y m\341s' | PATH="$SB/clipfake:/usr/bin:/bin" OLECHARMS_CLIP_BACKEND=wsl TMPDIR=$SB/cliptmp "$B/olecharms-clip" copy
chk "copy on WSL: Latin-1 text whole"       test "$(iconv -f UTF-16LE -t UTF-8 "$SB/clip.out")" = "caña y más"
chk "...and no temporary file left"         test -z "$(ls "$SB/cliptmp")"
TMPDIR=$SB/cliptmp OLECHARMS_CLIP_FILE=$SB/clip.file "$B/olecharms-clip" copy < <(sleep 5) & cp=$!
sleep 0.5; kill -TERM "$cp" 2>/dev/null; pkill -TERM -P "$cp"; wait "$cp" 2>/dev/null
chk "copy stopped half way: no temporary file left" test -z "$(ls "$SB/cliptmp")"

for c in "$B"/*; do
  out=$(cd "$SB" && "$c" -h 2>&1 </dev/null); rc=$?
  chk "${c##*/} -h: examples, exit 0"       bash -c '[ "$1" = 0 ] && [ "$(grep -A1 "^Examples:" <<< "$2" | grep -c "^  [^ ]")" = 1 ] && ! grep -q "^set -\|^case " <<< "$2"' _ "$rc" "$out"
done
for c in canreach ctlogs jsonformat line lingo murder olecharms-clip thog timer trash tryna unquarantine url; do
  out=$(cd "$SB" && script -qec "timeout 5 $B/$c" /dev/null 2>&1 </dev/null); rc=$?
  chk "$c alone at a terminal: the help with examples" bash -c '[ "$1" != 0 ] && [ "$1" != 124 ] && grep -q "^Examples:" <<< "$2"' _ "$rc" "$(tr -d '\r' <<< "$out")"
done
for c in copy each mkcd mksh; do
  out=$(cd "$SB" && script -qec "timeout 5 zsh -c '. $R/shell/clipboard.sh; . $R/shell/each.sh; . $R/shell/mkcd.sh; . $R/shell/mksh.sh; $c'" /dev/null 2>&1 </dev/null | tr -d '\r')
  chk "$c alone at a terminal: the help with examples" grep -q "^Examples:" <<< "$out"
done
chk "jsonformat still reads a pipe"         test "$(echo '{"a":1}' | "$B/jsonformat" | tr -d ' \n')" = '{"a":1}'
for sh in zsh bash; do for c in copy each mkcd mksh serveit tempe wt; do
  out=$(cd "$SB" && "$sh" -c "for f in '$R'/shell/*.sh; do . \"\$f\"; done; $c -h" 2>&1 </dev/null); rc=$?
  chk "$sh: $c -h: examples, exit 0"        bash -c '[ "$1" = 0 ] && grep -q "^Examples:" <<< "$2"' _ "$rc" "$out"
done; done

# serveit: 127.0.0.2 reaches only what listens on every address
sv() { # shell, arguments: "local=<yes|no> other=<yes|no>"
  python3 -I - "$R/shell/serveit.sh" "$@" <<'PYT'
import os, signal, socket, subprocess, sys, time
s = socket.socket(); s.bind(("127.0.0.1", 0)); port = s.getsockname()[1]; s.close()
p = subprocess.Popen([sys.argv[2], "-c", '. "$0"; serveit "$@"', sys.argv[1], *sys.argv[3:], str(port)],
                     stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
def up(a):
    try: socket.create_connection((a, port), 1).close(); return "yes"
    except OSError: return "no"
for _ in range(100):
    if up("127.0.0.1") == "yes": break
    time.sleep(.1)
print("local=" + up("127.0.0.1"), "other=" + up("127.0.0.2"))
os.killpg(p.pid, signal.SIGTERM)
PYT
}
for sh in zsh bash; do
  chk "$sh: serveit: this machine only"      test "$(sv $sh)" = "local=yes other=no"
  chk "$sh: serveit --lan: every address"    test "$(sv $sh --lan)" = "local=yes other=yes"
done
SV=$SB/svbin; for c in python npx ruby php; do
  rm -rf "$SV"; mkdir -p "$SV"; printf '#!/bin/sh\necho "$@"\n' > "$SV/$c"; chmod +x "$SV/$c"; ln -s "$(command -v sh)" "$SV/sh"
  out=$(PATH=$SV /bin/bash -c '. "$0"; serveit 9000; serveit --lan 9000' "$R/shell/serveit.sh" 2>/dev/null)
  chk "serveit with $c: the address is given" bash -c 'grep -q "127\.0\.0\.1[ :].*9000\|127\.0\.0\.1:9000" <<< "$1" && [ "$(grep -c "0\.0\.0\.0" <<< "$1")" = 1 ]' _ "$out"
done
out=$(bash -c '. "$0"; serveit .' "$R/shell/serveit.sh" 2>&1); rc=$?
chk "serveit .: not a port, nothing served"  bash -c '[ "$1" = 2 ] && grep -q "not a port" <<< "$2"' _ "$rc" "$out"

out=$(bash "$R/olecharms.sh" vim 2>&1); names=$(bash -c '. "$1"; printf "%s\n" "${VIM_PLUGINS[@]%%|*}"' _ "$R/packages.conf")
chk "olecharms vim: every plugin, with notes" bash -c '[ -n "$2" ] && ! grep -q "(no notes)" <<< "$1" && for n in $2; do grep -q "$n.* [a-z]" <<< "$1" || exit 1; done' _ "$out" "$names"
chk "no notes about plugins that are gone"  test "$(sed -n 's/^== \([^:]*\):.*/\1/p' "$R/vimthings/plugins.txt" | sort)" = "$(sort <<< "$names")"
out=$(bash "$R/olecharms.sh" vim Vim-Surround 2>&1)
chk "olecharms vim <plugin>: only its keys" bash -c '[ "$(head -n 1 <<< "$1" | grep -c "surround.*: change")" = 1 ] && grep -q "ysiw" <<< "$1" && ! grep -q "NERDTree\|Gdiffsplit" <<< "$1"' _ "$out"
out=$(bash "$R/olecharms.sh" vim nothere 2>&1); rc=$?
chk "an unknown one: said, and it fails"    bash -c '[ "$1" != 0 ] && grep -q "No vim plugin called" <<< "$2"' _ "$rc" "$out"

echo "== 5. tempe and wt"
out=$(bash -c "source '$R/shell/tempe.sh'; tempe proj >/dev/null; pwd")
chk "tempe: a new folder in the temp dir"   bash -c '[ -d "$1" ] && case "$1" in "${TMPDIR:-/tmp}"/proj.*) ;; *) exit 1 ;; esac' _ "$out"
chk "tempe: a name with / refused"          bash -c "source '$R/shell/tempe.sh'; ! tempe a/b 2>/dev/null"
P=$SB/proj; mkdir -p "$P"; (cd "$P" && git init -q -b main && echo 1 > f && git add f && git commit -qm one)
wt() { bash -c "cd '$1' && source '$R/shell/wt.sh' && ${2}" 2>&1; }
out=$(wt "$P" 'wt feat/x >/dev/null 2>&1 && pwd && git branch --show-current')
chk "wt feat/x: worktree next to the repo, on its branch" test "$out" = "$P.worktrees/feat-x"$'\n'"feat/x"
out=$(wt "$P.worktrees/feat-x" 'wt root && pwd')
chk "wt root: back to the main checkout"    test "$out" = "$P"
echo dirty > "$P.worktrees/feat-x/new.txt"
out=$(wt "$P" 'wt rm feat/x'); rc=$?
chk "wt rm refuses with untracked work"     bash -c '[ -f "$1/new.txt" ] && grep -q "kept" <<< "$2"' _ "$P.worktrees/feat-x" "$out"
(cd "$P.worktrees/feat-x" && git add new.txt && git commit -qm wip)
out=$(wt "$P" 'wt rm feat/x')
chk "wt rm: removed, unmerged branch kept"  bash -c '[ ! -d "$1" ] && grep -q "Kept branch feat/x" <<< "$2" && git -C "$3" show-ref --verify --quiet refs/heads/feat/x' _ "$P.worktrees/feat-x" "$out" "$P"
out=$(wt "$P" 'wt t2 >/dev/null; cd .. && cd "'"$P"'" && wt rm t2')
chk "wt rm: a merged branch is deleted"     bash -c 'grep -q "Deleted branch t2" <<< "$1"' _ "$out"
out=$(wt "$P" 'wt "-x"'); rc=$?
chk "wt: invalid name refused"              test "$rc" -ne 0

echo "== 6. loader: zoxide, fzf's lists, mise"
printf '#!/bin/sh\ncase "$1" in init) echo "j() { echo zoxide-j \\"\\$@\\"; }" ;; import) echo "$@" >> "%s/zoxide-import.log" ;; esac\n' "$SB" > "$SB/fake/zoxide"
printf '#!/bin/sh\n[ "$1" = activate ] && echo "export MISE_ACTIVE_FOR=$2"\n' > "$SB/fake/mise"
printf '#!/bin/sh\necho fd\n' > "$SB/fake/fd"
printf '#!/bin/sh\necho bat\n' > "$SB/fake/bat"
chmod +x "$SB/fake"/*
lib 'config_set zsh_extras on; install_shell_commands' >/dev/null
zx() { (cd "$H" && HOME=$H ZDOTDIR=$H PATH="$SB/fake:$PATH" "$@" 2>&1) | plain; }
out=$(zx zsh -ic 'j docs' </dev/null)
chk "j comes from zoxide"                   grep -q "zoxide-j docs" <<< "$out"
out=$(zx zsh -ic 'echo "mise=$MISE_ACTIVE_FOR"' </dev/null)
chk "mise activated, even without a terminal" grep -q "mise=zsh" <<< "$out"
lib 'config_set mise off; install_shell_commands' >/dev/null
out=$(zx zsh -ic 'echo "mise=$MISE_ACTIVE_FOR"' </dev/null)
chk "mise off: not activated"               grep -qx "mise=" <<< "$out"
lib 'config_set mise on; install_shell_commands' >/dev/null
echo 'echo "D=$FZF_DEFAULT_COMMAND|A=$FZF_ALT_C_COMMAND|T=$FZF_CTRL_T_OPTS"' > "$SB/show-fzf.sh"
out=$(zx script -qc "zsh -ic 'source $SB/show-fzf.sh'" /dev/null </dev/null | grep '^D=')
chk "fzf lists with fd, previews with bat"  bash -c 'grep -q "^D=fd --type f --hidden --exclude .git|A=fd --type d" <<< "$1" && grep -q "T=--preview .bat --color" <<< "$1"' _ "$out"
out=$(FZF_DEFAULT_COMMAND="mine" zx script -qc "zsh -ic 'source $SB/show-fzf.sh'" /dev/null </dev/null | grep '^D=')
chk "your own FZF_DEFAULT_COMMAND is kept"  grep -q "^D=mine|" <<< "$out"
mkdir -p "$H/.local/share/autojump"; printf '10\t/somewhere\n' > "$H/.local/share/autojump/autojump.txt"
PATH="$SB/fake:$PATH" lib 'zoxide_import_autojump; zoxide_import_autojump' >/dev/null
chk "autojump's folders imported, once"     test "$(cat "$SB/zoxide-import.log")" = "import --from autojump --merge $H/.local/share/autojump/autojump.txt"

echo "== 7. installing mise (checksum checked) and tldr's pages"
REL=$SB/rel/v2026.1.1; mkdir -p "$REL"
arch=x64; case "$(uname -m)" in aarch64|arm64) arch=arm64 ;; esac
printf '#!/bin/sh\necho "2026.1.1 linux-%s"\n' "$arch" > "$REL/mise-v2026.1.1-linux-$arch"
( cd "$REL" && sha256sum "mise-v2026.1.1-linux-$arch" | sed 's/  /  .\//' > SHASUMS256.txt )
export OLECHARMS_MISE_TAG=v2026.1.1 OLECHARMS_MISE_BASE="file://$SB/rel"
out=$(lib 'install_mise')
chk "mise installed into ~/.local/bin"      bash -c '[ -x "$1/mise" ] && "$1/mise" --version | grep -q 2026.1.1' _ "$L"
chk "its version recorded"                  test "$(cat "$H/.local/state/olecharms/mise-version")" = v2026.1.1
rm -rf "$SB/rel"
out=$(lib 'install_mise')
chk "same release: nothing downloaded"      test -z "$out"
mkdir -p "$SB/rel/v2026.2.0"
printf '#!/bin/sh\necho evil\n' > "$SB/rel/v2026.2.0/mise-v2026.2.0-linux-$arch"
echo "0000000000000000000000000000000000000000000000000000000000000000  ./mise-v2026.2.0-linux-$arch" > "$SB/rel/v2026.2.0/SHASUMS256.txt"
out=$(OLECHARMS_MISE_TAG=v2026.2.0 lib 'install_mise')
chk "a wrong checksum: refused, old mise kept" bash -c 'grep -q "does not match" <<< "$1" && "$2/mise" --version | grep -q 2026.1.1' _ "$out" "$L"
rm -f "$L/mise" "$H/.local/state/olecharms/mise-version"
printf '#!/bin/sh\necho other\n' > "$SB/sys/mise"; chmod +x "$SB/sys/mise"
out=$(PATH="$SB/sys:$PATH" OLECHARMS_MISE_TAG=v2026.2.0 lib 'install_mise')
chk "a mise installed another way: left alone" bash -c '[ ! -e "$1/mise" ] && [ -z "$2" ]' _ "$L" "$out"
rm -f "$SB/sys/mise"
unset OLECHARMS_MISE_TAG OLECHARMS_MISE_BASE
printf '#!/bin/sh\ncase "$1" in --version) echo "tealdeer 1.6.1" ;; --update) echo updated >> "%s/tldr.log" ;; esac\n' "$SB" > "$SB/fake/tldr"; chmod +x "$SB/fake/tldr"
PATH="$SB/fake:$PATH" lib 'tldr_cache_update' >/dev/null
chk "tldr (tealdeer) pages downloaded"      grep -qx updated "$SB/tldr.log"

echo "== 8. ctlogs (against a local stand-in for api.ctlogs.dev)"
cat > "$SB/ctlogs-api.py" <<'EOF'
import json, sys
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.parse import urlsplit, parse_qs
PAGES = {None: (["example.com", "jira.example.com", "web.example.com"], "c+2/="),
         "c+2/=": (["*.jira.example.com", "JIRA.pre.example.com", "wiki.example.com"], "")}
class H(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def send(self, code, body):
        b = json.dumps(body).encode()
        self.send_response(code); self.send_header("Content-Type", "application/json")
        if code == 429: self.send_header("Retry-After", "42")
        self.end_headers(); self.wfile.write(b)
    def do_GET(self):
        u = urlsplit(self.path); q = parse_qs(u.query)
        auth = self.headers.get("Authorization")
        with open(sys.argv[2], "a") as f: f.write(self.path + " " + ("key" if auth else "anon") + "\n")
        if auth and auth not in ("Bearer goodkey12345", "Bearer spentkey12345"):
            return self.send(401, {"error": "invalid api key"})
        if auth == "Bearer spentkey12345": return self.send(429, {"error": "monthly quota reached"})
        if u.path == "/v1/usage":
            if not auth: return self.send(401, {"error": "usage needs a key"})
            return self.send(200, {"plan": "free", "monthly_limit": 10000, "used": 3, "remaining": 9997,
                                   "resets_at": "2027-01-01T00:00:00Z", "hourly_limit": 100, "hourly_used": 3})
        if u.path == "/v1/hosts/busy.es": return self.send(429, {"error": "hourly limit"})
        if u.path == "/v1/hosts/flaky.es":
            if q.get("after"): return self.send(502, {"error": "bad gateway"})
            return self.send(200, {"hosts": [{"host": "a.flaky.es", "certs": 1}], "has_next": True, "next_cursor": "p2"})
        if u.path == "/v1/hosts/loop.es":
            return self.send(200, {"hosts": [{"host": "a.loop.es", "certs": 1}], "has_next": True, "next_cursor": "same"})
        if u.path != "/v1/hosts/example.com": return self.send(200, {"hosts": [], "has_next": False, "next_cursor": ""})
        after = q.get("after", [None])[0]
        if after and not auth: return self.send(403, {"error": "paging needs a key"})
        hosts, nxt = PAGES[after]
        self.send(200, {"hosts": [{"host": h, "certs": 2, "first_seen": "2026-01-01T00:00:00Z",
                                   "last_seen": "2026-11-01T00:00:00Z"} for h in hosts],
                        "has_next": bool(nxt), "next_cursor": nxt})
srv = HTTPServer(("127.0.0.1", 0), H)
open(sys.argv[1], "w").write(str(srv.server_address[1]))
srv.serve_forever()
EOF
python3 -I "$SB/ctlogs-api.py" "$SB/ctlogs.port" "$SB/ctlogs.log" & api_pid=$!
for _ in 1 2 3 4 5 6 7 8 9 10; do [ -s "$SB/ctlogs.port" ] && break; sleep 0.2; done
export CTLOGS_API="http://127.0.0.1:$(cat "$SB/ctlogs.port")"
K=$H/.config/ctlogs/api-key C=$H/.cache/ctlogs/recent/example.com.tsv
reqs() { wc -l < "$SB/ctlogs.log" | tr -d ' '; }
out=$("$L/ctlogs" --no-save 'jira.*example\.com' </dev/null 2>&1)
chk "no key: dashboard, then anonymous, page 1 only" bash -c 'grep -q "account.ctlogs.dev/dashboard" <<< "$1" && grep -qx jira.example.com <<< "$1" && ! grep -q JIRA.pre <<< "$1" && grep -q "first page" <<< "$1"' _ "$out"
chk "--no-save: nothing cached"             test ! -e "$H/.cache/ctlogs"
out=$(echo badkey12345 | "$L/ctlogs" --key 2>&1)
chk "a refused key is not saved"            bash -c '[ ! -e "$1" ] && grep -q "refused" <<< "$2"' _ "$K" "$out"
echo goodkey12345 | "$L/ctlogs" --key >/dev/null 2>&1
chk "a good key saved, mode 600"            bash -c 'grep -qx goodkey12345 "$1" && [ "$(stat -c %a "$1" 2>/dev/null || stat -f %Lp "$1")" = 600 ]' _ "$K"
out=$(cd "$H" && { sleep 1; printf '\033[200~goodkey12345\033[201~\n'; } | script -qc "$L/ctlogs --key" /dev/null 2>&1 | tr -d '\r')
chk "a pasted key echoed masked, bracketed paste dropped" bash -c 'grep -q "good\*\*\*\*2345 (12 characters)" <<< "$1" && ! grep -q goodkey12345 <<< "$1" && grep -q "key saved" <<< "$1"' _ "$out"
out=$(echo 'abc:def!ghij' | "$L/ctlogs" --key 2>&1)
chk "a malformed key: masked, and why"      bash -c 'grep -q "abc:\*\*\*\*ghij" <<< "$1" && grep -q "does not: .*!" <<< "$1" && grep -q "does not: .*:" <<< "$1"' _ "$out"
out=$(head -c 300 /dev/zero | tr '\0' a | "$L/ctlogs" --key 2>&1)
chk "a 300-character key is a key (macOS: regex bounds stop at 255)" bash -c 'grep -q refused <<< "$1" && ! grep -q "does not look like" <<< "$1"' _ "$out"
echo goodkey12345 | "$L/ctlogs" --key >/dev/null 2>&1
out=$("$L/ctlogs" 'jira.*example\.com' 2>/dev/null)
chk "regex over every page, case ignored"   test "$out" = $'jira.example.com\n*.jira.example.com\nJIRA.pre.example.com'
chk "the cursor URL-encoded"                grep -qi 'after=c%2B2%2F%3D' "$SB/ctlogs.log"
chk "the key never in the URL"              bash -c '! grep -q goodkey "$1"' _ "$SB/ctlogs.log"
chk "cached: the whole list, complete"      bash -c 'grep -q "complete=yes" "$1" && grep -q "^wiki.example.com	" "$1" && [ "$(grep -vc "^#" "$1")" = 6 ]' _ "$C"
chk "the cache folder is private"           test "$(stat -c %a "$H/.cache/ctlogs" 2>/dev/null || stat -f %Lp "$H/.cache/ctlogs")" = 700
n0=$(reqs); out=$("$L/ctlogs" '^jira\.example\.com' </dev/null 2>&1)
chk "fresh cache, no terminal: used, no request" bash -c 'grep -qx jira.example.com <<< "$1" && grep -q "using the cache" <<< "$1" && [ "$2" = "$(wc -l < "$3" | tr -d " ")" ]' _ "$out" "$n0" "$SB/ctlogs.log"
out=$(CTLOGS_API=http://127.0.0.1:9 "$L/ctlogs" -c 'wiki' 2>/dev/null)
chk "-c: every cached domain, offline"      test "$out" = wiki.example.com
out=$("$L/ctlogs" -c -d nope.es 'x' 2>&1)
chk "-c -d: a domain not cached"            grep -q "not in the cache" <<< "$out"
out=$("$L/ctlogs" -c -d jira.example.com '.' 2>/dev/null)
chk "-c -d sub: the parent's cache, only names under it" test "$out" = $'jira.example.com\n*.jira.example.com'
n0=$(reqs); out=$(cd "$H" && printf 'y\n' | script -qc "$L/ctlogs -d example.com web" /dev/null 2>&1 | tr -d '\r')
chk "fresh cache, a terminal: asks; yes = the cache" bash -c 'grep -q "Use the cache" <<< "$1" && grep -qx web.example.com <<< "$1" && [ "$2" = "$(wc -l < "$3" | tr -d " ")" ]' _ "$out" "$n0" "$SB/ctlogs.log"
n0=$(reqs); (cd "$H" && printf 'n\n' | script -qc "$L/ctlogs -d example.com web" /dev/null >/dev/null 2>&1)
chk "no = ask the API, spending credits"     test "$(reqs)" -gt "$n0"
out=$("$L/ctlogs" --cached 2>&1)
chk "--cached lists the domains"            grep -q "^example.com  *recent  *6 hostnames" <<< "$out"
out=$("$L/ctlogs" -f -n 1 -l '^w' -d example.com 2>&1)
chk "-f asks the API; -n 1 stops; -l columns" bash -c 'grep -q "^web.example.com	2	2026-01-01" <<< "$1" && grep -q "there are more" <<< "$1" && ! grep -q wiki <<< "$1"' _ "$out"
chk "a partial list merged into the cache"  bash -c 'grep -q "complete=no" "$1" && grep -q "^wiki.example.com	" "$1"' _ "$C"
sed -i.bak '1s/fetched=[0-9]*/fetched=1000/' "$C"
n0=$(reqs); "$L/ctlogs" 'jira.*example\.com' </dev/null >/dev/null 2>&1
chk "an old cache: the API again"           test "$(reqs)" -gt "$n0"
"$L/ctlogs" -f 'nomatch\.example\.com' >/dev/null 2>&1; rc=$?
chk "nothing found: exit 1, like grep"      test "$rc" = 1
"$L/ctlogs" -d other.es 'x' >/dev/null 2>&1
chk "nothing found: not cached"             test ! -e "$H/.cache/ctlogs/recent/other.es.tsv"
out=$("$L/ctlogs" -d busy.es '^x' 2>&1)
chk "rate limit, with and without key: when to retry" grep -q "try again in 42s" <<< "$out"
out=$(CTLOGS_API_KEY=spentkey12345 "$L/ctlogs" -f 'jira.*example\.com' 2>&1)
chk "no credits left: anonymous, page 1"    bash -c 'grep -q "no credits left" <<< "$1" && grep -qx jira.example.com <<< "$1" && ! grep -q JIRA.pre <<< "$1"' _ "$out"
out=$("$L/ctlogs" --usage 2>&1)
chk "--usage: credits left"                 grep -q "9997 left of 10000" <<< "$out"
out=$("$L/ctlogs" -f -d flaky.es '.' 2>&1); rc=$?
chk "a page failing after page 1: what came is kept, cached partial, exit 3" bash -c '[ "$2" = 3 ] && grep -qx a.flaky.es <<< "$1" && grep -q "page 2 failed (HTTP 502: bad gateway)" <<< "$1" && grep -q "complete=no" "$3"' _ "$out" "$rc" "$H/.cache/ctlogs/recent/flaky.es.tsv"
n0=$(reqs); out=$("$L/ctlogs" -f -n 0 -d loop.es '.' 2>&1)
chk "a cursor that does not move: stops (-n 0 spends no more)" bash -c 'grep -q "same cursor again" <<< "$1" && [ $(( $(wc -l < "$3" | tr -d " ") - $2 )) -le 2 ]' _ "$out" "$n0" "$SB/ctlogs.log"
printf 'verbose\nfail\n' > "$H/.curlrc"
out=$("$L/ctlogs" -f -d example.com '^web' 2>&1)
chk "~/.curlrc ignored: no key printed, a page still read" bash -c '! grep -q goodkey12345 <<< "$1" && grep -qx web.example.com <<< "$1"' _ "$out"
rm -f "$H/.curlrc"
printf 'a.broken.es\t1\t\t\n' > "$H/.cache/ctlogs/recent/broken.es.tsv"
out=$("$L/ctlogs" --cached 2>&1; "$L/ctlogs" -d broken.es 'a' </dev/null 2>&1)
chk "a cache without its header: no arithmetic error" bash -c '! grep -qi "syntax error" <<< "$1" && grep -q "^broken.es" <<< "$1"' _ "$out"
out=$(for i in 1 2 3 4 5 6 7 8; do "$L/ctlogs" -f -d example.com '^web' >/dev/null 2>"$SB/race.$i" & done; wait; cat "$SB"/race.*)
chk "runs at the same time: each its own temporary file" bash -c '! grep -q "could not write" <<< "$1" && grep -q "complete=yes" "$2" && [ "$(grep -vc "^#" "$2")" = 6 ]' _ "$out" "$C"
out=$("$L/ctlogs" 'jira.*' 2>&1)
chk "no domain in the regex: asks for -d"   grep -q "name it with -d" <<< "$out"
out=$("$L/ctlogs" '^web\.' '^(?P<w>wiki)\.' example.com </dev/null 2>/dev/null)
chk "several regexes, then the domain: any matches" test "$out" = "web.example.com
wiki.example.com"
chk "the same with -d"                      test "$("$L/ctlogs" -d example.com '^web\.' '^wiki\.' </dev/null 2>/dev/null)" = "$out"
chk "-c, several regexes, every cached domain" test "$("$L/ctlogs" -c '^web\.' '^wiki\.' 2>/dev/null)" = "$out"
chk "-c, regexes and the domain"            test "$("$L/ctlogs" -c '^web\.' '^wiki\.' example.com 2>/dev/null)" = "$out"
chk "no regex, the domain alone: all"       test "$("$L/ctlogs" example.com </dev/null 2>/dev/null | wc -l | tr -d ' ')" = 6
chk "no regex, -d: all"                     test "$("$L/ctlogs" -d example.com </dev/null 2>/dev/null | wc -l | tr -d ' ')" = 6
n0=$(reqs); out=$("$L/ctlogs" -f 'web' 'wi(ki' example.com 2>&1; "$L/ctlogs" -f '[[:alpha:]]' example.com 2>&1; "$L/ctlogs" -f web 'wiki.*' 2>&1)
chk "a bad regex, or no domain at the end: an error, no request" bash -c 'grep -q "not a valid regex (Python re): wi(ki" <<< "$1" && grep -qF "(Python re): [[:alpha:]]" <<< "$1" && grep -q "last argument is not a domain" <<< "$1" && [ "$2" = "$(wc -l < "$3" | tr -d " ")" ]' _ "$out" "$n0" "$SB/ctlogs.log"
echo badkey12345 > "$K"
out=$("$L/ctlogs" -f 'jira.*example\.com' 2>&1)
chk "a revoked key: get a new one, anonymous meanwhile" bash -c 'grep -q "account.ctlogs.dev/dashboard" <<< "$1" && grep -q "ctlogs --key" <<< "$1" && grep -qx jira.example.com <<< "$1"' _ "$out"
kill "$api_pid" 2>/dev/null; unset CTLOGS_API

echo "== 9. canreach (local servers, .invalid names, a ctlogs cache)"
cat > "$SB/canreach-srv.py" <<'EOF'
import os, socket, ssl, sys, threading, time
from socketserver import ThreadingMixIn
from http.server import BaseHTTPRequestHandler, HTTPServer
class TS(ThreadingMixIn, HTTPServer): daemon_threads = True
class H(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def send(self, code, body=b"", **hdr):
        self.send_response(code)
        for k, v in hdr.items(): self.send_header(k.replace("_", "-"), v)
        self.send_header("Content-Length", str(len(body))); self.end_headers(); self.wfile.write(body)
    def do_GET(self):
        k = self.server.kind
        open(sys.argv[1] + ".hits", "a").write(k + "\n")
        try: self.do_kind(k)
        except (BrokenPipeError, ConnectionResetError): pass
    def do_kind(self, k):
        if k == "auth": self.send(401, b"no", WWW_Authenticate='Basic realm="intranet"')
        elif k == "away": self.send(302, Location="https://elsewhere.example.net/start")
        elif k == "login":
            if self.path == "/": self.send(302, Location="/login")
            else: self.send(200, b"<title>Sign in</title><svg><title>icon</title></svg>", Content_Type="text/html")
        elif k == "empty": self.send(200, b"")
        elif k == "tls": self.send(200, b"<title>Secure</title>", Content_Type="text/html")
        elif k == "hangup": self.connection.shutdown(socket.SHUT_RDWR)
        elif k == "slow": time.sleep(30)
        elif k == "big": self.send(200, b"<title>Huge</title>" + b"x" * (2 * 1024 * 1024), Content_Type="text/html")
    def do_CONNECT(self):
        self.send(503, b"<title>ERROR: The requested URL could not be retrieved</title>")
ports = {}
for kind in ["auth", "away", "login", "empty", "tls", "hangup", "slow", "big", "proxy"]:
    s = TS(("127.0.0.1", 0), H); s.kind = kind
    if kind == "tls":
        ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); ctx.load_cert_chain(sys.argv[2], sys.argv[3])
        s.socket = ctx.wrap_socket(s.socket, server_side=True)
    ports[kind] = s.server_address[1]
    threading.Thread(target=s.serve_forever, daemon=True).start()
open(sys.argv[1] + ".tmp", "w").write(" ".join(f"P_{k}={v}" for k, v in ports.items()))
os.rename(sys.argv[1] + ".tmp", sys.argv[1])
threading.Event().wait()
EOF
openssl req -x509 -newkey rsa:2048 -nodes -keyout "$SB/cr-key.pem" -out "$SB/cr-cert.pem" -days 2 -subj /CN=test 2>/dev/null
python3 -I "$SB/canreach-srv.py" "$SB/cr.ports" "$SB/cr-cert.pem" "$SB/cr-key.pem" & srv_pid=$!
for _ in 1 2 3 4 5 6 7 8 9 10; do [ -s "$SB/cr.ports" ] && break; sleep 0.2; done
eval "$(cat "$SB/cr.ports")"
chk "canreach linked"                       test "$(readlink "$L/canreach")" = "$B/canreach"
ip=127.0.0.1
out=$("$L/canreach" --all --private -t 2 -f tsv "$ip:$P_auth,$ip:$P_away,$ip:$P_login" "$ip:$P_empty" "$ip:$P_tls,$ip:$P_hangup,$ip:1" 2>"$SB/cr.err" </dev/null)
row_of() { grep "^$ip	[^	]*	$1	" <<< "$out"; }
chk "401: HTTP_401 with the auth scheme"    bash -c 'grep -q "	HTTP_401	.*auth Basic realm=\"intranet\"" <<< "$1"' _ "$(row_of "$P_auth")"
chk "plain HTTP on a TLS port: retried as http" bash -c 'grep -q "plain HTTP on" <<< "$1"' _ "$(row_of "$P_auth")"
chk "another hostname: REDIRECT, and where" bash -c 'grep -q "	REDIRECT	302 → https://elsewhere.example.net/start" <<< "$1"' _ "$(row_of "$P_away")"
chk "same host: followed; the first title"  bash -c 'grep -q "	OK	.*302 → /login; 200; \"Sign in\"" <<< "$1"' _ "$(row_of "$P_login")"
chk "an empty body: NO_CONTENT"             bash -c 'grep -q "	NO_CONTENT	.*empty body" <<< "$1"' _ "$(row_of "$P_empty")"
chk "a self-signed cert: noted, still read" bash -c 'grep -q "	OK	200; \"Secure\".*cert: self-signed" <<< "$1"' _ "$(row_of "$P_tls")"
chk "connected, nothing back: NO_CONTENT"   bash -c 'grep -q "	NO_CONTENT	.*empty reply" <<< "$1"' _ "$(row_of "$P_hangup")"
chk "refused: NO_CONNECT"                   bash -c 'grep -q "	NO_CONNECT	1 refused" <<< "$1"' _ "$(row_of 1)"
chk "the input's order kept"                test "$(cut -f3 <<< "$out" | tail -n +2 | tr '\n' ' ')" = "$P_auth $P_away $P_login $P_empty $P_tls $P_hangup 1 "
chk "a port scan suggested, not run"        grep -q "^NO_CONNECT: .*nmap .* 127.0.0.1$" "$SB/cr.err"
out=$("$L/canreach" --private -t 2 -f tsv "$ip:$P_auth,$ip:$P_hangup,$ip:1,nope.invalid" 2>"$SB/cr.err" </dev/null)
chk "by default only what connected: HTTP, or connected with nothing usable" bash -c '[ "$(cut -f4 <<< "$1" | tail -n +2 | tr "\n" " ")" = "HTTP_401 NO_CONTENT " ]' _ "$out"
chk "the counts cover all; how many not shown" bash -c 'grep -q "^4 checked: " "$1" && grep -q "^2 not shown, no connection .*--all shows them" "$1"' _ "$SB/cr.err"
out=$("$L/canreach" -t 2 nope.invalid 2>&1 </dev/null)
chk "nothing connected: no empty table"     bash -c '! grep -q "^HOST" <<< "$1" && grep -q "^1 not shown" <<< "$1"' _ "$out"
: > "$SB/cr.ports.hits"
out=$("$L/canreach" --private -t 2 -f tsv -p "$P_tls,$P_auth" "$ip" 2>/dev/null </dev/null)
chk "an answer on the first port: no request to the next" bash -c 'grep -q "	$2	OK	" <<< "$1" && ! grep -q auth "$3"' _ "$out" "$P_tls" "$SB/cr.ports.hits"
out=$("$L/canreach" --private -t 2 -f tsv -p "1,$P_hangup,$P_auth" "$ip" 2>/dev/null </dev/null)
chk "ports in order: the first that answers HTTP, what the others did" bash -c 'grep -q "	$3	HTTP_401	401; .*$2: connected, empty reply; 1 refused" <<< "$1"' _ "$out" "$P_hangup" "$P_auth"
out=$("$L/canreach" -a --private -t 2 -f tsv -p 1,2,3 "$ip" 2>/dev/null </dev/null)
chk "no port answers: grouped, no port column" bash -c 'grep -q "	-	NO_CONNECT	1, 2, 3 refused" <<< "$1"' _ "$out"
printf '# a comment\nhttps://User@Nope.Invalid./path\nbad host!\n10.1.2.3 , 10.1.2.3\nlocalhost\n' > "$SB/hosts.txt"
out=$("$L/canreach" -all -t 2 "$SB/hosts.txt" 2>"$SB/cr.err" </dev/null)
chk "a file: URLs cut to the host, duplicates once" bash -c 'grep -q "^nope.invalid  .*NO_DNS" <<< "$1" && [ "$(grep -c "^10.1.2.3 " <<< "$1")" = 1 ]' _ "$out"
chk "private addresses: PRIVATE_IP, not probed" bash -c 'grep -q "^10.1.2.3 .*PRIVATE_IP" <<< "$1" && grep -q "^localhost .*PRIVATE_IP" <<< "$1"' _ "$out"
chk "what is not a hostname: skipped, said" grep -q "skipped, not hostnames: .*host!" "$SB/cr.err"
chk "no terminal: no color, no question"    bash -c '! grep -q $'"'"'\033'"'"' <<< "$1" && ! grep -q "Save the table" "$2"' _ "$out" "$SB/cr.err"
out=$(echo "$ip:$P_auth" | "$L/canreach" --private -f csv 2>/dev/null)
chk "stdin; csv quotes what needs it"       grep -q '^127.0.0.1,127.0.0.1,[0-9]*,HTTP_401,"401; auth Basic realm=""intranet""; .*plain HTTP on [0-9]*"$' <<< "$out"
"$L/canreach" --private -o "$SB/cr.md" "$ip:$P_tls" >/dev/null 2>&1 </dev/null
chk "-o: saved, the format from the extension" bash -c 'head -n 2 "$1" | tail -n 1 | grep -q "^|---|" && grep -q "| OK |" "$1"' _ "$SB/cr.md"
out=$(cd "$SB" && { sleep 2; printf 'saved.tsv\n'; } | script -qc "$L/canreach --all -t 2 10.9.9.9" /dev/null 2>&1 | tr -d '\r')
chk "a terminal: asks, and saves"           bash -c 'grep -q "Save the table" <<< "$1" && grep -q "^10.9.9.9	10.9.9.9	-	PRIVATE_IP" "$2"' _ "$out" "$SB/saved.tsv"
(cd "$SB" && { sleep 2; printf 'excel\n'; } | CANREACH_CSV_SEP=';' script -qc "$L/canreach --all -t 2 10.9.9.9,$ip:$P_auth" /dev/null >/dev/null 2>&1)
chk "a name without extension: a CSV for Excel (BOM, CRLF, its separator)" bash -c 'head -c 3 "$1" | od -An -tx1 | grep -q "ef bb bf" && grep -q "^10.9.9.9;10.9.9.9;-;PRIVATE_IP;only private addresses: 10.9.9.9.$" "$1" && [ "$(grep -c $'"'"'\r$'"'"' "$1")" = 3 ]' _ "$SB/excel.csv"
CANREACH_CSV_SEP=, "$L/canreach" -n --private -o "$SB/c.csv" "$ip:$P_auth" >/dev/null 2>&1 </dev/null
chk "-o: separator from CANREACH_CSV_SEP; quoted where needed" grep -q '^127.0.0.1,127.0.0.1,[0-9]*,HTTP_401,"401; auth Basic realm=""intranet""; ' "$SB/c.csv"
mkdir -p "$H/.cache/ctlogs/recent"
printf '# fetched=%s pages=1 complete=yes\na.canreach.invalid\t1\t2026-01-01\t2026-01-02\n*.canreach.invalid\t1\t2026-01-01\t2026-01-02\nb.x.canreach.invalid\t1\t2026-01-01\t2026-01-02\nc.canreach.invalid\t1\t2026-01-01\t2026-01-02\n' "$(date +%s)" > "$H/.cache/ctlogs/recent/canreach.invalid.tsv"
out=$(PATH="$L:$PATH" "$L/canreach" -t 2 -w 1 -f tsv '*.canreach.invalid' 2>"$SB/cr.err" </dev/null)
chk "by default a wildcard none of whose names connect is not shown" bash -c '[ "$1" = "$(printf "HOST\tIP\tPORT\tRESULT\tDETAIL")" ] && grep -q "^1 not shown" "$2"' _ "$out" "$SB/cr.err"
out=$(PATH="$L:$PATH" "$L/canreach" --all -t 2 -w 1 -f tsv '*.canreach.invalid' 2>/dev/null </dev/null)
chk "a wildcard: names from the ctlogs cache, -w of them tested" bash -c 'grep -q "^\*.canreach.invalid	-	-	WILDCARD	2 names found (ctlogs cache: 2), testing 1; wildcard DNS: no" <<< "$1" && grep -q "^a.canreach.invalid	.*NO_DNS	for \*.canreach.invalid" <<< "$1" && ! grep -q "^c.canreach" <<< "$1"' _ "$out"
out=$(PATH="$L:$PATH" "$L/ctlogs" -c -l -d canreach.invalid '^a\.' 2>/dev/null | "$L/canreach" --all -t 2 -f tsv 2>/dev/null)
chk "ctlogs -l | canreach: the hostnames only, not the counts and dates" bash -c '[ "$(cut -f1,4 <<< "$1" | tail -n +2 | tr "\t\n" ": ")" = "a.canreach.invalid:NO_DNS " ]' _ "$out"
out=$(PATH="$L:$PATH" "$L/canreach" --all -t 2 -w 1 -f tsv '*.canreach.invalid,a.canreach.invalid' 2>/dev/null </dev/null)
chk "a wildcard's names in the list: not tested twice, others instead" bash -c 'grep -q "	WILDCARD	2 names found (ctlogs cache: 2), 1 in the list already, testing 1 other;" <<< "$1" && grep -q "^c.canreach.invalid	.*for \*.canreach.invalid" <<< "$1" && [ "$(grep -c "^a.canreach.invalid	" <<< "$1")" = 1 ]' _ "$out"
out=$(PATH="$L:$PATH" "$L/canreach" --all -t 2 -f tsv '*.canreach.invalid,a.canreach.invalid,c.canreach.invalid' 2>/dev/null </dev/null)
chk "all of them in the list: none tested under the wildcard" bash -c 'grep -q "all in the list already" <<< "$1" && [ "$(grep -c "canreach.invalid	" <<< "$1")" = 3 ]' _ "$out"
cp "$B/canreach" "$SB/cr-copy"; chmod -x "$SB/cr-copy"
out=$(cd "$SB" && bash cr-copy --all -f tsv nope.invalid 2>/dev/null </dev/null)
chk "run as 'bash canreach', no exec bit: its workers are this very script" grep -q "^nope.invalid	-	-	NO_DNS" <<< "$out"
"$L/canreach" --all --private -j 1 -t 1 -f tsv -p "$P_slow" "$ip,nope.invalid" > "$SB/cr.out" 2>/dev/null </dev/null & crp=$!
for _ in 1 2 3 4 5 6 7 8 9 10; do pgrep -f '^[^ ]*bash [^ ]*canreach --_one 1 ' >/dev/null && break; sleep 0.2; done
pkill -KILL -f '^[^ ]*bash [^ ]*canreach --_one 1 '
wait "$crp"; rc=$?
chk "a check that dies: an ERROR row, the others go on, exit 1" bash -c '[ "$2" = 1 ] && grep -q "^127.0.0.1	-	-	ERROR	not checked" "$1" && grep -q "^nope.invalid	-	-	NO_DNS" "$1"' _ "$SB/cr.out" "$rc"
mkdir -p "$SB/crtmp"
( set -m; TMPDIR=$SB/crtmp "$L/canreach" --all --private -t 5 -p "$P_slow" "$ip" >/dev/null 2>&1 </dev/null & pg=$!
  sleep 2; kill -INT -- "-$pg"; wait "$pg" )
sleep 1
chk "Ctrl-C: every worker and curl stopped, the temporary folder gone" bash -c '! pgrep -f "canreach --_on[e]" >/dev/null && ! pgrep -f "cur[l] .*:$1" >/dev/null && [ -z "$(ls "$2")" ]' _ "$P_slow" "$SB/crtmp"
printf '\357\273\277nope1.invalid\r\nnope2.invalid\r\n' > "$SB/bom.txt"
out=$("$L/canreach" --all -f tsv "$SB/bom.txt" 2>&1 </dev/null)
chk "a file that starts with a BOM: its first name kept" bash -c 'grep -q "^nope1.invalid	" <<< "$1" && ! grep -q skipped <<< "$1"' _ "$out"
out=$(PATH="$L:$PATH" "$L/canreach" --all -t 2 -w all -f tsv '*.canreach.invalid' 2>/dev/null </dev/null)
chk "-w all: every name found"              grep -q "	WILDCARD	2 names found (ctlogs cache: 2), testing 2;" <<< "$out"
if perl -MSocket=:addrinfo -e 1 2>/dev/null; then
    out=$(CANREACH_RESOLVER=perl "$L/canreach" --all -f tsv localhost 2>/dev/null </dev/null)
    chk "without getent (macOS): the system's resolver through perl" grep -q "^localhost	127.0.0.1	-	PRIVATE_IP" <<< "$out"
fi
printf 'location\nverbose\n' > "$H/.curlrc"
out=$("$L/canreach" --private -f tsv "$ip:$P_away" 2>/dev/null </dev/null)
rm -f "$H/.curlrc"
chk "~/.curlrc ignored: a redirect is not followed" grep -q "	REDIRECT	302 → https://elsewhere.example.net/start" <<< "$out"
out=$("$L/canreach" --private -f tsv "$ip:$P_big" 2>/dev/null </dev/null)
chk "a body over 1 MiB: OK, not empty"      grep -q "	OK	200, a body over 1 MiB" <<< "$out"
out=$(env -u no_proxy -u NO_PROXY https_proxy="http://127.0.0.1:$P_proxy" "$L/canreach" --all --private --proxy -f tsv -p 443 "$ip" 2>/dev/null </dev/null)
chk "--proxy: a refused CONNECT is no connection" grep -q "	NO_CONNECT	443 refused by the proxy (503)" <<< "$out"
"$L/canreach" --private -o "$SB/no-such-dir/x.csv" "$ip:$P_tls" >/dev/null 2>&1 </dev/null; rc=$?
chk "-o that cannot be written: exit 1"     test "$rc" = 1
kill "$srv_pid" 2>/dev/null

echo "== thog (a fake trufflehog: no download, made-up secrets)"
D=$SB/thog; mkdir -p "$D/a/sub dir" "$D/a/tests" "$D/run" "$D/fake"
GH=ghp_u8jzPde0IgxLd6GncfBAepfJBd0Kh8oOOL8d HEX=aabfe228f219e9cb0eb53f16947ccf25
{ echo one; echo two; printf 'x%.0s' {1..200}; printf ' token="%s" ' "$GH"; printf 'y%.0s' {1..200}; printf '\nfour\nfive\nsix\n'; } > "$D/a/sub dir/long.txt"
printf 'commit: %s\nbox_token = "%s"\nabcdefghijklmnop%s\n\033[31mred\n' "$HEX" "$HEX" "$HEX" > "$D/a/hex.txt"
printf 'postgres://user:password@db.corp/x\npostgres://app:j7FAc9QeWJKY40@db.corp/x\n' > "$D/a/db.txt"
cp "$D/a/db.txt" "$D/a/tests/db.txt"
cat > "$D/fake/trufflehog" <<'EOF'
#!/usr/bin/env python3
import json, os, sys, time
open(os.environ["SB"] + "/thog/args", "w").write("\n".join(sys.argv[1:] + ["proxy=" + os.environ["https_proxy"]]))
rules = [a.split("=", 1)[1] for a in sys.argv if a.startswith("--exclude-paths=")]
open(os.environ["SB"] + "/thog/rules", "w").write(open(rules[0]).read() if rules else "")
G, H = "ghp_u8jzPde0IgxLd6GncfBAepfJBd0Kh8oOOL8d", "aabfe228f219e9cb0eb53f16947ccf25"
def out(det, raw, f, line):
    print(json.dumps({"SourceMetadata": {"Data": {"Filesystem": {"file": f, "line": line}}}, "DetectorName": det, "Verified": False, "Raw": raw}), flush=True)
out("Github", G, "sub dir/long.txt", 1)          # wrong line on purpose
out("GitHubOauth2", G, "sub dir/long.txt", 3)    # the same one again
if os.environ.get("THOG_SLOW"): time.sleep(20)
for n in (1, 2, 3): out("Box", H if n != 3 else H, "hex.txt", n)
for f in ("db.txt", "tests/db.txt"):
    out("Postgres", "postgres://user:password@db.corp/x", f, 1)
    out("Postgres", "postgres://app:j7FAc9QeWJKY40@db.corp/x", f, 2)
if not os.environ.get("THOG_DIES"): print(json.dumps({"level": "info-0", "msg": "finished scanning"}), file=sys.stderr)
EOF
chmod +x "$D/fake/trufflehog"; export SB
th() { (cd "$D/run" && PATH="$D/fake:$PATH" "$B/thog" "$@" 2>&1; echo "rc=$?"); }
out=$(th ../a)
chk "file:line, with the line corrected"    grep -q '^\.\./a/sub dir/long.txt:3  Github' <<< "$out"
chk "two lines before and after"            bash -c 'grep -A6 "long.txt:3" <<< "$1" | tail -n +2 | cut -c1-9 | tr "\n" "/" | grep -q "^  1 | one/  2 | two/> 3 | \.\.\./  4 | fou/  5 | fiv/"' _ "$out"
chk "long lines cut at 120, the candidate in view" bash -c 'l=$(grep "^> 3 | " <<< "$1"); l=${l#> 3 | }; [ ${#l} -le 120 ] && [[ $l == ...*"$2"*... ]]' _ "$out" "$GH"
chk "one secret, two detectors: once"       test "$(grep -c 'long.txt:3' <<< "$out")" = 1
chk "a token by name stays; commit, longer text, placeholder and test out" bash -c 'grep -q "hex.txt:2  Box" <<< "$1" && grep -q "/a/db.txt:2 " <<< "$1" && ! grep -qE "hex.txt:[13]  |db.txt:1 |tests/db.txt" <<< "$1"' _ "$out"
chk "summary, and 1 when something is found" bash -c 'grep -q "^3 possible secrets" <<< "$1" && grep -q "^Left out as noise: " <<< "$1" && grep -q "^rc=1" <<< "$1"' _ "$out"
chk "results.jsonl here: trufflehog's fields and thog's" bash -c '[ "$(jq -r "[.DetectorName, .Verified, .thog.line] | join(\" \")" "$1" 2>/dev/null | head -n 1)" = "Github false 3" ] || ! command -v jq >/dev/null' _ "$D/run/results.jsonl"
chk "results.jsonl is private"              test "$(stat -c %a "$D/run/results.jsonl")" = 600
chk "trufflehog: no verification, no update, no way out" bash -c 'grep -qx -- --no-verification "$1" && grep -qx -- --no-update "$1" && grep -qx "proxy=http://127.0.0.1:9" "$1"' _ "$D/args"
chk "dependency folders skipped"            grep -q node_modules "$D/rules"
rm -f "$D/args"; out=$(th; th -a)
chk "no folder given, -a or not: the help, no scan" bash -c '[ "$(grep -c "^Examples:" <<< "$1")" = 2 ] && [ "$(grep -c "^rc=2" <<< "$1")" = 2 ] && [ ! -e "$2" ]' _ "$out" "$D/args"
out=$(th -a ../a)
chk "-a: everything, nothing skipped"       bash -c 'grep -q "tests/db.txt:1" <<< "$1" && ! grep -q node_modules "$2" && ! grep -q "Left out" <<< "$1"' _ "$out" "$D/rules"
chk "-a: control characters do not reach the terminal" bash -c '! grep -q "$(printf "\033")" <<< "$1"' _ "$out"
echo '{"mine": 1}' > "$D/run/results.jsonl"; out=$(th ../a)
chk "a results.jsonl of yours is not overwritten" bash -c 'grep -q "is not from thog" <<< "$1" && grep -q mine "$2"' _ "$out" "$D/run/results.jsonl"
rm -f "$D/run/results.jsonl"
out=$(THOG_DIES=1 th ../a)
chk "a scan that did not finish says so"    bash -c 'grep -q "did not finish" <<< "$1" && grep -q "^rc=2" <<< "$1"' _ "$out"
(cd "$D/run" && THOG_SLOW=1 PATH="$D/fake:$PATH" timeout -s INT 3 "$B/thog" ../a > "$D/slow" 2>&1)
chk "shown and saved while it scans; Ctrl-C keeps them" bash -c 'grep -q "long.txt:3" "$1" && grep -q "(interrupted)" "$1" && [ "$(wc -l < "$2")" = 1 ] && ! pgrep -f "$3/fake/trufflehog" >/dev/null' _ "$D/slow" "$D/run/results.jsonl" "$D"
out=$(cd "$D/run" && PATH=/usr/bin:/bin "$B/thog" ../a 2>&1)
chk "no trufflehog: how to install it"      grep -q "olecharms update" <<< "$out"

echo "== lingo (a local server)"
cat > "$SB/lingo-srv.py" <<'EOF'
import os, sys
from http.server import BaseHTTPRequestHandler, HTTPServer
PAGE = """<!doctype html><html><head><title>Titular &amp; portada</title><meta name=description content=metadato>
<style>.estilo{}</style><script>var guion = "<p>textoscript</p>";</script></head><body>
<!-- comentario --><nav><a href=/enlace>Inicio</a><a href=/x>Contacto</a></nav>
<p class=atributo>El <b>C</b>amión come PAN, camión 2026 covid19 don&rsquo;t super&shy;mercado
<p hidden>oculto<p>visible <span style="color:red; display: none">invisible</span>
<ul><li hidden>escondido<li>mostrado</ul><noscript>sinscript</noscript>
<svg><title>icono</title><path d="M0"/><text>grafico</text></svg>
<input type=hidden value=secreto><input placeholder=Buscar><input type=submit value=Enviar><img alt=alternativo>
<div>uno<br>dos</div></body></html>"""
class H(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_GET(self):
        code, ctype, body = {
            "/": (200, "text/html; charset=utf-8", PAGE.encode()),
            "/latin": (200, "text/html", "<meta charset=iso-8859-1><p>Español".encode("latin-1")),
            "/txt": (200, "text/plain", b"plain <words> here"),
            "/mix": (200, "text/plain", b"casa covid2 mp3player"),
            "/ua": (200, "text/plain", self.headers.get("User-Agent", "").encode()),
            "/js": (200, "text/html", b"<div id=root></div><script>render()</script>"),
            "/png": (200, "image/png", b"\x89PNG")}.get(self.path, (404, "text/html", b"<p>missing page"))
        self.send_response(code); self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body))); self.end_headers(); self.wfile.write(body)
s = HTTPServer(("127.0.0.1", 0), H)
open(sys.argv[1] + ".tmp", "w").write(str(s.server_address[1])); os.rename(sys.argv[1] + ".tmp", sys.argv[1])
s.serve_forever()
EOF
python3 -I "$SB/lingo-srv.py" "$SB/lingo.port" & srv_pid=$!
for _ in 1 2 3 4 5 6 7 8 9 10; do [ -s "$SB/lingo.port" ] && break; sleep 0.2; done
u=http://127.0.0.1:$(cat "$SB/lingo.port")
li() { env -u http_proxy -u HTTP_PROXY -u all_proxy -u ALL_PROXY "$L/lingo" "$@"; }
chk "lingo linked"                          test "$(readlink "$L/lingo")" = "$B/lingo"
chk "only readable words of 4 or more, once, in order" test "$(li "$u/" | tr '\n' ' ')" = "titular portada inicio contacto camión come covid19 covid don't supermercado visible mostrado grafico buscar enviar "
chk "-m: another length"                    bash -c 'grep -qx pan <<< "$1" && grep -qx uno <<< "$1"' _ "$(li -m 3 "$u/")"
chk "-c: counted, the most frequent first"  test "$(li -c "$u/" | head -n 1)" = "2	camión"
chk "the page's own charset"                test "$(li "$u/latin")" = español
chk "lingo and canreach say they are Chrome" bash -c 'grep -qx chrome <<< "$1" && ! grep -q lingo <<< "$1" && grep -q "^UA=\"Mozilla/5.0 (Windows NT 10.0; Win64; x64) .* Chrome/[0-9]*\.0\.0\.0 Safari/537.36\"$" "$2"' _ "$(li "$u/ua")" "$B/canreach"
chk "...the same one"                       test "$(python3 -Ic 'import re,sys; s=open(sys.argv[1]).read(); print("".join(re.findall(r"\"([^\"]*)\"", re.search(r"^UA = \((.*?\")\)$", s, re.S|re.M)[1])))' "$B/lingo")" = "$(sed -n 's/^UA="\(.*\)"$/\1/p' "$B/canreach")"
chk "plain text as it is"                   test "$(li "$u/txt" | tr '\n' ' ')" = "plain words here "
out=$(li "$u/js" 2>&1); rc=$?
chk "a page made by JavaScript: said, exit 1" bash -c '[ "$1" = 1 ] && grep -q JavaScript <<< "$2"' _ "$rc" "$out"
out=$(li "$u/nope" 2>&1); rc=$?
chk "404: an error, not the error page's words" bash -c '[ "$1" = 2 ] && grep -q "answered 404" <<< "$2" && ! grep -q missing <<< "$2"' _ "$rc" "$out"
li "$u/png" >/dev/null 2>&1; rc=$?
chk "an image is refused"                   test "$rc" = 2
printf '<p>antes<![if !IE]>medio<![endif]--><![foo]>fuera<![]]>final' > "$SB/odd.html"
chk "odd <![ markup does not stop it"       python3 -I -c '
import importlib.machinery, importlib.util, sys
sys.dont_write_bytecode = True
l = importlib.machinery.SourceFileLoader("lingo", sys.argv[1]); m = importlib.util.module_from_spec(importlib.util.spec_from_loader("lingo", l)); l.exec_module(m)
p = m.Readable(); p.feed(open(sys.argv[2]).read()); p.close()
sys.exit("".join(p.out).split() != ["antesmediofuerafinal"] and "".join(p.out))' "$B/lingo" "$SB/odd.html"
li "file:///etc/passwd" >/dev/null 2>&1; rc=$?
chk "file:// is refused"                    test "$rc" = 2
chk "-n: 1 to 9999"                         cmp -s <(li -n) <(seq 1 9999)
chk "-n FROM-TO: another range"             test "$(li -n 8-11 | tr '\n' ' ')" = "8 9 10 11 "
chk "-n 0008-0010: padded with zeros"       test "$(li -n 0008-0010 | tr '\n' ' ')" = "0008 0009 0010 "
chk "-n | head: no error"                   test "$(li -n 1-999999 2>&1 | head -n 1)" = 1
chk "-n FROM-TO URL: words, then numbers"   test "$(li -n 1-3 "$u/txt" | tr '\n' ' ')" = "plain words here 1 2 3 "
chk "URL -n: the same, 1 to 9999"           cmp -s <(li "$u/txt" -n) <(printf '%s\n' plain words here; seq 1 9999)
chk "-n URL: the URL is not taken for a range" cmp -s <(li -n "$u/txt") <(li "$u/txt" -n)
chk "-n with -m: only for the words"        test "$(li -m 5 -n 1-2 "$u/txt" | tr '\n' ' ')" = "plain words 1 2 "
chk "words with digits give their letters too" test "$(li "$u/mix" | tr '\n' ' ')" = "casa covid2 covid mp3player player "
chk "-a: each word, then with each number, none twice" test "$(li -a 1-2 "$u/mix" | tr '\n' ' ')" = "casa casa1 casa2 covid2 covid covid1 mp3player player player1 player2 "
chk "-a with -n: the numbers alone at the end" test "$(li -m 6 -a 08-09 -n 1-2 "$u/mix" | tr '\n' ' ')" = "covid2 mp3player player player08 player09 1 2 "
chk "-a URL: 1 to 9999"                     test "$(li -a "$u/txt" | wc -l)" -eq 30000
chk "-n 1, -n 2, -n 3: how many digits"     cmp -s <(li -n 1; li -n 2; li -n 3) <(seq 1 9; seq 1 99; seq 1 999)
chk "-a 1: one digit at the end of each word" test "$(li -a 1 "$u/txt" | sed -n '1p;2p;10p;11p' | tr '\n' ' ')" = "plain plain1 plain9 words "
printf '\xef\xbb\xbf%s/txt\r\n\n# %s/latin\n%s/mix\n%s/txt\n' "$u" "$u" "$u" "$u" > "$SB/urls.txt"
chk "-f: the pages of a file, one list, in its order" test "$(li -f "$SB/urls.txt" | tr '\n' ' ')" = "plain words here casa covid2 covid mp3player player "
chk "-f: a page listed twice counts once"   bash -c '! cut -f1 <<< "$1" | grep -qv "^1$"' _ "$(li -c -f "$SB/urls.txt")"
chk "-f - with -a and -n"                   test "$(echo "$u/txt" | li -f - -a 1-2 -n 1-2 | tr '\n' ' ')" = "plain plain1 plain2 words words1 words2 here here1 here2 1 2 "
out=$(printf '%s\n' "$u/nope" "$u/js" "$u/txt" | li -f - 2>"$SB/li.err"); rc=$?
chk "-f: a page that fails is said and skipped, exit 3" bash -c '[ "$1" = 3 ] && [ "$(wc -l <<< "$2")" = 3 ] && grep -q "404.*/nope" "$3" && grep -q "/js: no words" "$3"' _ "$rc" "$out" "$SB/li.err"
printf '%s\n' "$u/nope" "$u/png" | li -f - >/dev/null 2>&1; rc=$?
chk "-f: no page could be read, exit 2"     test "$rc" = 2
li -f /dev/null >/dev/null 2>&1; rc=$?
chk "-f: an empty file, exit 2"       test "$rc" = 2
printf 'sol\n#nota\nMadrid\r\nnode.js\nuno,dos;tres. cuatro/cinco\\\\seis|siete_ocho-nueve:(diez) 7 covid19\nsol\n' > "$SB/own.txt"
chk "-f without URLs: its words, cut at every symbol" test "$(li -f "$SB/own.txt" 2>/dev/null | tr '\n' ' ')" = "sol nota Madrid node js uno dos tres cuatro cinco seis siete ocho nueve diez covid19 covid "
chk "-f: a line that looks like a URL among words is said" grep -q "taken as words" <<< "$(li -f "$SB/own.txt" 2>&1 >/dev/null)"
chk "-f words with -m, -a and -n"           test "$(printf 'sol,mar' | li -f - -a 1-2 -n 1-3 | tr '\n' ' ')" = "sol sol1 sol2 mar mar1 mar2 1 2 3 "
chk "-f words: -m leaves out the short ones" test "$(printf 'sol\nplaya\n' | li -f - -m 4)" = playa
chk "-f words in Latin-1"                   test "$(printf 'ca\361a\n' | li -f -)" = caña
chk "-f: a link inside a text does not make it a list of pages" test "$(echo 'ver https://example.com hoy' | li -f - -u a | tr '\n' ' ')" = "ver https example com hoy "
chk "-f words after a page's"               test "$(echo sol | li "$u/txt" -f - | tr '\n' ' ')" = "plain words here sol "
chk "-f: hostnames without https:// are pages" test "$(echo "${u#http://}/txt" | li -f - 2>&1 | grep -c '^[0-9.:]*/txt$')" = 0
cat > "$SB/tty.py" <<'EOP'
# tty.py ANSWERS OUT COMMAND...: runs it on a terminal of its own, typing the answers; "-": with no terminal
import os, pty, signal, subprocess, sys
answers, out, cmd = sys.argv[1], sys.argv[2], sys.argv[3:]
if answers == "-":
    with open(out, "wb") as f:
        sys.exit(subprocess.run(cmd, stdin=subprocess.DEVNULL, stdout=f, start_new_session=True).returncode)
pid, fd = pty.fork()
if pid == 0:
    os.dup2(os.open(out, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), 1)
    os.execvp(cmd[0], cmd)
signal.alarm(20)
os.write(fd, "".join(a + "\n" for a in answers).encode())
try:
    while True:
        data = os.read(fd, 4096)
        if not data: break
        sys.stdout.buffer.write(data)
except OSError: pass
sys.exit(os.waitstatus_to_exitcode(os.waitpid(pid, 0)[1]))
EOP
at() { local a="$1"; shift; env -u http_proxy -u HTTP_PROXY -u all_proxy -u ALL_PROXY python3 -I "$SB/tty.py" "$a" "$SB/tty.out" "$L/lingo" "$@" > "$SB/tty.screen" 2>&1; }
got() { tr '\n' ' ' < "$SB/tty.out"; }
printf 'sol (%s/txt), luna\n%s/mix. fin\n' "$u" "$u" > "$SB/both.txt"
at ad -f "$SB/both.txt"
chk "a URL in a text: asked; a cuts it, d ignores it" test "$(got)" = "sol http txt luna fin "
chk "the question shows the URL, without what surrounds it" bash -c 'tr -d "\r" < "$1" | grep -q "(2 left): $2/txt$"' _ "$SB/tty.screen" "$u"
at bd -f "$SB/both.txt"
chk "b: cut and its page read, in its place" test "$(got)" = "sol http txt plain words here luna fin "
at cd -f "$SB/both.txt"
chk "c: only its page"                      test "$(got)" = "sol plain words here luna fin "
at g -f "$SB/both.txt"
chk "g: c for all, asked once"              bash -c '[ "$1" = "sol plain words here luna casa covid2 covid mp3player player fin " ] && [ "$(grep -c "URL in the text" "$2")" = 1 ]' _ "$(got)" "$SB/tty.screen"
at de -f "$SB/both.txt"
chk "d, then e: a for those left"           test "$(got)" = "sol luna http mix fin "
at xh -f "$SB/both.txt"
chk "another key asks again; h ignores all" test "$(got)" = "sol luna fin "
at f -f "$SB/both.txt"
chk "f: b for all"                          bash -c 'grep -qx mix "$1" && grep -qx casa "$1" && grep -qx plain "$1"' _ "$SB/tty.out"
at - -f "$SB/both.txt"
chk "no terminal: cut into words, and said" bash -c '[ "$1" = "sol http txt luna mix fin " ] && grep -q "no terminal" "$2"' _ "$(got)" "$SB/tty.screen"
at - -f "$SB/both.txt" -u c
chk "-u: answered beforehand"               test "$(got)" = "sol plain words here luna casa covid2 covid mp3player player fin "
at "" -f "$SB/urls.txt"
chk "nothing but URLs: not asked"           bash -c '[ "$1" = "plain words here casa covid2 covid mp3player player " ] && ! grep -q "URL in" "$2"' _ "$(got)" "$SB/tty.screen"
echo "sol $u/nope" | li -f - -u c > "$SB/li.out" 2>"$SB/li.err"; rc=$?
chk "its page fails: said, the rest listed, exit 3" bash -c '[ "$1" = 3 ] && [ "$(cat "$2")" = sol ] && grep -q 404 "$3"' _ "$rc" "$SB/li.out" "$SB/li.err"
chk "URLs set apart by commas are several"  test "$(echo "$u/txt,$u/mix;" | li -f - -u c | wc -l)" -eq 8
for bad in "-u a" "-u z -f $SB/own.txt" "-f $SB/nofile" "-n 0" "-n 10" "-a" "-a 1-9" "-a 9-1 $u/" "-a -c $u/" "-n 9-1" "-n abc" "-n 9-1 $u/" "-n -c" "-n 1-9 -c $u/" "-n -m 3" ""; do
  li $bad >/dev/null 2>&1; rc=$?
  chk "refused: lingo $bad"                 test "$rc" = 2
done
kill "$srv_pid" 2>/dev/null

echo "== HTTP_PROXY and HTTPS_PROXY (a local proxy; .invalid names only it knows)"
cat > "$SB/proxy.py" <<'EOF'
# Answers any http:// itself; a CONNECT ends in this same server, or 503 for "refused"
import os, socket, sys, threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
class H(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def note(self): open(sys.argv[1] + ".log", "a").write(self.command + " " + self.path + "\n")
    def do_GET(self):
        self.note(); body = b"<title>Through proxy</title>"
        self.send_response(200); self.send_header("Content-Type", "text/html")
        self.send_header("Content-Length", str(len(body))); self.end_headers(); self.wfile.write(body)
    def do_CONNECT(self):
        self.note()
        if "refused" in self.path: self.send_error(503); return
        if "silent" in self.path: import time; time.sleep(8); return
        if "drop" in self.path: self.close_connection = True; return
        up = socket.create_connection(s.server_address); self.send_response(200); self.end_headers()
        def pump(a, b):
            try:
                while (d := a.recv(4096)): b.sendall(d)
            except OSError: pass
            for x in (a, b):
                try: x.shutdown(socket.SHUT_RDWR)
                except OSError: pass
        t = threading.Thread(target=pump, args=(up, self.connection), daemon=True); t.start()
        pump(self.connection, up); self.close_connection = True
s = ThreadingHTTPServer(("127.0.0.1", 0), H); s.daemon_threads = True
open(sys.argv[1] + ".tmp", "w").write(str(s.server_address[1])); os.rename(sys.argv[1] + ".tmp", sys.argv[1])
s.serve_forever()
EOF
python3 -I "$SB/proxy.py" "$SB/px" & srv_pid=$!
for _ in 1 2 3 4 5 6 7 8 9 10; do [ -s "$SB/px" ] && break; sleep 0.2; done
px=http://127.0.0.1:$(cat "$SB/px"); PL=$SB/px.log; : > "$PL"
chk "lingo: HTTP_PROXY"                     test "$(HTTP_PROXY=$px "$L/lingo" http://page.invalid/ | tr '\n' ' ')" = "through proxy "
HTTPS_PROXY=$px "$L/lingo" https://page.invalid/ >/dev/null 2>&1
chk "lingo: HTTPS_PROXY"                    grep -qx "CONNECT page.invalid:443" "$PL"
: > "$PL"
HTTP_PROXY=$px http_proxy="" "$L/lingo" http://page.invalid/ >/dev/null 2>&1
HTTP_PROXY=$px NO_PROXY=page.invalid "$L/lingo" http://page.invalid/ >/dev/null 2>&1
chk "lower case wins, also empty; NO_PROXY goes direct" test ! -s "$PL"
HTTP_PROXY=$px CTLOGS_API=http://api.invalid CTLOGS_API_KEY=abcdefgh12 "$L/ctlogs" --usage >/dev/null 2>&1 </dev/null
chk "ctlogs: HTTP_PROXY"                    grep -q "^GET http://api.invalid/" "$PL"
out=$(HTTPS_PROXY=$px HTTP_PROXY=$px "$L/canreach" --all -t 2 -f tsv -p 80 site.invalid,refused.invalid 2>"$SB/px.err" </dev/null)
chk "canreach: a name only the proxy resolves" grep -q "^site.invalid	-	80	OK	200; \"Through proxy\".*resolved by the proxy, not here" <<< "$out"
chk "canreach: one the proxy refuses is still NO_DNS" grep -q "^refused.invalid	-	-	NO_DNS	.*through the proxy: 80 refused by the proxy (503)" <<< "$out"
chk "canreach says it goes through the proxy" grep -q "through the proxy of the environment" "$SB/px.err"
: > "$PL"
out=$(HTTPS_PROXY=$px HTTP_PROXY=$px "$L/canreach" --direct --all -t 2 -f tsv -p 80 site.invalid 2>/dev/null </dev/null)
chk "canreach --direct: without it"         bash -c 'grep -q "	NO_DNS	" <<< "$1" && [ ! -s "$2" ]' _ "$out" "$PL"
out=$(HTTPS_PROXY=$px NO_PROXY=127.0.0.1 "$L/canreach" --private --all -t 2 -f tsv -p 1 127.0.0.1 2>/dev/null </dev/null)
chk "canreach: a host in NO_PROXY that refuses is not the proxy's fault" grep -q "NO_CONNECT	1 refused" <<< "$out"
out=$(HTTPS_PROXY=$px "$L/canreach" --all -t 1 -f tsv -p 443 silent.invalid,drop.invalid 2>/dev/null </dev/null)
chk "canreach: a proxy that says nothing is no connection to the host" test "$(grep -c "	NO_DNS	.*443 no answer through the proxy" <<< "$out")" = 2
fn=$(sed -n '/^in_no_proxy()/,/^}/p;/^lower()/,/^}/p' "$B/canreach")
chk "canreach: NO_PROXY=* in a folder with files" bash -c "cd / && set -u; $fn
no_proxy='*'; in_no_proxy a.com && no_proxy='x.org, .b.com' && in_no_proxy c.b.com && ! in_no_proxy a.com && no_proxy='' && ! in_no_proxy a.com"
HTTPS_PROXY=$px "$L/canreach" --all -t 2 -p 443 '*.certs.invalid' >/dev/null 2>&1 </dev/null
chk "canreach: certificates too, through the proxy" grep -qi "^CONNECT certs.invalid:443" "$PL"
"$L/canreach" --proxy nope.invalid >/dev/null 2>&1 </dev/null; rc=$?
chk "canreach --proxy without a proxy set: an error" test "$rc" != 0
HTTP_PROXY=$px lib '_git_net ls-remote http://repo.invalid/x.git' >/dev/null
chk "olecharms: git through HTTP_PROXY"     grep -q "^GET http://repo.invalid/x.git" "$PL"
HTTPS_PROXY=$px lib 'run_install_script tool https://script.invalid/i.sh' >/dev/null
chk "olecharms: downloads through HTTPS_PROXY" grep -qx "CONNECT script.invalid:443" "$PL"
HTTP_PROXY=$px OLECHARMS_ALLOW_ROOT=1 OLECHARMS_REPO=http://boot.invalid/o.git OLECHARMS_DIR=$SB/pxboot bash "$R/bootstrap.sh" >/dev/null 2>&1 </dev/null
chk "bootstrap: HTTP_PROXY"                 grep -q "^GET http://boot.invalid/o.git" "$PL"
kill "$srv_pid" 2>/dev/null
mkdir -p "$SB/sudo-ok" "$SB/sudo-no"
printf '#!/bin/sh\nexit 0\n' > "$SB/sudo-ok/sudo"
printf '#!/bin/sh\ncase "$*" in *preserve-env*) exit 1 ;; esac\n' > "$SB/sudo-no/sudo"; chmod +x "$SB"/sudo-*/sudo
chk "apt: sudo keeps the proxy, by name"    test "$(HTTP_PROXY=http://u:pw@p:1 NO_PROXY=x PATH="$SB/sudo-ok:$PATH" lib 'sudo_with_proxy; echo "${SUDO_CMD[*]}"')" = "sudo --preserve-env=http_proxy,no_proxy"
chk "apt: a sudo that will not keep it is used without" bash -c 'grep -q "does not keep" <<< "$1" && grep -qx sudo <<< "$1"' _ "$(HTTP_PROXY=http://p:1 PATH="$SB/sudo-no:$PATH" lib 'sudo_with_proxy; echo "${SUDO_CMD[*]}"')"
chk "apt: no proxy, plain sudo"             test "$(lib 'sudo_with_proxy; echo "${SUDO_CMD[*]}"')" = sudo

echo "== ~/bin and its subfolders on PATH"
mkdir -p "$H/bin/my tool/bin" "$H/bin/repo/.git/hooks" "$H/bin/docs"
for f in "$H/bin/zz-top" "$H/bin/my tool/bin/zz-deep" "$H/bin/my tool/bin/ls" "$H/bin/repo/.git/hooks/zz-hook"; do
    printf '#!/bin/sh\necho mine\n' > "$f"; chmod +x "$f"
done
echo text > "$H/bin/docs/readme"
lib 'generate_shell_loader' >/dev/null
for s in bash zsh; do
    command -v "$s" >/dev/null || continue
    out=$("$s" -c '. "$1"; . "$1"; command -v zz-top zz-deep zz-hook; command -v ls; echo "PATH=$PATH"' _ "$R/scripts/olecharms-shell.sh" 2>&1)
    chk "$s: ~/bin and a subfolder's commands found" bash -c 'grep -qxF "$2/bin/zz-top" <<< "$1" && grep -qxF "$2/bin/my tool/bin/zz-deep" <<< "$1"' _ "$out" "$H"
    chk "$s: a system command is not shadowed" bash -c '! grep -qxF "$2/bin/my tool/bin/ls" <<< "$1"' _ "$out" "$H"
    chk "$s: hidden and program-less folders left out" bash -c '! grep -q "\.git/hooks\|bin/docs" <<< "$1"' _ "$out"
    chk "$s: loaded twice, added once" test "$(grep '^PATH=' <<< "$out" | cut -d= -f2- | tr : '\n' | grep -cxF "$H/bin/my tool/bin")" = 1
done

echo; echo "RESULT: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
