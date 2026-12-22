# each — run a command for every line of stdin, replacing {} with the line
# Inspired by https://evanhahn.com/scripts-i-wrote-that-i-use-all-the-time/
# Usage: ls | each 'du -h {}'
each() {
    if [ $# -eq 0 ]; then
        echo "Usage: <command> | each '<command> {}'" >&2
        return 1
    fi
    local template="$1"
    local line escaped rest cmd
    while IFS= read -r line || [ -n "$line" ]; do
        escaped=$(printf '%q' "$line")
        # stdin is the list being read: a command that reads it (ssh, read,
        # ffmpeg...) would swallow the remaining lines
        # (joined piece by piece: in bash 5.2 an & in a ${//} replacement
        # means the text it replaces)
        cmd="" rest=$template
        while [ "$rest" != "${rest#*\{\}}" ]; do
            cmd="$cmd${rest%%\{\}*}$escaped"
            rest=${rest#*\{\}}
        done
        eval "$cmd$rest" </dev/null
    done
}
