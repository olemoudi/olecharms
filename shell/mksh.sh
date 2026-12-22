# mksh — create a new shell script with boilerplate
mksh() {
    case "${1:-}" in ""|-h|--help)
        cat <<'EOF'
Usage: mksh <file>     a new executable bash script with set -euo pipefail, opened in your editor

Examples:
  mksh backup.sh
  mksh ~/bin/deploy              folders are created if missing
  EDITOR='code -w' mksh x.sh     in another editor
EOF
        [ -n "${1:-}" ]; return ;;
    esac
    local file="$1"
    if [ -e "$file" ]; then
        echo "mksh: file already exists: $file" >&2
        return 1
    fi
    local dir; dir="$(dirname "$file")"
    [ "$dir" != "." ] && [ ! -d "$dir" ] && { mkdir -p "$dir" || return; }
    cat > "$file" <<'BOILERPLATE' || return
#!/usr/bin/env bash
set -e   # Exit immediately if a command fails
set -u   # Treat unset variables as an error
set -o pipefail  # Fail pipeline if any command in the pipe fails

BOILERPLATE
    chmod u+x "$file" || return
    # As git does: the setting may carry arguments (EDITOR="code -w")
    sh -c "${EDITOR:-vim} \"\$1\"" mksh "$file"
}
