# olecharms

My terminal environment — vim, zsh (oh-my-zsh), fonts and shell utilities —
set up the same way on Linux, macOS and WSL. From WSL it also configures
Windows' own gVim and installs the fonts for Windows.

## Install

On a new machine, as your normal user (not root):

```sh
bash -c "$(curl -fsSL https://raw.githubusercontent.com/olemoudi/olecharms/master/bootstrap.sh)"
```

It installs git if it is missing, clones this repository into `~/olecharms`
(set `OLECHARMS_DIR` to use another folder) and runs `olecharms install`,
which asks before using sudo for system packages. Without root or Homebrew
it installs what it can in your home instead (rg, fd, bat, delta, jq, fzf,
zoxide, tldr and mise, with mise, npm or the project's install script, which
it downloads first and then runs, never piped), points `npm install -g` at
`~/.local`, and tells you what is left. Running it again is safe: an
existing checkout is updated, never replaced.

Or by hand:

```sh
git clone https://github.com/olemoudi/olecharms.git ~/olecharms
~/olecharms/olecharms.sh install
```

Then open a new terminal (or run `exec zsh`).

## Everyday use

```sh
olecharms update        # pull the latest changes and re-apply everything
olecharms sync          # quicker: pull and refresh, no packages or plugins; says what is new
olecharms version       # r<number>: the higher, the newer; to compare machines
olecharms doctor --fix  # find what is broken and repair it (asks first)
olecharms vim           # what each vim plugin is for; olecharms vim surround: how to use it
olecharms vim update    # newer versions of the plugins and Oh My Zsh, only those public for 180 days; asks first
olecharms proxy set http://host:8080  # HTTP(S)_PROXY and http(s)_proxy in every shell (off: remove)
olecharms config        # downloads cleanup, paranoid mode, shared settings, zsh extras
olecharms help          # every command
oc sync                 # oc is short for olecharms in your shell (unless OpenShift's oc is installed)
```

Handy commands it adds (`olecharms help` lists them all, and
`<command> -h` shows examples of each):

```sh
j proj                  # jump to a folder you have visited (zoxide; ji picks one)
trash old.zip build/    # delete recoverably (Recycle Bin, Trash or a 30-day quarantine)
ssk bind work ~/work    # git inside ~/work always uses the "work" SSH key and email
ssk run personal -- git push   # one command as another identity, nothing global changes
wt feature-x            # a git worktree per task or agent; wt rm feature-x
pwd | copy              # the clipboard, the same on Linux, macOS, WSL and over SSH
ctlogs 'jira.*example\.com' # hostnames in Certificate Transparency logs (asks for an API key once)
ctlogs '^vpn' 'jira|wiki' example.com   # those that match any of the regexes (Python's re)
ctlogs -c 'jira'        # the same, from what earlier searches cached: no credits
unquarantine ~/bin      # macOS: let the programs you downloaded into ~/bin run (or: unquarantine FILE)
thog ~/work/project     # secrets in a folder (trufflehog, offline, noise filtered); also in results.jsonl
lingo example.com/post  # the words of 4+ characters a person reads on a page (-m N; -c counts them)
lingo -n                # the numbers from 1 to 9999, one a line (-n 2: to 99; -n 3: to 999; -n 1-500; -n 0001-9999 with zeros)
lingo -n example.com/post  # both in one list: the page's words, then the numbers
lingo -f urls.txt       # the words of many pages in one list: a file with one URL a line (-: stdin)
lingo -f words.txt -a 2 # a file without URLs: its own words, cut at spaces, commas, slashes, #...
                        # with URLs among the text, it asks what to do with each (-u a|b|c|d: no questions)
lingo -a 2 example.com/post  # each word, and with 1 to 99 at its end: casa, casa1... (-a: to 9999)
canreach hosts.txt      # the hostnames this connection reaches (web ports, redirects); --all: every one
canreach 'a.example.com,*.example.com'  # a list, wildcards too (names from certificates, ctlogs)
ctlogs example.com | canreach            # every name CT logs know under example.com, checked
```

Everything that uses the network honours `HTTP_PROXY`, `HTTPS_PROXY` and
`NO_PROXY`, in upper or lower case. `olecharms proxy set` keeps them ready in
every shell: one value for the four variables, or `olecharms proxy set
HTTPS_PROXY http://host:port` for one.

On macOS, `olecharms macvim` installs MacVim in `~/Applications` (no admin
needed) with the same config and plugins as vim, and links `mvim`.

At the prompt, Ctrl-W deletes the last parameter (`"in quotes"` is one), Ctrl-H
and Ctrl-L go to the previous and the next one, and Ctrl-X Ctrl-L clears the
screen. On a Mac with Ghostty, Cmd-W, Cmd-H and Cmd-L do the same.
`olecharms config` turns either off.

Coding agents (Claude Code, Codex, Gemini CLI) are told about these, and about
which identity goes with which folder: `olecharms agents show`.

How it works inside: [ARCHITECTURE.md](ARCHITECTURE.md). Tests: `tests/run.sh`
(sandboxed: they never touch your files; `--full` adds a real update on WSL).
