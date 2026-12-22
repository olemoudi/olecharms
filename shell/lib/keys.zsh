# Keys that work on whole parameters at the prompt, loaded by the shell loader:
#   Ctrl-W  delete the parameter before the cursor (Ctrl-Y brings it back)
#   Ctrl-H  to the start of the previous parameter
#   Ctrl-L  to the start of the next one, or the end of the line
#   Ctrl-X Ctrl-L  clear the screen, what Ctrl-L did
# A parameter is what the command receives as one: "two words", $(a command)
# or a/long/path count as one. zsh itself splits the line.

# Where each parameter of the line begins (from 0), in $reply
_olecharms_params() {
    emulate -L zsh
    setopt extended_glob
    local w ws rest=$BUFFER
    integer pos=0 end=-1
    reply=()
    for w in "${(@Z+n+)BUFFER}"; do
        # Blanks, and a line continued with \
        ws=${(M)rest##([[:space:]]|\\$'\n')#}
        (( pos += $#ws ))
        rest=${rest[$#ws+1,-1]}
        [[ -n $rest ]] || break
        # Not the text as typed: up to the next blank then
        [[ ${rest[1,$#w]} == "$w" && -n $w ]] || w=${rest%%[[:space:]]*}
        # Pieces with nothing between them (2>&1, a;b) are one
        (( pos == end )) || reply+=($pos)
        (( pos += $#w, end = pos ))
        rest=${rest[$#w+1,-1]}
    done
}

_olecharms_param_before() {
    local -a reply
    local p
    REPLY=0
    _olecharms_params
    for p in $reply; do (( p < CURSOR )) && REPLY=$p; done
    return 0
}

olecharms-param-back() {
    local REPLY
    _olecharms_param_before
    CURSOR=$REPLY
}

olecharms-param-forward() {
    local -a reply
    local p
    _olecharms_params
    for p in $reply; do
        (( p > CURSOR )) && { CURSOR=$p; return 0; }
    done
    CURSOR=$#BUFFER
}

olecharms-param-delete() {
    local REPLY
    _olecharms_param_before
    (( REPLY < CURSOR )) || return 0
    MARK=$REPLY
    zle kill-region
    zle -f kill 2>/dev/null     # several in a row come back together
    return 0
}

zle -N olecharms-param-back
zle -N olecharms-param-forward
zle -N olecharms-param-delete
() {
    local m tty=$(stty -a 2>/dev/null)
    for m in emacs viins; do
        bindkey -M $m '^W' olecharms-param-delete
        bindkey -M $m '^L' olecharms-param-forward
        bindkey -M $m '^X^L' clear-screen
        # In a few terminals the Backspace key sends Ctrl-H: it must delete
        [[ $'\n'$tty == *[[:space:]\;]"erase = ^H"* ]] ||
            bindkey -M $m '^H' olecharms-param-back
    done
}
