# serveit — start a static file server in the current directory
# Inspired by https://evanhahn.com/scripts-i-wrote-that-i-use-all-the-time/
# Only this machine can connect, unless --lan: python3, npx serve and others
# listen on every network interface if not told otherwise.
serveit() {
    local port="" host=127.0.0.1 ip=""
    while [ $# -gt 0 ]; do
        case "$1" in
            -h|--help)
                cat <<'EOF'
Usage: serveit [--lan] [port]     serve the current folder over HTTP (default port 8000)
Only this machine can open it; --lan: anyone on your network too.

Examples:
  serveit                        http://localhost:8000
  serveit 9000                   another port
  serveit --lan                  open it from your phone, or share it
  (cd dist && serveit)           another folder
EOF
                return ;;
            --lan) host=0.0.0.0 ;;
            ""|*[!0-9]*) echo "serveit: not a port: $1 (serveit -h)" >&2; return 2 ;;
            *) port=$1 ;;
        esac
        shift
    done
    port=${port:-8000}
    if [ "$host" = 0.0.0.0 ]; then
        ip=$(hostname -I 2>/dev/null | awk '{ print $1 }')                 # Linux
        [ -n "$ip" ] || ip=$(ipconfig getifaddr en0 2>/dev/null)          # macOS
        echo "Anyone on your network can open this folder: http://${ip:-<this machine>}:$port" >&2
    fi
    if command -v python3 >/dev/null 2>&1; then
        echo "Serving on http://localhost:$port (python3)" >&2
        python3 -m http.server --bind "$host" "$port"
    elif command -v python >/dev/null 2>&1; then
        echo "Serving on http://localhost:$port (python)" >&2
        # Python 2's SimpleHTTPServer has no option for the address
        python -c 'import sys
try:
    from http.server import HTTPServer, SimpleHTTPRequestHandler
except ImportError:
    from BaseHTTPServer import HTTPServer
    from SimpleHTTPServer import SimpleHTTPRequestHandler
HTTPServer((sys.argv[1], int(sys.argv[2])), SimpleHTTPRequestHandler).serve_forever()' "$host" "$port"
    elif command -v npx >/dev/null 2>&1; then
        echo "Serving on http://localhost:$port (npx serve)" >&2
        npx -y serve -l "tcp://$host:$port"
    elif command -v ruby >/dev/null 2>&1; then
        echo "Serving on http://localhost:$port (ruby)" >&2
        ruby -run -e httpd . -b "$host" -p "$port"
    elif command -v php >/dev/null 2>&1; then
        echo "Serving on http://localhost:$port (php)" >&2
        php -S "$host:$port"
    else
        echo "serveit: no suitable server found (tried python3, python, npx, ruby, php)" >&2
        return 1
    fi
}
