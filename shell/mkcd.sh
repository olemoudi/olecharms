# mkcd — create directory and cd into it
mkcd() {
    case "${1:-}" in ""|-h|--help)
        cat <<'EOF'
Usage: mkcd <folder>     create it (parents too) and go there

Examples:
  mkcd project
  mkcd ~/work/2026/report
EOF
        [ -n "${1:-}" ]; return ;;
    esac
    mkdir -p "$@" || return
    cd "${@: -1}" || return
}
