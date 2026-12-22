# The keys of keys.zsh in bash, with what its line editor has: Ctrl-W deletes
# the parameter before the cursor, Ctrl-H goes to the previous one, Ctrl-L to
# the end of the next one; Ctrl-X Ctrl-L clears the screen. bash 3.2 (the
# one of macOS) only knows words: there Ctrl-W stays as it is.
_olecharms_keys() {
    local m back=backward-word forward=forward-word tty
    tty=" $(stty -a 2>/dev/null | tr '\n;' '  ')"
    if [ "${BASH_VERSINFO[0]}" -ge 4 ]; then
        back=shell-backward-word forward=shell-forward-word
        # Or readline gives Ctrl-W back to the terminal's own word erase
        bind 'set bind-tty-special-chars off'
    fi
    for m in emacs vi-insert; do
        [ "${BASH_VERSINFO[0]}" -ge 4 ] && bind -m $m '"\C-w": shell-backward-kill-word'
        bind -m $m "\"\\C-l\": $forward"
        bind -m $m '"\C-x\C-l": clear-screen'
        # In a few terminals the Backspace key sends Ctrl-H: it must delete
        case "$tty" in
            *" erase = ^H"*) bind -m $m '"\C-h": backward-delete-char' ;;
            *) bind -m $m "\"\\C-h\": $back" ;;
        esac
    done
}
_olecharms_keys 2>/dev/null
unset -f _olecharms_keys
