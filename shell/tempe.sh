# tempe — go to a new empty folder in the temp dir
tempe() {
    case "${1:-}" in -h|--help)
        cat <<'EOF'
Usage: tempe [name]     a new empty folder in the temporary one, and go there

Examples:
  tempe                          /tmp/tempe.XXXXXX
  tempe unzip-test               with a name that says what it is for
EOF
        return ;;
    esac
    local _olecharms_d _olecharms_p="${1:-tempe}"
    case "$_olecharms_p" in
        */*|.*|*[!A-Za-z0-9._-]*) echo "tempe: the name must be letters, digits, . _ -" >&2; return 2 ;;
    esac
    _olecharms_d=$(mktemp -d "${TMPDIR:-/tmp}/$_olecharms_p.XXXXXX") || return 1
    cd "$_olecharms_d" && pwd
}
