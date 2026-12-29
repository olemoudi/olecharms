# Architecture

## Overview

**olecharms** is a single-script environment manager that sets up a consistent development environment (vim, zsh, fonts, shell utilities) across Linux, macOS and WSL. From WSL it also manages the Windows side: Windows' own gVim gets the same config and plugins as the terminal vim, and the Powerline fonts are installed for the Windows user. It follows a **clone → install → config → update** lifecycle:

1. Clone the repo to any machine — or let `bootstrap.sh` do it: `bash -c "$(curl -fsSL https://raw.githubusercontent.com/olemoudi/olecharms/master/bootstrap.sh)"` gets git if missing, clones (or updates an existing checkout) and runs `install`
2. Run `./olecharms.sh install` for idempotent first-time setup; it offers the settings shared from your other machines
3. Optionally run `olecharms config` to enable features like downloads cleanup or paranoid mode, and to share them with every machine
4. Run `olecharms update` at any time to pull changes and re-apply everything
5. Run `olecharms doctor` when something looks off (`--fix` repairs what it can, asking before anything outside olecharms' own files)

## Project Structure

```
olecharms/
├── olecharms.sh              # The single main script (all logic lives here)
├── README.md                  # Install command and everyday use
├── bootstrap.sh               # One-command setup of a new machine (git, clone, install)
├── plugins.lock              # The commit of each vim/zsh plugin, Oh My Zsh, pathogen and the fonts
├── packages.conf              # Shared config: packages, plugins, fonts, post-install commands
├── global-aliases.sh          # Global aliases (created by `alias add --global` / `aliaslast`), loaded on every machine
│                              #   (per-machine additions: ~/.config/olecharms/packages.local.conf)
├── shared-config              # Settings shared by every machine (created by `config` → Shared settings)
├── bin/                       # Commands, linked into ~/.local/bin (also for scripts and coding agents)
│   ├── olecharms-clip         #   System clipboard from a terminal (POSIX sh): copy / paste / backend
│   ├── ssk                    #   SSH keys and git identities: run, bind, which, test, list, the old switch
│   ├── trash                  #   Recoverable deletion (→ `olecharms trash`)
│   ├── running / murder       #   Find processes; stop them politely, KILL last
│   ├── tryna / timer          #   Retry until success; countdown with a notification
│   ├── jsonformat / url / line / scratch
│   ├── ctlogs                 #   Hostnames in Certificate Transparency logs by regex (api.ctlogs.dev):
│                              #     [REGEX...] DOMAIN, any of them matches (python3's re);
│                              #     cached in ~/.cache/ctlogs (-c: cache only); anonymous when the key fails;
│                              #     curl -q (never ~/.curlrc); a page failing after others: kept,
│                              #     cached partial, exit 3; a cursor that does not move: stops;
│                              #     cache and key written through mktemp (runs at the same time)
│   ├── unquarantine           #   macOS: remove the quarantine mark from downloaded programs
│   ├── thog                   #   Secrets in a folder: trufflehog offline, noise filtered, results.jsonl
│   ├── lingo                  #   Words of 4+ characters in the readable text of a web page; lists of numbers (-n)
│   └── canreach               #   Which hostnames this connection reaches (DNS, private IPs, web ports,
│                              #     GET /, redirects, wildcards); a table, saved as a CSV for Excel
├── shell/                     # Shell commands auto-sourced into bash/zsh sessions
│   ├── clipboard.sh           #   copy / paste on top of bin/olecharms-clip
│   ├── mkcd.sh                #   mkdir + cd in one step
│   ├── mksh.sh                #   create a new shell script with boilerplate
│   ├── serveit.sh             #   start a static file server (python/npx/ruby/php)
│   ├── each.sh                #   run a command for each line of stdin
│   ├── switchsshkey.sh        #   switchsshkey / ssk functions → bin/ssk
│   ├── tempe.sh               #   cd into a new temp folder
│   ├── wt.sh                  #   git worktrees, one per task or agent
│   └── lib/history.zsh, lib/history.bash  # shell history with the secret filter (sourced by the loader, not as commands)
├── vimthings/                 # Bundled vim configuration and fallback copies
│   ├── olevimrc.vim           #   Main vimrc (sourced from ~/.vimrc, and from Windows' _vimrc on WSL)
│   ├── configure.sh           #   Legacy standalone vim configurator (unused by olecharms.sh)
│   ├── autoload/
│   │   └── pathogen.vim       #   Bundled fallback copy of pathogen
│   ├── bundle/                #   Bundled fallback copies of all vim plugins
│   │   ├── airline/
│   │   ├── ctrlp/
│   │   ├── easymotion/
│   │   ├── fugitive/
│   │   ├── nerdtree/
│   │   ├── supertab/
│   │   └── surround/
│   └── fonts/
│       └── powerline/         #   Bundled powerline fonts (30 families)
├── scripts/                   # Generated at runtime (not committed)
│   ├── olecharms-hook.sh      #   Shell profile hook for scheduled cleanups
│   ├── olecharms-shell.sh     #   Loader that sources shell/*.sh files
│   ├── cleanup-downloads.sh   #   Launcher for `olecharms cleanup --scheduled`
│   ├── paranoid-cleanup.sh    #   Generated paranoid-mode cleanup script
│   └── .last-run/             #   Timestamps for hook-based scheduling
├── tests/                     # Test suites, all in a sandbox (run: tests/run.sh)
│   ├── run.sh                 #   Runs them and sums up; --full adds 09-full-update
│   ├── lib/sandbox.sh         #   Copy of the checkout + fake HOME, crontab, sudo
│   ├── fixtures/              #   Sample files (an old pasted ~/.vimrc copy)
│   └── NN-*.sh                #   One suite per area (cleanup, paranoid, deletion safety, ...)
├── .gitattributes             # Forces LF for *.sh/*.conf/*.vim (CRLF breaks bash and vim)
└── ARCHITECTURE.md            # This file
```

## Script Sections

`olecharms.sh` is organized into logical sections, delimited by comment banners:

### 1. Constants & Globals (lines 5-120)
All paths, markers, intervals, and config variables. Key globals:
- `SCRIPT_DIR` — resolved repo root (symlink chain walked, with a loop guard)
- `SCRIPT_PATH` — the script's own resolved path; used for the `~/.local/bin` symlink and the self-update re-exec, so a renamed checkout still works
- `CONF_FILE` — path to `packages.conf`
- `BUNDLED_STAMP` — `.olecharms-bundled`, dropped into any directory populated from a bundled fallback
- `OLECHARMS_CONFIG_FILE` — XDG config at `~/.config/olecharms/config`
- `CURRENT_CONFIG_VERSION` — drives migration logic
- `LOCAL_CONF_FILE` — `~/.config/olecharms/packages.local.conf`, per-machine additions sourced after `packages.conf`
- `OLECHARMS_STATE_DIR` / `CLEANUP_LOG` — `${XDG_STATE_HOME:-~/.local/state}/olecharms`, holding the cleanup log and lock
- `GENERATOR_VERSION` / `GENERATOR_STAMP` — stamped into every generated script so `doctor` can tell stale ones apart
- `WIN_MANAGED_STAMP` / `WIN_VIMRC_LINE` — mark the plugin copies olecharms owns in Windows' `vimfiles\bundle`, and the line it puts in Windows' `_vimrc`
- `SOURCE_LINE` — the `~/.vimrc` source line, with the path run through `_vim_escape()` (`:source` takes a bare path, so spaces and `\ | " % #` must be backslash-escaped)
- Marker strings for idempotent RC file management (see [File Markers](#file-markers))

This section also aborts immediately if `$HOME` is unset, missing, or not writable — every path olecharms writes lives under it.

### 2. Color / Output Helpers (lines 122-139)
`info()`, `warn()`, `error()` with color support. Colors auto-disable when stdout is not a terminal. `error()` increments `ERROR_COUNT`, which `main()` turns into a non-zero exit status.

### 3. Utility Functions (lines 141-1493)
General-purpose helpers:
- `load_config()` — sources `packages.conf`, then `packages.local.conf` when present, with `OLECHARMS_OS` / `OLECHARMS_WSL` set so the local file can branch per machine
- `ensure_local_conf_template()` — creates a commented `packages.local.conf` on install/update (never touches an existing one)
- `detect_os()` — idempotent; sets `OS`, `PKG_MANAGER`, `FONT_DIR` (XDG-aware on Linux: `${XDG_DATA_HOME:-~/.local/share}/fonts`) and `IS_WSL`
- `backup_file()` — timestamped backup before destructive operations; dereferences symlinks, so a stow/chezmoi dotfile is really backed up
- `fetch_pinned()` — a third-party repository at the commit `plugins.lock` pins (`pin_of()`, `pin_clone()`, `pin_move()`, `pin_update()`), with offline fallback and non-destructive plugin replacement (see [Pinned versions](#pinned-versions))
- `check_command()` — `command -v` wrapper
- `resolve_link()` — portable symlink-chain resolution (no `readlink -f`, which is GNU-only)
- `write_file_contents()` — replaces a file's contents by writing through symlinks and swapping in via rename, preserving mode/ownership. Used everywhere instead of `mv tmpfile rcfile`, which would replace a symlinked dotfile with a regular file and reset its permissions
- `sed_inplace()` — portable `sed -i` (BSD/macOS sed requires an argument to `-i`)
- `rc_strip_block()` — removes an olecharms block (marker line, associated lines, and the blank separator) from an RC file
- `append_block()` — appends a block with exactly one blank separator line, and none at all when the file is new or empty
- `managed_rc_files()` — the RC file list (defaulting to `~/.bashrc`)
- `cron_replace_entry()` / `cron_quote_path()` — single point of crontab manipulation; paths are single-quoted and `%` escaped, since cron hands the line to `/bin/sh` and turns a bare `%` into a newline. Reads through `cron_read()`, which fails instead of returning an empty table when `crontab -l` errors for any reason other than "no crontab" — so a failed read can never wipe the user's other jobs — and leaves the crontab untouched when the result would be identical
- `cron_daemon_running()` / `warn_if_no_cron_daemon()` — warn when cron mode is chosen but no daemon runs (the default on WSL and in containers); always true on macOS, where launchd starts cron on demand
- `_git_net()` — `git` for third-party repos with `GIT_TERMINAL_PROMPT=0` (a renamed or deleted GitHub repo answers with an auth prompt) and a low-speed timeout, so one bad plugin cannot hang the update
- `ensure_scripts_dir()` — fails loudly if the checkout is read-only rather than generating half-written scripts
- `_file_hash()` — portable file hashing (md5sum → md5 → cksum)
- `find_downloads_dirs()` — locates `~/Downloads` (case-insensitive) and, on WSL, the Windows user's real Downloads folder (asked from Windows, so redirected or OneDrive folders are found); folders reaching the same place are listed once
- `commit_generated()` — moves a generated script into place with an atomic same-directory rename, so a shell starting mid-update never sources half a file; an unchanged script is left as it is, keeping its date for the reload check below
- `generate_hook_script()` — writes the shell-hook dispatcher
- `install_shell_hook()` / `remove_shell_hook()` — manages hook lines in RC files
- `sync_shell_hook()` / `hook_needed()` — the single place that reconciles the hook with the enabled features: regenerates it and ensures the RC lines when any feature is hook-scheduled, removes both otherwise. Every enable/disable path ends here, so switching a feature between hook and cron cannot leave it running from both
- `generate_shell_loader()` — writes the loader: sources `shell/*.sh` with alias expansion off (zsh `no_aliases`/`null_glob` inside a function, bash `expand_aliases` toggled), because shells expand aliases when a function is *defined* and the loader runs after oh-my-zsh — common-aliases' `cp='cp -i'` would otherwise be baked into every function, and an empty `shell/` would abort zsh startup with "no matches found"; activates autojump for the running shell (manual `~/.autojump`, Debian/Ubuntu or Homebrew install, unless `j` already exists — packages install autojump but nothing activates it), loads the aliases and defines the `olecharms()` wrapper function
- `install_shell_commands()` / `remove_shell_commands()` — manages loader lines in RC files. Installed even when `shell/` is empty, since the loader also carries the aliases and the `olecharms` wrapper function. If `.zshrc` sources the loader before `oh-my-zsh.sh` (`loader_before_omz()`), the block is moved to the end: oh-my-zsh defines its aliases when sourced, so it would override the user's
- `install_binary()` — symlinks `olecharms` to `~/.local/bin` and adds it to PATH
- `install_editor_env()` — exports `EDITOR=vim` and `VISUAL=vim` in RC files
- `enable_downloads_cleanup()` / `disable_downloads_cleanup()` — manages the downloads cleaner: writes the `scripts/cleanup-downloads.sh` launcher, the cron entry or hook, and the config keys
- `enable_paranoid_mode()` / `disable_paranoid_mode()` — manages paranoid-mode cleaner. On WSL with the Windows integration on (`paranoid_covers_windows()`), the generated script also purges the Windows gVim's `_viminfo`, `vimfiles/swapfiles` and `vimfiles/undodir`; the Windows path is resolved at generation time (PowerShell is too slow for every run) and the script is regenerated when the integration is toggled. Disabling leaves the downloads cleanup on and says so

### 3b. Aliases (lines 1495-2036)
User-defined shell aliases, in two files with the same format:
- per machine: `~/.config/olecharms/aliases` (next to the config, not in the gitignored `scripts/`, so they survive a fresh clone and a moved checkout)
- global: `global-aliases.sh` in the repo, committed and pushed by olecharms itself, so every machine gets it on its next update. The loader sources it first, so a per-machine alias of the same name wins.

Storage functions take the file as an optional last argument (default: per machine):
- `alias_name_valid()` / `alias_quote()` — name validation and single-quote escaping
- `alias_list_raw()` / `alias_get()` / `alias_count()` — parse a file back into `name<TAB>command` records
- `alias_write_all()` — rewrites a file from records on stdin
- `alias_set()` / `alias_unset()` — add-or-replace and remove, kept sorted
- `confirm_default_yes()` / `confirm_default_no()` — prompts that still honour a piped answer

`aliaslast`:
- `aliaslast_history()` — recent distinct single-line commands, oldest first. Taken from the snapshot the shell wrapper writes (`_olecharms_snapshot`: zsh `$history` as NUL-separated exact entries — `fc -l` prints a newline and a typed `\n` alike — or bash `fc -l`); without the wrapper, from the history file. The in-memory history matters: the shell may keep no history file (`unset HISTFILE`)
- `pick_item()` — arrow-key picker over `PICK_ITEMS`, cursor on the newest entry; falls back to a numbered prompt without a terminal. Restores the cursor on Ctrl-C
- `alias_conflicts()` — what a name already means: an olecharms alias (either file), and from the snapshot the shell's aliases (oh-my-zsh, rc files), functions and builtins; or a command on `PATH`

Global aliases (`global_alias_*`):
- `global_alias_upstream()` — the branch the checkout tracks; without one there is nowhere to publish and nothing is offered
- `global_alias_publish()` — pull, check push access, apply the change to `global-aliases.sh` only, commit that file alone and push (one retry after a rebase if someone pushed in between). Refuses to push unrelated local commits without asking
- `global_push_access()` — dry-run push of the remote's own commit back (a fast-forward, so only access can fail). If git's own credentials fail and the GitHub CLI is signed in, it borrows gh as credential helper for this run (`GLOBAL_PUSH_OPTS`; the git config is not changed). While it still fails, prints how to grant access (`global_push_help()`: this machine's SSH public keys, GitHub key / deploy-key pages, or an SSH push URL for HTTPS remotes) and waits for the user to retry or keep the alias local
- `alias_save_global()` — publishes and drops a per-machine alias of the same name, which would shadow it here
- `confirm_default_yes()` — `[Y/n]` prompt where Enter and EOF mean yes, but a piped answer is still honoured

Both files hold `alias name='command'` lines and nothing else. The loader remembers the names it loaded (`_olecharms_loaded_aliases`) and unaliases them before re-sourcing, so a deleted alias also disappears from the running shell. Files written by older versions ended with an `_olecharms_unload_aliases()` function instead; one line naming every alias would make any two edits of `global-aliases.sh` on different machines conflict.

### 3b2. Shared settings (lines 2038-2305)
`SHARED_KEYS`, `shared_differences()`, `shared_publish()`, `shared_apply()`, `shared_offer_after_pull()`, `config_shared_settings()` — see [Shared settings](#shared-settings).

### 3c. Downloads Cleanup Engine (lines 2307-2894)
One implementation behind `olecharms cleanup`, its `--dry-run`, the config-menu preview, `doctor` and the scheduled runs:
- `cleanup_real_dir()` — resolves the folder and refuses anything that is, or leads to, `$HOME` or `/`
- `cleanup_collect()` — NUL-separated list of files older than N days; `desktop.ini` (Windows) and `.localized` (macOS) always stay, since they give the folder its localized name ("Descargas")
- `cleanup_trash_backend()` / `cleanup_effective_backend()` — picks what happens to old files from `downloads_cleanup_action`: `auto` uses the Windows Recycle Bin (a Windows drive seen from WSL) or the macOS Trash and deletes otherwise — a desktop trash on a headless box would just grow; `trash` also accepts `gio` / `trash-put`; `delete` deletes
- `cleanup_apply()` — acts on the list, then counts whatever is gone as done, so a backend failing halfway is reported truthfully; one log line per file
- `cleanup_run()` — one pass: `mkdir` lock (a lock older than a day is taken over), collect, apply, remove empty dirs, log, trim the log to `CLEANUP_LOG_MAX_LINES`. Scheduled runs are silent and leave their trace in the log
- `cleanup_print_preview()` / `cleanup_show_log()` — what the menu, `cleanup` and `--log` print

### 3d. Windows (WSL) Integration (lines 2896-3389)
Everything that reaches into Windows goes through PowerShell:
- `win_ps_run()` — runs a PowerShell script as `-EncodedCommand` (UTF-16LE base64): nothing to quote through the interop layer, no execution-policy prompt, no temp `.ps1`. Output comes back as UTF-8; stdin is `/dev/null`, because `powershell.exe` otherwise swallows the user's pending input. The scripts (`PS_WIN_ENV`, `PS_FONTS`, `PS_RECYCLE`) are defined at top level with `read -d ''` — a heredoc inside `$(...)` is misparsed by the bash 3.2 that macOS ships
- `win_powershell()` — finds `powershell.exe`, falling back to its standard path (cron's `PATH` has no Windows dirs)
- `win_env_load()` — one PowerShell start per run (~1–2 s) for `USERPROFILE`, `LOCALAPPDATA`, `%HOME%`, the real Downloads folder, Program Files, gVim's registry key and the registered fonts; `WIN_VIM_HOME` follows Vim's rule (`%HOME%` if set, else `%USERPROFILE%`)
- `win_find_gvim()` — installer registry key, `Program Files*/Vim/vimNN` (newest first), Scoop, `%PATH%`
- `install_windows_fonts()` — copies missing `FONT_FAMILIES` files into `%LOCALAPPDATA%\Microsoft\Windows\Fonts`, registers them under HKCU and loads them with `AddFontResource` (no admin; same as Explorer's "Install for me"). Windows Terminal and gVim draw with Windows fonts, so the Linux-side copies do nothing for them
- `install_windows_vim()` — mirrors pathogen, `olevimrc.vim` (to `vimfiles\olecharms\`) and every plugin (`win_sync_plugins()`: rsync without `.git`, stamped with `.olecharms-managed`; copies of plugins no longer listed are removed, folders olecharms did not create are never touched), creates `undodir`/`swapfiles`, and adds the managed block to the user `_vimrc` (`win_install_vimrc()`, keeping the file's own line endings; a new file gets CRLF). A user `_vimrc` takes precedence over the system `$VIM\_vimrc`
- `sync_windows_side()` — the install/update step; skipped when `windows_integration=off` or Windows is unreachable
- `win_recycle()` — the Recycle Bin backend: maps paths with one `wslpath` call for the root, then `SHFileOperation` with `ALLOWUNDO|SILENT|NOCONFIRMATION|NOERRORUI`, so no dialog ever opens from a background run

### 3d2. MacVim (macOS)
MacVim reads the same `~/.vimrc` and `~/.vim` as the terminal vim, so config, plugins and the Powerline font (`~/Library/Fonts`) reach it with nothing copied — unlike Windows' gVim. What it gets of its own (see [MacVim](#macvim-macos)):
- `macvim_find()` — `~/Applications`, `/Applications`, or Homebrew's `macvim` formula (`/opt/homebrew/opt/macvim`, `/usr/local/opt/macvim`); `macvim_version()` reads `CFBundleShortVersionString` (`defaults`, else the XML)
- `macvim_install()` — the official `MacVim.dmg` (latest GitHub release) into `~/Applications`, no admin needed
- `macvim_link()` — `mvim` into `~/.local/bin` unless another `mvim` is on PATH; `sync_macvim_side()` is the install/update and `doctor --fix` step
- `doctor_check_macvim()`, `cmd_macvim()`

### 4. Config Versioning (lines 3391-3647)
XDG-based configuration persistence:
- `config_read()` — parses key=value file into `OLECHARMS_CFG_*` variables (no `source`, safe)
- `config_get()` / `config_set()` — read/write individual keys
- `config_write_all()` — writes the complete config file
- `config_bootstrap()` — first-run detection of existing state
- `migrate_config()` — version-driven migration loop
- `config_ensure()` — bootstrap or read+migrate on every run
- `restore_scheduled_features()` — reconciles config → filesystem. `scripts/` is gitignored, so a fresh clone (or a moved install) has no generated cleanup scripts even when the config says a feature is on. It regenerates them on every run — not only when missing — because that is how fixes to their templates reach existing installs; the crontab and config are only rewritten when something differs. A downloads folder that is not reachable (an unmounted `/mnt/c`, an external drive) is skipped with a warning, never disabled in the config. Ends with `sync_shell_hook()`. Called by `install`/`update` and by `fix_moved_install()`
- `fix_moved_install()` — repairs stale absolute paths after the checkout is moved

### 5. Core Operations (lines 3649-4104)
The installation steps called by subcommands:
- `install_packages()` — apt/brew install with smart skip of already-installed packages; on Linux a package whose command is already there some other way (`pkg_command()`, `tool_available()`) is not missing either. `sudo_usable()` decides about sudo; what stays uninstalled goes into `SYS_MISSING` for the installs in your home (see [Installing without root](#installing-without-root)) and `packages_summary()`
- `create_vim_dirs()` — creates `~/.vim/{autoload,bundle,bundle_disabled,undodir,swapfiles}`
- `install_pathogen()` — clones or falls back to bundled pathogen
- `install_plugins()` — installs each plugin of the `VIM_PLUGINS` array at its pinned version; `plugins_retire_unlisted()` moves plugins olecharms cloned (recorded in `~/.local/state/olecharms/managed-plugins`) that packages.conf no longer lists to `bundle_disabled` — never one put there by hand, and not when most of them would go at once
- `install_vimrc()` — adds source line to `~/.vimrc` (idempotent, updates stale paths)
- `install_fonts()` — clones powerline fonts or uses bundled copies, rebuilds font cache
- `install_omz()` — installs Oh My Zsh, creates custom theme with random host color. At its pinned version (see [Pinned versions](#pinned-versions)). An existing `~/.zshrc` is kept and `omz_add_to_zshrc()` prepends the oh-my-zsh lines to it
- `install_zsh_extras()` — with `zsh_extras=on` (default), installs zsh-autosuggestions and zsh-syntax-highlighting at their pinned versions into `~/.local/share/olecharms/zsh-plugins/` (`zsh_extra_fetch()` never deletes a folder it did not create); fzf itself comes from the package lists
- `run_post_commands()` — runs user-defined post-install commands

### 5b. Commands on PATH, tools, trash, coding agents, startup (lines 4106-4874)
`install_bin_links()` / `bin_link_ours()` / `doctor_check_bin_links()`, `zoxide_import_autojump()`, `tldr_cache_update()`, `install_mise()` and `mise_install_other_ways()`; the installs in your home: `install_home_tools()`, `home_tool_mise()` / `home_tool_link()` / `home_tool_relink()`, `npm_cmd()`, `npm_home_prefix()` / `npm_prefix_writable()` / `npm_prefix_blocker()`, `npm_install_global()`, `run_install_script()`; `doctor_check_tools()`; `cmd_trash()` with `trash_refusal()` and `trash_backend_for()`; `agents_text()`, `agents_refresh()`, `agents_put_block()`, `agents_protect()`, `cmd_agents()`, `doctor_check_agents()`; `zsh_startup_ms()`, `doctor_check_startup()`, `doctor_profile()`; `doctor_check_history()`, `doctor_check_identities()`.

### 6. Subcommand Handlers (lines 4876-7401)
Includes the zsh extras (`zsh_extra_fetch()`, `install_zsh_extras()`, `config_zsh_extras()`, lines 4001-4135) and the doctor (from line 4137).
- `_self_update()` — pulls the olecharms repo itself, re-execs (through `bash`, so a lost exec bit cannot abort it) if the script changed. Warns when `packages.conf` has local edits, and when `--autostash` had to park them in `git stash` because they clashed with the update
- `run_setup_steps()` — the step sequence shared by install and update
- `cmd_install()` — full idempotent setup sequence
- `cmd_update()` — same steps; its last words say when the terminal needs reloading (`shell_reload_notice()`, below)
- `cmd_doctor()` — see [Doctor](#doctor); `check` is an alias
- `cmd_cleanup()` — `olecharms cleanup [--dry-run|--log|--yes]`, and `--scheduled` for the launcher
- `cmd_windows()` — WSL only: `sync` (default) or `status`
- `cmd_status()` — shows versions and commit hashes for all installed components
- `cmd_config()` — interactive menu for toggling features (plus the Windows integration switch on WSL)
- `cmd_alias()` — dispatches `add` / `list` / `delete`; `alias_add()`, `alias_delete()` and `alias_show_list()` do the work
- `cmd_aliaslast()` — pick a recent command, name it (checked with `alias_conflicts()`), save it on this machine or globally
- `cmd_help()` — usage text with dynamically listed shell commands

### 7. Doctor and Config Submenus (within Subcommand Handlers)
- `doctor_check_*()` — one function per area; `doc_ok/doc_warn/doc_fail` count results, `doc_why` says in plain words why a warning matters, `doc_hint` prints the fix, `doc_offer` registers a repair that `doctor --fix` asks about (`doctor_apply_offers()`)
- `config_downloads_cleanup()` — when enabling: folder, schedule, trash-or-delete, then a preview of what the first run would remove and a confirmation. When enabled: preview, change action, change max age, history, disable
- `choose_downloads_dir()` / `choose_cleanup_action()` — prompts shared with paranoid mode; they run inside `$(...)`, so their messages go to stderr
- `config_paranoid_mode()` — interactive enable/disable of paranoid mode. Enabling keeps downloads at most `PARANOID_MAX_AGE_DAYS` (15) old: it enables the cleanup, or lowers a longer max age, after a preview of what that removes and a confirmation

### 7b. Secrets (lines 7403-7705)
`secret_scan()`, `rc_toplevel_lines()`, `secret_import()`, `secret_set()` / `secret_rm()` / `secret_list()`, `doctor_check_secrets()`, `cmd_secret()` — see [Secrets](#secrets).

### 8. Main (lines 7707-7781)
Calls `detect_os`, dispatches `$1` to the appropriate `cmd_*` handler, warns when running as root (everything would be installed into root's home; `OLECHARMS_ALLOW_ROOT=1` silences it), and exits non-zero if `ERROR_COUNT > 0`.

## Subcommand Flows

### `install` / `update`
`main()` calls `detect_os`, `config_ensure` + `fix_moved_install` before dispatch (see [Auto-fix on move](#auto-fix-on-move)). Then both commands run the same sequence:
1. `load_config` — source `packages.conf`, then `packages.local.conf`
2. `_self_update` — pull the olecharms repo; re-exec if script changed
3. `ensure_local_conf_template` — create the commented per-machine file if missing
4. `install_packages` — install missing system packages (skip already-installed); without sudo or Homebrew, leave them to 4c
4a. `npm_home_prefix` — when npm's global folder needs root, point `npm install -g` at `~/.local`
4b. `install_mise` — Linux and a Mac without Homebrew: mise's release binary into `~/.local/bin`, checked against the release's SHA-256 list; without GitHub, npm's package or mise's install script (a Mac with Homebrew: brew)
4c. `install_home_tools` — what is still missing from `HOME_TOOLS`, in your home: mise, npm, install script
4d. `zoxide_import_autojump` — once: zoxide takes autojump's folders over
4e. `tldr_cache_update` — tealdeer's pages
5. `create_vim_dirs` — ensure vim directory structure
6. `install_pathogen` — clone or use bundled pathogen
7. `install_plugins` — clone/update all vim plugins
8. `install_vimrc` — add/update source line in `~/.vimrc`
9. `install_fonts` — install powerline fonts
10. `install_omz` — set up Oh My Zsh with custom theme
10b. `install_zsh_extras` — zsh plugins for suggestions and syntax colours (see [Zsh extras](#zsh-extras))
11. `run_post_commands` — execute user-defined commands
12. `install_shell_commands` — generate loader, add to RC files
13. `install_binary` — symlink `olecharms` to `~/.local/bin`
13b. `install_bin_links` — link every command in `bin/` into `~/.local/bin` (see [Commands on PATH](#commands-on-path))
14. `install_editor_env` — export `EDITOR=vim` and `VISUAL=vim` in RC files
15. `restore_scheduled_features` — regenerate cleanup launchers, cron entries and the hook
16. `sync_windows_side` — WSL only: Windows fonts, then Windows gVim config and plugins
16a. `sync_macvim_side` — macOS only: MacVim's `mvim` into `~/.local/bin`
16b. `agents_refresh` — the instructions for coding agents (see [Coding agents](#coding-agents))
16c. `packages_summary` — what could not be installed, as a warning (not an error: the rest works without it)
17. `shared_offer_after_pull` — when `shared-config` changed since this machine last went through it (always, on a new machine) and differs here: with a terminal, `shared_apply` asks about each setting; otherwise it says so
18. On install only, with a terminal and a clean run: show the result in zsh without nesting shells. Through the `olecharms()` shell function the calling shell itself is replaced (`exec zsh -l`); from a zsh started any other way olecharms only prints the command; from another shell it `exec`s zsh as before. On update, sync, `doctor --fix` and `config`, the last thing shown is the reload offer or notice (see Reloading the terminal)

### `doctor` (alias `check`)
Checks every area olecharms touches and prints `✓` / `~` (warning) / `✗` (problem), for warnings a plain-words line on why it matters (`doc_why`), and a `→` hint: system commands; the checkout (merge/rebase in progress, conflict markers, branch without upstream, commits ahead/behind as of the last fetch, stash entries, days since the last successful pull, git password helpers that no longer exist — `git_effective_helpers()` works out the ones git really runs for the olecharms remote, so a broken generic helper overridden for GitHub by `gh auth setup-git` is reported as harmless for olecharms); launcher symlink, exec bit and PATH; shell loader (generator stamp), its line in each RC file (and whether `.zshrc` loads it before oh-my-zsh), EDITOR, aliases, autojump activation, the clipboard backend, secrets (file mode, plain-text secrets in RC files and in old RC backups), login shell; vim dirs, pathogen, plugins, the `~/.vimrc` line (and an old full copy of olevimrc in it, which loads the config twice: `vimrc_own_lines()` compares it with every version of olevimrc.vim in git plus the pre-repo one, and lists any line that is the user's own); fonts; Oh My Zsh and theme; fzf and the zsh plugins; tools (rg, fd, bat, delta, jq, tldr, ag, zoxide, mise; which are installed in your home; broken links into mise's installs; whether `npm install -g` needs root); commands linked into `~/.local/bin`; shell history (file mode, a later `unset HISTFILE`); shell startup time (only at a terminal, not in the daily run); SSH identities (key modes, bound folders that are gone); coding agents (instructions current, Claude Code permission rules); downloads cleanup (folder, backend, schedule, cron daemon, last run, what is due); paranoid mode; config version, moved checkout, local edits to `packages.conf`, differences from the shared settings; on WSL the Windows side (fonts, Windows Terminal font — read with python3 for the WSL profiles —, gVim, `_vimrc`, `olevimrc.vim` copy, plugins); and on macOS MacVim (installed, version, `mvim`). Exits 1 when there is a problem.

`doctor --fix` first re-runs the local, offline steps (`run_local_steps()`: vim dirs, `~/.vimrc`, loader and RC lines, launcher, EDITOR, scheduled features, the Windows side, MacVim's `mvim`), then checks. Repairs that change something outside olecharms' own files are registered by the checks with `doc_offer "question" command args...` and `doctor_apply_offers()` asks about each one (`[y/N]`, only at a terminal): remove a broken git password helper (`git_helper_remove()`, from the file `--show-origin` names, backup kept) or let git use the GitHub CLI login (`gh auth setup-git`); remove an old olevimrc copy from `~/.vimrc` (backup kept); set the Powerline font in Windows Terminal's `settings.json` (`wt_set_font()`, backup kept); `chsh` to zsh; go through differing shared settings; move plain-text secrets into the secrets file; make the secrets file or old RC backups holding secrets private; make a private key or history file private; add the Claude Code permission rules (`agents_protect`); point `npm install -g` at `~/.local` (`npm_home_prefix`). Checks whose hint is `olecharms update` / `olecharms sync` make it offer that run at the end. After any repair it checks again and prints the new totals.

`doctor --profile` shows where a new interactive zsh spends its startup: `zsh -i -x` with a timestamped `PS4` writes a trace to a private temp file (deleted right away); the time between lines is summed per file and function and only names and times are printed — never the commands, which could hold secrets.

Every run records its outcome in `~/.local/state/olecharms/doctor.problems` (removed when clean). With `daily_doctor=on` (the default; toggle in `config`) the shell hook runs `doctor --quiet` once a day in the background through `scripts/doctor-daily.sh`, and while that file exists every new shell prints one line about it — a machine you rarely use tells you when it drifted.

### `sync`
The light update: `checkout_pull()` (new global aliases, shared settings, code), then `exec`s the pulled script for `run_local_steps()` and `shared_offer_after_pull()`, and ends with `sync_news()`: the old and new version and the subjects of the new commits (8 at most), or just the version when nothing came. No packages, no plugins. The wrapper reloads aliases afterwards, so a global alias added on another machine is usable at once.

### `version`
`olecharms version` (`--version`, `-v`): `r<commits> (<hash>, <date>)` from git (`olecharms_version()`), so the higher number is the newer machine; then the latest change, commits not pushed (the number does not compare then), commits behind as of the last fetch, uncommitted files and the last update. Offline.

### `secret`
`olecharms secret set NAME` (asks twice without echo; or one line on stdin), `list` (names only), `rm NAME`, `import`. See [Secrets](#secrets).

### `proxy`
`olecharms proxy` (what is stored, passwords masked), `set URL` (`HTTP_PROXY`, `HTTPS_PROXY`, `http_proxy`, `https_proxy` alike), `set NAME URL` (one; `NO_PROXY` goes in both cases), `set` alone at a terminal (asks: one value, or one by one), `off [NAME]`. A URL needs a host and a port; `http://` is added when it has no scheme. See [Proxies](#proxies).

### `cleanup`
- `olecharms cleanup` — shows folder, rule, action and how many files (and how much space) match, asks, then runs on exactly those files. Without a terminal it refuses unless `--yes`. A mass removal (see [Deletion safety](#deletion-safety)) asks you to type the file count instead, and `--yes` alone refuses it: it takes `--yes --force`.
- `olecharms cleanup --dry-run` — the full list; changes nothing.
- `olecharms cleanup --log` — the last 20 runs from `~/.local/state/olecharms/cleanup.log` (which lists every file each run removed).
- `olecharms cleanup --restore` — picks a quarantined cleanup (newest preselected) and puts its files back; never overwrites a name taken meanwhile.
- `--scheduled` — what the launcher calls: does nothing unless the feature is enabled.

### `windows` (WSL)
`olecharms windows` syncs fonts and gVim now (also part of every update); `olecharms windows status` runs the doctor's Windows checks.

### `macvim` (macOS)
`olecharms macvim` installs MacVim when it is missing and links `mvim`; `olecharms macvim status` runs the doctor's MacVim checks. See [MacVim](#macvim-macos).

### `status`
Shows OS, repo path, config version, repo commit, installed plugin versions (commit + date), pathogen status, available shell commands, the downloads cleanup settings and last run, and on WSL the Windows gVim found and where its config lives.

### `alias`
- `olecharms alias add <name> <command...>` — everything after the name is the command, so both `alias add gs git status` and `alias add claude "claude --update && claude"` work. Shows what will change, warns if the name already means something — through the wrapper, which passes the running shell's `type` output in `OLECHARMS_NAME_TYPE`, this includes oh-my-zsh aliases and functions the child bash cannot see; without it, only commands on `PATH` — then asks `[Y/n]` (Enter = yes) before writing.
- `olecharms alias add --global <name> <command...>` — the same, published to every machine through git.
- `olecharms alias list` — name/command table, global ones in their own section (marked when overridden on this machine).
- `olecharms alias delete <name>` — same confirmation. A per-machine alias goes first; deleting a global one asks (default no) and publishes the removal.
- `olecharms aliaslast` — arrow-key picker over the latest commands of the running shell (cursor on the newest), then a name, checked against existing aliases, functions, builtins and commands; finally asks whether to make it global. If this machine cannot push, it explains how to grant access (SSH keys) and waits.

Because a child process cannot change its parent shell's aliases, the generated loader defines an `olecharms()` shell function that runs the real script and reloads the alias files afterwards (also after `aliaslast` and `update`). For `aliaslast` it first writes a snapshot of the shell's history and taken names to a private temp dir (`OLECHARMS_SHELL_SNAPSHOT`), removed afterwards. That makes a new alias usable immediately in the shell that created it; the script prints `Ready to use in this session.` when it detects the wrapper (via `OLECHARMS_SHELL_WRAPPER`) and otherwise points at the file to `source`.

### Reloading the terminal

A running shell keeps the configuration it read at startup. The loader records when that was (`_olecharms_loaded_at`, epoch seconds: zsh `$EPOCHSECONDS`, bash `printf %(%s)T`, else `date`), and the `olecharms()` wrapper passes it to `update`, `sync`, `doctor` and `config` (`OLECHARMS_SHELL_LOADED_AT`) with an empty flag file of its own (`OLECHARMS_RELOAD_FLAG`). At the end, `shell_reload_needed()` checks whether anything the shell reads at startup (`shell_startup_files()`: RC files, `.profile`/`.zshenv`/`.zprofile`, loader, hook, secrets, `shell/*.sh`, the olecharms theme, the zsh extras) is newer than that — changed by this run, by a pull, or from another terminal. If so, the script writes the flag and the wrapper, once the script has exited, asks `Reload it now (exec zsh)? [Y/n]` (bash: `exec bash`); never with stopped or background jobs (it says to run it once they are done), and without a terminal it only says so. Run without the wrapper, the script compares `shell_config_snapshot()` hashes from before the pull (carried across the relaunch in `OLECHARMS_SHELL_BEFORE`) and prints the notice as its last line. `commit_generated()` leaves unchanged scripts alone so their dates do not trigger a false reload.

### `config`
Interactive menu loop offering:
1. **Downloads auto-cleanup** — enable with folder, schedule (hook/cron), trash-or-delete and a preview; once enabled, preview / change action / change max age / history / disable
2. **Paranoid mode** — toggle on/off, choose hook vs cron; enables the downloads cleanup at 15 days, or lowers it to 15 days, with a preview first
3. **Windows gVim & fonts** (WSL only) — `auto` / `off`
4. **Daily health check** — `daily_doctor` on/off
5. **Shared settings** — share this machine's settings with every machine (`shared_publish`, through the same publish path as global aliases), apply the shared ones here (`shared_apply`), or follow again the ones kept different
6. **Zsh extras** — fzf keys, suggestions and syntax colours on/off (`config_zsh_extras`)
7. **Shell history** — `shell_history` on/off (`config_toggle`)
8. **Agent instructions** — `agent_instructions` on/off
9. **mise** — `mise` on/off (on: installed by the next update, activated in new shells)
10. **Prompt keys** — `prompt_keys` on/off: Ctrl-W, Ctrl-H and Ctrl-L on parameters (off: the Cmd ones go too)
11. **Cmd keys in Ghostty** (macOS only) — `cmd_keys` on/off

### Shared settings
`shared-config` in the checkout holds `SHARED_KEYS`: the cleanup's max age, action, quarantine days and on/off, paranoid mode, the daily health check, zsh extras, shell history, agent instructions, mise and prompt keys — not folders, scheduling methods or the Windows integration, which stay per machine. It travels like `global-aliases.sh`: `shared_publish()` runs `global_alias_publish` with `GLOBAL_PUBLISH_FILE` set to it, so the commit holds that file alone and the push gets the same access checks and retries. A machine never applies shared settings on its own: `shared_apply()` asks about each difference — `[y]es` applies it the way `config` does (enabling the cleanup or paranoid mode shows the preview and asks again; a shorter max age shows what it removes), `[n]ot now`, or `[k]eep this machine different`, recorded in `shared_keep_local` and left out of comparisons. A cleanup age or action makes no difference while the cleanup is off on both sides and is not reported. `~/.local/state/olecharms/shared-seen` holds the fingerprint of the file this machine last went through, so `sync` / `update` speak up only when it changed; `doctor` always lists differences.

### Clipboard
`bin/olecharms-clip` (POSIX sh) is the one place that knows how to reach the system clipboard: over SSH without X forwarding, OSC 52 to the local terminal (wrapped for tmux and screen; paste is impossible that way and says so); macOS `pbcopy`/`pbpaste`; WSL `win32yank.exe` when present, else `clip.exe` fed UTF-16LE (so accents survive) and PowerShell's `Get-Clipboard` (about a second); Wayland `wl-copy`/`wl-paste`; X11 `xclip`/`xsel`. A copy of a single line drops its trailing newline. `OLECHARMS_CLIP_FILE` swaps the clipboard for a file in tests; `OLECHARMS_CLIP_BACKEND` forces a backend.

`shell/clipboard.sh` defines `copy` (stdin, or the files given) and `paste`. `paste` only takes over when called with no arguments at a terminal; with arguments or piped input it is still `paste(1)`.

Terminal Vim (`olevimrc.vim`, not gVim, and only without a working `+clipboard`) emulates `clipboard=unnamed` for yanks: `TextYankPost` sends every yank, and any operation on `"+` / `"*` (mapped to an explicit `""`, which the event reports as register `"` — a plain yank reports none), to the clipboard in a background job after 150 ms — a macro yanking many times copies once — flushed synchronously on exit. Deletes stay inside Vim. Over SSH Vim writes the OSC 52 sequence itself (`echoraw`). With no clipboard at all (backend `none`) it warns once per session. It needs `TextYankPost` (Vim 8.0.1394+); Vims before 8.1.1837 cannot report `clipboard_working`, so there a `+clipboard` build is trusted. `"+p` / `"+P` / `"+gp` / `"+gP` (normal and visual), `<C-r>+` (insert and command line) and `,p` read the clipboard. Visual Ctrl-C copies and Ctrl-S saves in every Vim.

### Secrets
`~/.config/olecharms/secrets` holds `export NAME='value'` lines, mode 600 from the first byte (`secret_rewrite()` writes a private temp file and renames it). The shell loader sources it when the user owns it, and the `olecharms()` wrapper re-sources it (or unsets the name) after `secret` so the current shell sees the change. `secret_scan()` finds unindented `NAME=value` lines outside any if/case/loop/function block (`rc_toplevel_lines()`, since `zsh -n` accepts an emptied block) in the shell startup files, whose name looks like a secret (`secret_name_like()`: KEY, TOKEN, SECRET, PASS(WORD), PAT, CREDENTIALS as a `_`-separated part — not `KEYTIMEOUT`) and whose value is a literal (no `$VAR`, `$(...)`). `secret_import()` moves those lines verbatim to the secrets file; in the RC file the first of them becomes `[ -f "$HOME/.config/olecharms/secrets" ] && . "$HOME/.config/olecharms/secrets"  # olecharms secrets`, so later lines that use them and shells that read only that file (`.zshenv`, `.profile`, cron, `ssh host cmd`) keep working, and the rest go. The edit is in place, with no lasting backup of the RC file (it would keep the secret in plain text): a private copy exists only until the write succeeded. It refuses when the line count is off or the edited file would no longer parse (`rc_parses_like()`, `bash -n` / `zsh -n`). A name already stored with another value is not touched: its line stays and is reported (`secret_differs()`). Values are never printed.

### Proxies
`~/.config/olecharms/proxy` (`PROXY_FILE`) has the format, mode and writer of the secrets file (`proxy_file_do()` runs the `secret_*` functions on it). The loader sources it, so it wins over what the shell inherited; the `olecharms()` wrapper re-sources it after `proxy` and unsets what was removed; `doctor_check_proxy()` checks its mode.

Who reads the variables differs: curl and git take `HTTP_PROXY` only in lower case, wget and apt every one. So `olecharms.sh`, `bootstrap.sh`, `ctlogs`, `canreach` and `lingo` start by filling each lower-case variable that is not set from its upper-case one (one set to empty stays so: no proxy). `sudo` drops them: `sudo_with_proxy()` keeps them for apt-get with `--preserve-env`, by name so that no password shows in `ps`, or warns and goes on without when sudoers forbids it. `thog` points them at a dead port on purpose (it must stay offline). ssh remotes do not use them.

### Commands on PATH
Every executable in `bin/` is linked into `~/.local/bin` (`install_bin_links()`), so scripts and coding agents — which never load the shell functions — can run them; `cmd_help` lists them from their second line (`# name — description`). Every one, and every function in `shell/`, answers `-h` with an `Examples:` section; the plain scripts print their own leading comment. Those that need arguments show the same without any (on stderr, exit 2; not when something is piped into one that reads stdin); those with a use of their own without arguments (`running`, `scratch`, `ssk`, `serveit`, `tempe`, `wt`, `paste`) do that. A name already taken is left alone: a file of the user's in `~/.local/bin`, or another program on PATH (`bin_command_elsewhere()`: a system `trash`, say). Only links olecharms made (`bin_link_ours()`: into the `bin/` of an olecharms checkout, this one or a moved or vanished one, for names it ships) are ever replaced or removed — a broken link of the user's is not. Debian's `fdfind` and `batcat` get the usual names `fd` and `bat` the same way (`BIN_SHIMS`), removed again when the program goes. The loader puts `~/.local/bin` first on PATH itself, since the RC files' PATH line often comes after it.

### Installing without root
System packages are the one step that needs root (or Homebrew, whose own setup needs an admin). When they cannot be had, olecharms installs what it can in your home instead, and says what is left; none of it counts as an error.
- **sudo** (`sudo_usable()`): used without asking when it needs no password; at a terminal only after a yes (`[Y/n]`, "No: olecharms installs what it can in your home instead"); never without a terminal; a sudo that refuses this user (`sudo -v` fails) means the home installs. On Linux, a package whose command is already there (in `~/.local/bin`, say) is not missing, so a machine without root is not asked again on every update. On a Mac without Homebrew, or a Linux without apt, the commands themselves say what is missing.
- **`HOME_TOOLS`** (`packages.conf`, `"command|mise tool|npm package|install script URL"`): `install_home_tools()` takes each command still missing and tries, as its entry allows: **mise** (`mise use -g aqua:owner/repo@latest` — the project's own GitHub release, checksums verified by the aqua registry, kept in mise's global config so `mise upgrade` updates it and `mise prune` leaves it; the command is then linked into `~/.local/bin`, since mise's activation only reaches interactive shells and scripts, agents and editors need it too — a link that `mise prune` breaks is pointed at the version mise has now by `install_bin_links()`, or removed); **npm** (official packages only: of the default tools, `tldr`); the project's **install script** (zoxide's). npm has no official package for rg, fd, bat, delta, jq, fzf or zoxide — only third-party wrappers, one of them downloading binaries in `postinstall` — which is why mise comes first. mise switched off (`olecharms config`) is not used.
- **Install scripts** (`run_install_script()`): `curl -o` into a fresh `mktemp -d`, then run as a file — never `curl | sh`, where a dropped connection runs half a script. https only (`--proto =https,file --proto-redir =https`; `file://` for local mirrors and the tests), stdin from `/dev/null`, output kept and its last lines shown on failure. It runs without root: `sudo` and `doas` are stand-ins first on its PATH that refuse, so a script that wants to elevate fails instead of asking for a password (zoxide's would call `sudo` when its folder is not writable).
- **npm's global prefix** (`npm_home_prefix()`): `npm install -g` writes into npm's prefix — `/usr` or `/usr/local` for a system Node. When that is not writable (`npm_prefix_writable()`: `lib/node_modules` and `bin`, or the nearest existing folders above), `npm config set prefix ~/.local` (a backup of `~/.npmrc` first): packages land in `~/.local/lib/node_modules`, their commands in `~/.local/bin`, already on PATH. Runs on every install/update, and `doctor --fix` offers it. Left alone (`npm_prefix_blocker()`): a prefix the user set (`NPM_CONFIG_PREFIX`, a `prefix=` line in `~/.npmrc`), and nvm — it refuses to run with a prefix in `~/.npmrc`. nvm, Volta, Homebrew and mise give npm a folder of the user's anyway. Windows' npm reached from WSL is never used (`npm_cmd()`). With the prefix set, the agents' instructions say `npm install -g` needs no sudo.
- **mise itself** without GitHub (`mise_install_other_ways()`, only when there is no mise at all): npm's `@jdxcode/mise`, else `https://mise.run` through `run_install_script()` (it checks its download against the release's checksums). olecharms does not update a mise installed those ways.
- **`packages_summary()`**, after all steps: the system packages whose command is still missing and the `HOME_TOOLS` that none of the ways installed, as one warning.

### MacVim (macOS)
- `olecharms macvim` downloads the official `MacVim.dmg` (`releases/latest/download`), attaches it read-only and without Finder (`hdiutil -nobrowse -readonly -noautoopen`, on a mount point inside the temp folder), and copies `MacVim.app` into `~/Applications` (`ditto`) only when `codesign --verify --deep --strict` and `spctl --assess --type execute` accept it — signed by its developers and notarized by Apple. No admin rights; MacVim's own updater keeps it current there. The temp folder is cleaned with `rmdir` and the one file it holds, never `rm -rf`, as it may still hold the mounted image.
- `mvim` is linked into `~/.local/bin` (unless Homebrew's formula already put one on PATH), so `mvim file` works from the terminal; the link goes when MacVim does.
- `olevimrc.vim` puts `~/.local/bin` and Homebrew's `bin` on MacVim's `$PATH` (`has('gui_macvim')`): opened from the Dock it does not get the terminal's, and `:grep` (rg), CtrlP and the tools installed in your home would not be found.
- Paranoid mode counts MacVim's processes (`MacVim`, `Vim`) as a running vim before deleting swap files; its history is the same `~/.viminfo`.

### trash
`olecharms trash` (and `bin/trash`) moves files and folders away recoverably, with the cleanup's own backends and the cleanup's "auto" policy (`trash_backend_for()`): a Windows drive's Recycle Bin, the macOS Trash, a desktop session's trash (not on WSL, whatever `DISPLAY` says), else the quarantine. Each source folder gets its own quarantine batch, named after the time — a second later when that name is taken (`quarantine_new_batch()`), so batches never merge — with its `.origin`; `trash --restore` is the cleanup's restore picker, `trash --list` lists the batches, and every run expires old ones. `trash_refusal()` refuses `/`, anything holding the home folder, the checkout, the config or state folders, system locations, a whole drive, profile, home or volume, and what is already in the quarantine. A symlink goes as itself; a folder is judged where it really is.

### unquarantine
macOS marks what a browser downloads (`com.apple.quarantine`) and Gatekeeper then blocks programs that are not notarized. `unquarantine [-n] [-q] path...` removes the mark (`-n` lists; without a path, the help). `clear_quarantine()` runs it on what olecharms itself installs (mise, `HOME_TOOLS`), on macOS only. Your own downloads in `~/bin` are never cleared by themselves: `doctor` reports them and you run the command.

### thog
`thog [-a] [-o FILE] folder|file` (without a path, the help: it never scans unasked) runs `trufflehog filesystem --json` and shows each finding as it comes (`file:line`, two lines around it, long lines cut at 120 characters around the candidate), adding it to `results.jsonl` in the current folder: trufflehog's JSON plus a `thog` object (absolute file, line, context). That file is mode 600, is replaced only when it is thog's own, and is left out of the scan. trufflehog itself comes from `HOME_TOOLS` (mise).

- **Offline**: `--no-verification` (the engine then passes `verify=false` to every detector), `--no-update`, and no network for the process: `unshare -rn` on Linux, `sandbox-exec` on macOS; where neither works, the first two and proxies that lead nowhere, and thog says so.
- **Noise** (`noise()`): trufflehog's word lists and entropy filter first. Then a candidate with a shape of its own (`KNOWN`, `PREFIXED`, private keys, URLs with credentials) stays unless it is a placeholder, or a key or connection string in a test folder (vendor tokens such as `AKIA...` stay even there). Many detectors only look for N characters near their service's name: those need something on their line that says key, token or secret, and must not be a hash, a UUID or a piece of a longer text. The summary counts what was left out by reason; `-a` turns all of it off.
- **Lines**: trufflehog's line is checked against the file and corrected to the nearest match. Findings in compressed or encoded data have no context.

### lingo
(`lingo` and `canreach` send the user agent of desktop Chrome, `UA` in each; raise its version now and then. `ctlogs` names itself to its API.)

`lingo [-m N] [-c] URL` prints the words in the readable text of a page: lower case, each once, in order of appearance (`-c`: with counts, most frequent first), `-m` (4) characters or more, at least one letter; a word with digits also gives its runs of letters (`covid19`: `covid19`, `covid`), of the same minimum length. `curl -q` fetches (http/https only, also after redirects; 32 MB at most); Python's `HTMLParser` reads. `Readable` keeps a stack of open elements, so what is inside a hidden one (`hidden`, inline `display:none`/`visibility:hidden`, a closed `dialog`, scripts, styles, `noscript`...) is left out, also where end tags are omitted. Inline tags do not cut a word (`<b>H</b>ello`), except between two adjacent links. No JavaScript and no stylesheets. Exit 1: no words; 2: it could not be fetched, or is not HTML or plain text. `-n [RANGE]` (default 1-9999; a single digit N is how many digits: `3` is 1-999; or FROM-TO) adds numbers, one a line, after the page's words, or lists them alone, fetching nothing, without a URL; a FROM with leading zeros sets the width (`0001-9999`); `-n URL` is understood too; `-c` is refused with it, and a page without words still ends in exit 1, with no numbers. `-a [RANGE]` (the same ranges) lists after each word the word with each number at its end (streamed: some 10,000 lines a word); words that have digits are not extended, and what the page already has is not repeated. It needs a URL or `-f`, goes with `-n` and not with `-c`. `-f FILE` (`-`: stdin) takes one URL a line (blank lines, `#` comments, a BOM and repeated URLs are dropped; a URL argument goes first) and fetches 4 at once, listing in the order of the file; a page that fails or has no words is said on stderr and skipped. A file is pages if every line is a URL or a hostname (`HOST`); otherwise it is a text, cut into words like that of a page (anything but letters and digits separates, `#` too: no comments there) but with the case kept and no minimum length without `-m`, with a note if some line looked like a hostname. For each URL inside such a text (`LINK`: `http(s)://` or `www.`) `Asker` asks on `/dev/tty`, so stdin and stdout may be redirected: a) cut it into words, b) that plus its page's words, c) only its page's words, d) ignore it, e-h) the same for all that are left; everything is asked before anything is fetched, a repeated URL once, and what comes out goes in the URL's place. `-u a|b|c|d` answers beforehand (also for a file of nothing but URLs, which is otherwise not asked about); without a terminal it is a, and said. Exit 3: some page could not be read, the rest is listed; 2: some could not and there are no words at all.

### canreach
`canreach FILE|FQDN|FQDN,FQDN...` (several, or stdin: `ctlogs example.com | canreach`; a line with tabs counts for its first column, so `ctlogs -l` works too; a UTF-8 BOM at the start is dropped) checks each hostname from this connection and gives it the first result that applies: `NO_DNS` (NXDOMAIN, no address, a dangling CNAME), `PRIVATE_IP` (only addresses not routable on the internet; `--private` probes them), `NO_CONNECT` (no port of `-p` accepts, default 443,8443,80,8080,4443,9443,8000,8888: refused or timed out, grouped; an `nmap` command is printed below the table, never run), `NO_CONTENT` (empty reply, failed TLS, not HTTP, empty or binary body), `HTTP_nnn` (GET / answers an error or odd status; 401 shows the auth scheme), `REDIRECT` (to another hostname) or `OK`. Redirects within the same hostname are followed (5 at most). 80, 8080, 8000, 8888 (`http_port()`) are asked in plain HTTP first, the others in HTTPS, and a port that speaks the other protocol is asked again in it; a certificate that does not verify is noted and the GET made again without checking it. Ports start staggered, like Happy Eyeballs: each one (`port_bg`, in the background, its outcome in `pPORT.res` as `%q`-quoted assignments) a second after the one before, or as soon as all before it have ended, and none once one before has answered HTTP; the first port in `-p` order that answered gives the result. So a host that answers on 443 gets one request, and one that answers on none takes about one timeout plus a second a port rather than a timeout a port. Names are resolved with the system's resolver (what programs see: `/etc/hosts`, a VPN's DNS, macOS' scoped resolvers): getent, or perl's `getaddrinfo` where there is no getent (macOS); `CANREACH_RESOLVER=perl|dig` picks one, for tests. dig, at the same time, says why a name does not resolve and gives the CNAME. curl runs with `-q` (never `~/.curlrc`, whose `location` would follow redirects) and is pinned to those addresses with `--resolve`, through the proxy of the environment if there is one (a note says so; `--direct` ignores it, `NO_PROXY` is honoured; a name that does not resolve here is tried too, since the proxy may resolve it, and is `NO_DNS` if that fails; without the proxy's answer to CONNECT a host counts as not connected); through a proxy every port goes through CONNECT (`--proxytunnel`), a proxy that will not open the tunnel (`%{http_connect}` not 2xx) or cannot be reached means `NO_CONNECT`, and the IP column shows the host's address, not the proxy's. Bodies stop at 1 MiB: a 2xx whose body is larger is `OK` ("not read whole"), not an empty body.

A wildcard (`*.example.com`, `api-*.example.com`, `.example.com`) is a `WILDCARD` row followed by up to `-w` (3) real names it covers, each tested: from the ctlogs cache (free; `--ct` asks ctlogs.dev and spends credits), the SANs of the certificate the parent domain presents on its first HTTPS port, and `www` by DNS; a random name that resolves means wildcard DNS, and it is tested too. Names that are also in the input (as from `ctlogs example.com | canreach`, which lists both `*.example.com` and its names) are not tested again under the wildcard: it tests up to `-w` others, and its row says how many were in the list. These four lookups run at the same time, and so do the tests of the names found (each writes its own rows, joined in order). `-w all` tests every name found. Hostnames are checked `-j` (16, at most 64) at a time: the script runs itself per entry through `xargs -P` (`--_one`, no `wait -n` in macOS' bash 3.2), each writing its rows to a numbered file, so the table keeps the input's order. Each worker is the very script that is running, started by `$BASH` (so neither its exec bit nor another `canreach` on PATH matters), inside a `bash -c '"$@"; exit 0'` wrapper so that one that fails or is killed does not stop xargs; a hostname left without rows is an `ERROR` row (always shown) and canreach exits 1. xargs runs in a process group of its own (`set -m`: a script's background jobs ignore SIGINT), and Ctrl-C sends that group TERM, then KILL (`stop_workers`), before the temporary folder is removed. By default only the hostnames that connected are shown (`shown_rows()`: OK, REDIRECT, HTTP_nnn, NO_CONTENT, and a `WILDCARD` row when one of its names did); `-a`/`--all` shows every one. The counts below the table cover all of them and say how many were not shown; with nothing to show there is no table and no offer to save. Output: aligned text (colored at a terminal), `-f tsv|csv|md` (plain RFC 4180 CSV on stdout); at a terminal it asks whether to save the table (`-o FILE` saves without asking, and a file that cannot be written makes the exit status 1). A saved table is a CSV for Excel unless the name ends in `.txt`, `.tsv` or `.md` (at the prompt, a name without extension gets `.csv`; `-o` keeps the name given): UTF-8 BOM, CRLF, a `'` before a cell that would start a formula, and Excel's list separator (`excel_sep()`: `CANREACH_CSV_SEP`; on WSL Windows' own, asked with `powershell.exe`; else `;` where the locale's decimal mark is a comma); on WSL it also gives the file's Windows path.

### SSH identities (ssk)
`bin/ssk` keeps the key pairs `switchsshkey add` always stored (`~/.ssh/<name>.privatekey|.pubkey`) and adds details in `~/.config/olecharms/identities/<name>` (email, name, gh). Nothing global changes unless asked: `ssk run <name> -- cmd` exports `GIT_SSH_COMMAND` (`ssh -i <key> -o IdentitiesOnly=yes`, so an ssh-agent cannot offer another account's key first), the author and committer, and `GH_TOKEN` from `gh auth token --user` for that one command; `ssk bind <name> <folder>` writes `identities/<name>.gitconfig` (core.sshCommand, user.email/name) and an `includeIf "gitdir:<folder>/"` entry in `~/.gitconfig`, so git — for the user, scripts and agents alike — uses the identity inside that folder; one binding per folder; refuses `/` and the home folder; `unbind` removes only entries pointing at its own files (works for a folder that was deleted, by its path). `ssk which` says what git will use in a folder; `ssk test` asks the host (`ssh -T`, BatchMode) who the key is. The old `ssk <name>` still copies the pair over `~/.ssh/id_ed25519` (keeping an unnamed active key as `backup-<time>`) and warns when ssh-agent holds other keys. Changes refresh the agents' instructions. The `switchsshkey` / `ssk` shell functions call `bin/ssk`.

### Coding agents
`agents_text()` writes a short instruction text from the machine's real state: the identities (`ssk list --plain`, read field by field since `read` would merge the tabs around an empty field) and their folders, how to run a command as one, what never to do (switch globally, read or print private keys or the secrets file, edit `~/.ssh/config` or global git config, work around a permission error), and the commands installed: every one of `bin/` that is linked, each with a note on when to use it and how to without questions (`agents_command_note()`; one without a note gets the description on its second line, so a new command is never missing; ssk is told apart, and scratch, timer and, off macOS, unquarantine are left out), after a line that says to prefer them to a script and that `-h` shows examples; and rg, fd, ag, jq, tldr, `npm install -g` without sudo when olecharms set npm's prefix, mise, worktrees, doctor. Always-loaded instructions rather than a skill: Vercel measured an AGENTS.md index at 100 % against 53 % for a skill agents often did not load. `agents_refresh()` (update, sync, `doctor --fix`, `config`, ssk) puts it, for the agents whose folder exists, in `~/.claude/rules/olecharms.md` (Claude Code's user-level rules; the file is olecharms' own, first line the marker — a file of the user's there is left alone) and in a marked block of `~/.codex/AGENTS.md` and `~/.gemini/GEMINI.md` (`agents_put_block()`: replaces the old block in place, never touches text outside it, writes with `cat >` to keep the file's mode and links). `agent_instructions=off` removes them. `olecharms agents protect` adds Claude Code permission rules (`AGENT_DENY_RULES`: no reading `~/.ssh/id_*`, `*.privatekey` or the secrets file, no editing `~/.ssh`) to `~/.claude/settings.json` with python3, after a backup, keeping everything else and refusing a file that is not valid JSON; the doctor offers it.

### Shell history
With `shell_history=on` the loader sources `shell/lib/history.zsh` or `history.bash` in interactive shells: `HISTFILE` in `~/.local/state/olecharms/history/` (dir 700, files 600), 50 000 lines, `hist_ignore_space` / `ignoreboth`. A line that looks like it holds a secret never reaches the file, and each shell does that with its own built-in mechanism rather than any code of ours: zsh's `zshaddhistory` hook returns 2 (the line stays in the session's memory, out of the file), and bash lists the same shapes in `HISTIGNORE`, which keeps a matching line out of the history list altogether, so bash never writes it either. Nothing unsets `HISTFILE`, truncates the file or removes an entry — bash keeps and trims it as it does by default (`histappend`, so one session does not overwrite another), and the rules only decide what is not taken down in the first place. That is deliberate: `unset HISTFILE`, `history -c`, `history -d` and `HISTSIZE=0` are the signatures EDR tools match for history tampering (T1070.003), and a config that keeps *more* history than the default, minus credentials, should not be written in their shape. "Looks like a secret": an assignment or option whose name has KEY, TOKEN, SECRET, PASS(WORD|WD), PAT or CREDENTIAL(S) before the `=` (not PATH, not `--author=`), known token shapes (ghp_, github_pat_, glpat-, xox?-, AKIA, AIza, sk-), Bearer / Authorization / X-Api-Key headers, `user:password@` in a URL, sshpass, private key blocks, and the value of any olecharms secret (names read once; the wrapper re-reads them after `olecharms secret`).

zsh matches with one case-insensitive regexp; bash's `HISTIGNORE` takes shell globs that must match the whole line, so `history.bash` is wider by necessity — a length is pinned with one `?` per character (`*gh[pousr]_` + 20 `?`), the letters are spelled in `[Kk]` pairs because the match is case-sensitive, and the `=` has to follow the word itself so `PATH=` is not read as a PAT assignment. Two constraints shape that file: `HISTIGNORE` splits its list on `:`, so a colon inside a pattern is escaped `\:` (and so is one inside a secret's value); and it only enables extglob while `shopt extglob` is on, so no pattern uses `@(…)`/`*(…)` — a later `shopt -u extglob` would otherwise stop it matching, silently, which is the one failure that would leak. A secret value under 8 characters is left to the name patterns, being too short to pin a line down. `tests/13` checks both directions: the secret lines stay out, and a batch of ordinary ones (`PATH=`, `ssh://git@host`, `CC=clang`) survives, since a single stray catch-all pattern would quietly empty the file. Paranoid mode deletes both files. The user's own `unset HISTFILE` before olecharms' block is overridden; one after it wins, and the doctor says so.

### Zsh extras
With `zsh_extras=on` the loader, in interactive shells at a terminal only (`zsh -ic` run by a script or by an editor reading the environment has no line editor, though zsh still sets its `zle` option, and fzf's bindings would print errors), sets up fzf's key bindings — listing files with fd (or `fdfind`), else ripgrep, else ag, and previewing with bat (or `batcat`), unless `FZF_DEFAULT_COMMAND` / `FZF_CTRL_T_OPTS` are already set — in bash and zsh (`fzf --zsh` / `--bash` on fzf ≥ 0.48, else the scripts the package ships) and, in zsh, sources zsh-autosuggestions (strategy `history completion`, since history is often not saved) — and binds Tab to `_olecharms_tab`, which accepts the suggestion when one shows and the cursor is at the end of the line and otherwise runs what Tab was bound to before (fzf-completion, or zsh's own; the leading `_` keeps zsh-autosuggestions from wrapping it, which would clear the suggestion first; skipped when Tab already accepts) — and then zsh-syntax-highlighting, last as it requires. Each is skipped when something already loaded it. The setting is written into the loader, so changing it regenerates it. `pick_item()` (aliaslast, `cleanup --restore`) uses fzf when present — newest entry at the cursor, typing filters — unless `OLECHARMS_NO_FZF` is set.

## packages.conf

Sourced by `olecharms.sh` to define what gets installed:

| Variable | Purpose |
|---|---|
| `APT_PACKAGES` | System packages for Debian/Ubuntu |
| `BREW_PACKAGES` | System packages for macOS |
| `HOME_TOOLS` | `"command\|mise tool\|npm package\|install script URL"`: how each tool is installed in your home when the system packages did not provide it (see [Installing without root](#installing-without-root)) |
| `VIM_PLUGINS` | Array of `"name\|git_url"` pairs |
| `PATHOGEN_REPO` | Git URL for vim-pathogen |
| `POWERLINE_FONTS_REPO` | Git URL for powerline fonts |
| `FONT_FAMILIES` | Which font families to install from the fonts repo |
| `POST_INSTALL_COMMANDS` | Optional commands to run after install/update |

`~/.config/olecharms/packages.local.conf` is sourced right after it, for additions that only apply to one machine (`APT_PACKAGES+=( htop )`, `VIM_PLUGINS+=(...)`, branches on `$OLECHARMS_OS` / `$OLECHARMS_WSL`). It lives outside the checkout, so updates never touch it and local edits never collide with `git pull`.

## vimthings/

Bundled vim configuration:

- **`olevimrc.vim`** — the main vim config file, sourced from `~/.vimrc` and — copied into `vimfiles\olecharms\` — from Windows' `_vimrc`. Configures pathogen loading, editor settings, key mappings, and plugin options. Portable on purpose: sets UTF-8 first (Windows Vim starts in the legacy code page), keeps undo/swap files under `~/vimfiles` on Windows and `~/.vim` elsewhere, and spells `guifont` the way each GUI expects.
- **`autoload/pathogen.vim`** — bundled fallback copy of pathogen, used when cloning fails (offline installs).
- **`bundle/`** — bundled fallback copies of all 7 vim plugins, at the versions of `plugins.lock` (`olecharms vim update` renews them together). Used when the download fails. Each is a full copy of the plugin repository.
- **`plugins.txt`** — what each plugin is for and its keys in `olevimrc.vim`, printed by `olecharms vim [plugin]` (`cmd_vim()`, `vim_plugin_note()`). A plugin added to `packages.conf` needs an entry here (suite 11 checks it).
- **`fonts/powerline/`** — bundled copy of the powerline fonts repository (30 families). `DejaVuSansMono` is installed by default.

## shell/

Shell commands that are auto-sourced into the user's shell session via a generated loader script. Each file defines a function named after the file:

| Command | Description |
|---|---|
| `mkcd` | Create a directory and cd into it |
| `mksh` | Create a new shell script with strict-mode boilerplate, make it executable, open in editor |
| `serveit` | Start a static file server using whichever runtime is available (python3 → python → npx → ruby → php), on 127.0.0.1 only unless `--lan` |
| `each` | Run a command for every line of stdin, replacing `{}` with each line |
| `switchsshkey` / `ssk` | SSH keys and git identities (see [SSH identities](#ssh-identities-ssk)); calls `bin/ssk` |
| `tempe` | cd into a new empty folder in the temp dir |
| `wt` | git worktrees in `<repo>.worktrees/<task>`, one branch each: `wt <task>` creates or enters, `wt rm` (never forced; an unmerged branch is kept), `wt list` (fzf picker), `wt root`, `wt prune` |
| `copy` / `paste` | The system clipboard on Linux, macOS, WSL and over SSH (see [Clipboard](#clipboard)) |

To add a new shell command, create a file in `shell/` following the format:
```bash
# commandname — short description
commandname() {
    # implementation
}
```

The first line (`# name — description`) is parsed by `cmd_help` to display available commands.

## scripts/ (Generated at Runtime)

These files are generated by `olecharms.sh` and are not committed to the repo:

- **`olecharms-shell.sh`** — puts `~/.local/bin` on PATH, and `~/bin` with its subfolders that hold executables (`~/bin` first, the subfolders last so they never shadow a system command; 4 levels, no hidden folders or `node_modules`), sources all `shell/*.sh` files (found next to the script whose path is written in it), activates zoxide (`j`, `ji`) or else autojump, activates mise (interactive shells, terminal or not), sets up the shell history, loads the secrets file, sets up the zsh extras, loads the aliases and defines the `olecharms()` wrapper Ends with the alias `oc` for `olecharms`, unless the name is taken (OpenShift's client).
- **`olecharms-hook.sh`** — shell-hook dispatcher; resolves its own directory at runtime to find sibling scripts and `.last-run/` (what a `chpwd` function prints is dropped); works with `noclobber`, and a last-run stamp from the future counts as none
- **`cleanup-downloads.sh`** — a launcher for `olecharms cleanup --scheduled`, which reads folder, age and action from the config at run time (see [Downloads Cleanup Engine](#3c-downloads-cleanup-engine-lines-1822-2392)). The engine works on the folder's resolved path — on WSL `~/downloads` is usually a symlink into `/mnt/c`, and plain `find` does not descend into a symlinked starting point
- **`paranoid-cleanup.sh`** — every 12 hours, permanently deletes shell history (plus the shell's own `$HISTFILE`, which the hook passes as an argument: only a history-named file inside home), other tools' histories (less, python, node, sqlite, psql, mysql, irb, redis-cli, wget HSTS), the cleanup log, `~/.viminfo` and vim swap/undo files (swap files only while no vim runs, MacVim included); on WSL also the Windows gVim's `_viminfo` and `vimfiles` swap/undo files
- **`doctor-daily.sh`** — launcher for the daily `doctor --quiet` run
- **`.last-run/`** — directory of timestamp files used by the hook to enforce intervals

Each generated script carries `# olecharms-generator: N`; `doctor` flags any older than the running script.

## Config Versioning

Persistent settings are stored in `~/.config/olecharms/config` (XDG-compliant). The system uses a version-driven migration mechanism.

### Config file format
Simple `key=value` pairs. Parsed safely without `source` — only alphanumeric keys and underscores are allowed.

### Migration mechanism
- `CURRENT_CONFIG_VERSION` in `olecharms.sh` defines the target version
- `config_ensure()` runs on every subcommand: bootstraps if no config exists, otherwise reads and migrates
- `migrate_config()` loops from the file's `CONFIG_VERSION` up to `CURRENT_CONFIG_VERSION`, calling `migrate_config_N_to_M()` functions if they exist
- To add a new config flag: increment `CURRENT_CONFIG_VERSION`, add a `migrate_config_N_to_M()` function that calls `config_set` for the new key, and update `config_write_all()` to include it

### Current config keys (v5)
- `downloads_cleanup_enabled` (true/false)
- `downloads_cleanup_dir` (path)
- `downloads_cleanup_method` (hook/cron)
- `downloads_cleanup_max_age_days` (integer)
- `downloads_cleanup_action` (auto/trash/delete) — v3. `auto`: Windows Recycle Bin / macOS Trash when there is one, else quarantine
- `downloads_cleanup_quarantine_days` (integer, 30) — v4
- `paranoid_mode_enabled` (true/false)
- `paranoid_mode_method` (hook/cron)
- `windows_integration` (auto/off) — v3, WSL only
- `daily_doctor` (on/off) — v4
- `zsh_extras` (on/off, default on) — written only when changed
- `shell_history`, `agent_instructions`, `mise` (on/off, default on) — v5
- `prompt_keys`, `cmd_keys` (on/off, default on) — v6; `cmd_keys` is for macOS and not shared
- `shared_keep_local` (space-separated shareable keys this machine keeps different) — written only when used
- `install_dir` (path) — records the installation directory for stale-path detection after folder moves

## Design Decisions

### Idempotency
Every operation checks current state before acting. Running `install` or `update` multiple times produces the same result. Marker strings prevent duplicate entries in RC files.

### Userland install
Everything olecharms writes lives under `$HOME`: `~/.vim`, `~/.vimrc`, `~/.local/bin`, `${XDG_DATA_HOME:-~/.local/share}/fonts`, `~/.config/olecharms`, `~/.oh-my-zsh` (or `$ZSH`), the user's own crontab, and the checkout's `scripts/` directory. Nothing needs root except optional system package installation, which is delegated to `sudo` (asked for only at a terminal and after a yes, never blocking without one); without it — no sudo, no Homebrew, non-Debian Linux — the tools go into your home instead (see [Installing without root](#installing-without-root)), and so do `npm install -g` and MacVim. `main()` warns when run as root, since that would set up root's environment rather than the user's.

### Path robustness
Absolute paths are unavoidable — RC files, the vimrc source line, the launcher symlink, and crontab entries all need them — so the script is built to survive them going stale or containing awkward characters:

- `SCRIPT_DIR`/`SCRIPT_PATH` are resolved from `BASH_SOURCE` through the symlink chain (guarded against loops), never assumed.
- The generated `scripts/olecharms-hook.sh` and `scripts/olecharms-shell.sh` locate themselves at source time, so only the RC line that sources them holds an absolute path.
- Paths written into other languages are escaped for their target: backslash-escaping for vim's `:source`, single-quoting plus `%` escaping for crontab command lines.
- `olevimrc.vim` uses `let &undodir = expand(...)` rather than `set undodir=...`, which would need escaping for a `$HOME` containing spaces.
- `fix_moved_install()` repairs every stale path in one pass (see below), and `status` prints the paths it depends on, flagging a broken launcher symlink.

### Preserving existing installations
When multiple copies of the repo exist (e.g., a primary install at `/home/user/olecharms` and a dev copy elsewhere), running `install`/`update` from one copy will not overwrite valid entries from another. The binary symlink function keeps an existing symlink that points at a different, still-present checkout. RC entries are rewritten only when they do not already point at the current checkout's generated script.

### Auto-fix on move
The config stores `install_dir` (the directory olecharms was last run from). On every operational command (`install`, `update`, `check`, `status`, `config`), `main()` calls `fix_moved_install()` which compares the stored path against the current `SCRIPT_DIR`. If they differ, the installation folder was moved. For mutating commands (`install`/`update`/`config`), all stale paths are repaired automatically: the vimrc source line, RC file references, the binary symlink, and — via `restore_scheduled_features force` — the generated cleanup scripts and their crontab entries, which would otherwise point at the old location. For read-only commands (`check`/`status`), a warning is printed directing the user to run `install` or `update`.

### Keys at the prompt
`shell/lib/keys.zsh` and `keys.bash`, sourced by the loader at a terminal: Ctrl-W deletes the parameter before the cursor, Ctrl-H and Ctrl-L move to the previous and next one, Ctrl-X Ctrl-L clears the screen. In zsh they are widgets over the `(Z)` split of the line, so quotes, `$(...)` and escapes count as the shell counts them. bash uses readline's `shell-*-word` commands (Ctrl-L stops at the end of the parameter; bash 3.2 only has words). Where the terminal's Backspace sends Ctrl-H (`stty`: `erase = ^H`), Ctrl-H keeps deleting.

macOS never passes Cmd to a shell, so on a Mac `sync_ghostty_keys()` makes Ghostty send the Ctrl key for Cmd-W, Cmd-H and Cmd-L: `keybind = cmd+w=text:\x17` and so on in `~/.config/olecharms/ghostty-keys`, loaded by a `config-file` line added once to Ghostty's configuration (commented out, it stays out; removed when `prompt_keys` or `cmd_keys` is off; a key the user already bound is skipped). Ghostty looks at its bindings before the application's menu, which is what lets it take Cmd-H.

### Pinned versions
Vim and zsh plugins run with the user's permissions in every session, so a stolen upstream account would mean code running on every machine. `plugins.lock` pins each repository (`URL commit date`) to a full commit hash, which git checks against what it downloads; `update` installs that and never follows a branch, and a repository without a pin is not installed. `doctor` warns when a plugin is at another version or its files changed.

`olecharms vim update` (`pins_update()`) proposes newer versions: what the default branch pointed to `PIN_MIN_DAYS` (180) days ago (`pins_aged_commit()`). The age comes from GitHub's activity record (`/repos/X/activity`: the `before` of the first push after that day), not from the dates in the commits, which whoever writes them can set. It refuses a history that no longer contains the pinned commit and a main branch created more recently, shows the commits and a link to read them, asks, and writes the lock and the offline copies (`pins_bundle()`). Plugins of `packages.local.conf` are pinned in `~/.config/olecharms/plugins.lock`. Queries are anonymous, through `gh` when that quota is spent. The price is that a fix also takes 180 days, unless its commit is written in the lock by hand.

Oh My Zsh is pinned the same way: `install_omz()` clones it at that commit instead of running its installer, and takes an existing official checkout (`omz_is_upstream()`; a fork is left alone) to it. `omz_autoupdate_off()` writes `zstyle ':omz:update' mode disabled` in `~/.zshrc`, right before the line that loads it, or it would update itself from any new terminal. `custom/` (the theme, the user's files) is ignored by its git and stays.

Not covered: the tools of `HOME_TOOLS` and the system packages.

### Bundled fallbacks
All vim plugins, pathogen, and powerline fonts are bundled in `vimthings/`. If `git clone` fails (offline, firewalled), the bundled copy is used. This guarantees the environment works without network access.

A directory populated this way gets a `.olecharms-bundled` stamp file. On later runs `fetch_pinned()` sees the stamp and tries to upgrade the copy to a real clone, leaving it untouched if still offline — rather than treating it as a foreign directory, shunting it into `bundle_disabled/`, and re-copying it on every single run. `install_pathogen()` deliberately passes no fallback (pathogen is one file, copied straight out of `vimthings/autoload/`) and reclaims the oversized staging directory older versions left behind.

### Exit status
`error()` and `warn()` write to stderr, so a message from a function whose output is captured with `$(...)` still reaches the screen instead of the variable. `error()` increments `ERROR_COUNT` and `main()` exits non-zero when it is non-zero or when the subcommand itself returned non-zero (an `error()` inside a pipeline runs in a subshell and never reaches the counter), so `olecharms update && ...` and cron jobs see failures. `cmd_install()` hands over to a login zsh only when stdin and stdout are both terminals and the run was clean; otherwise it returns normally so the exit status survives. `doctor` exits 1 when any check fails.

### Smart package check
On Linux, `dpkg-query` checks each package's status (`ok installed`; a removed-but-not-purged package counts as missing) before invoking `sudo apt-get`. If all packages are already installed, `sudo` is never called. When the batch install fails — one name unknown to this release makes apt install nothing — it retries one by one and names the failures.

### Self-update with re-exec
`_self_update()` hashes `olecharms.sh` and `packages.conf` before and after the pull (`checkout_pull()`: no prompts, stalled transfers time out, an interrupted rebase is aborted and conflict markers never stay in files olecharms runs or sources). If either changed, it `bash -n`-checks the new file and then `exec bash`s it (not the file directly, which would abort the update half-way on a checkout that lost its exec bit) so the rest of the install runs with updated code. The re-exec sets `OLECHARMS_RELAUNCHED=1`, which makes the new process skip self-update entirely — a mis-comparing hash can never loop — and is unset right away so it cannot reach shells started later.

### Dual scheduling (hook + cron)
Cleanup features can be scheduled via shell hooks (checked on every shell open, throttled by timestamp files) or via cron jobs. The hook approach works without a cron daemon and runs even on systems where cron isn't available.

### Recoverable cleanup by default
The downloads cleanup defaults to `auto`: on WSL, files on a Windows drive go to the Windows Recycle Bin, and on macOS to the Trash. Where there is no such trash (plain Linux, or a Windows drive whose bin is off) they go to a quarantine instead: a timestamped batch keeping their relative paths and an `.origin` file, in `~/.local/share/olecharms/quarantine` when that is on the same filesystem (a rename), else in a hidden `.olecharms-quarantine` next to the cleaned folder. Batches older than `downloads_cleanup_quarantine_days` are deleted by later runs — only timestamp-named dirs holding `.origin`, directly in a quarantine folder. `cleanup --restore` undoes a batch. Only `action=delete` deletes outright. Every run is logged file by file, and the config menu shows what the first run would remove before enabling.

The Recycle Bin is only trusted when it works: `win_bin_status()` asks Windows whether the drive's bin is on (per-volume `NukeOnDelete`, the `NoRecycleFiles` policy, fixed drive) and how big it is. When it is off, `auto` means delete and the preview says so in plain words. `SHFileOperation` under `NOCONFIRMATION` silently deletes whatever the bin cannot take, so the recycler skips (keeps) files bigger than the bin or on a drive without one, and logs them as `kept`.

### Deletion safety
Every destructive path has two independent guards:

| What deletes | First guard | Second guard |
|---|---|---|
| Downloads cleanup | `cleanup_real_dir()`: refuses `/`, home and anything holding it, the checkout and anything inside it, hidden folders of home, system folders, whole drives/volumes, `C:\Users\<name>` itself; selection needs both mtime and ctime older than N days (extracted or copied files keep an old mtime), skips git checkouts (and olecharms) and never follows symlinks | `cleanup_verify_list()` re-checks every path right before removal (regular file, not a symlink, strictly inside the folder, not in `.git` or a checkout); mass-removal brake: a scheduled run over 300 files, 10 GB or half the folder is held (`cleanup.held`, announced in new shells and by `doctor`) until confirmed by typing the count |
| Empty folders after a cleanup | only folders this run emptied (`rmdir`, which cannot remove anything else) | long-empty ones only when old by mtime and ctime, never under `.git` or a checkout |
| Paranoid mode | `purge_dir()` resolves the folder and refuses home, its parents and `/` (a symlinked undodir) | only vim's own names, one level deep: undo files (`*%*`), swap files (`*.s[a-w][a-z]`) — and swap files only while no vim runs |
| Plugins (`rm -rf`, `rsync --delete`, `checkout`) | `plugin_name_valid()`: a plain folder name | `fetch_pinned()` / `mirror_dir()` refuse any destination that is not a plugin folder directly under `bundle/`; a checkout with local changes is never moved to another version; Windows copies are pruned only when stamped |
| Self-update conflicts (`checkout_pull()`) | does nothing while a merge or rebase is in progress | resets a conflicted file only when git's autostash grew and holds that very file |
| Crontab | entries matched by marker | `crontab -r` only when every remaining line is olecharms' own |
| Quarantine expiry | only batches older than the configured days | `cleanup_quarantine_is_batch()`: a real dir named `YYYYMMDD-HHMMSS`, directly in a folder named `quarantine` or `.olecharms-quarantine`, holding `.origin` |
| Retiring unlisted plugins | only names olecharms recorded as its own clones | moved to `bundle_disabled`, never deleted; refused when most managed plugins would go at once (a packages.conf that lost entries) |
| `aliaslast` snapshot | basename `olecharms.*`, a real directory | removes only the five file names it writes, then `rmdir` |
| Zsh plugin clone that failed | plugin names are plain folder names | removes only the folder that very `git clone` created (it did not exist before) |
| Lines moved out of RC files (`secret import`) | only unindented `NAME=literal` lines whose name looks like a secret, re-read right before the edit | the edited file must keep its line count minus those lines and still parse (`bash -n` / `zsh -n`); the lines themselves land in the secrets file first |
| Old `olevimrc` copy in `~/.vimrc`, broken git helper, Windows Terminal font | only on a `y` in `doctor --fix`, after the doctor listed any line that is the user's own | a timestamped backup of the file first |
| `trash` | `trash_refusal()`: never `/`, anything holding home, the checkout, config or state, system locations, a drive, profile, home or volume, nor the quarantine itself | moves only (Recycle Bin, Trash, quarantine batch per folder with its `.origin`, unique names); what is still there afterwards is reported as not moved |
| Links in `~/.local/bin` | only links into an olecharms checkout's `bin/` (for names it ships) or the fd/bat shims | removed only when broken and pointing into this checkout's `bin/`, or a shim whose program is gone |
| `wt rm` | the path must be one of git's own worktrees of this repository | `git worktree remove` without `--force` (refuses modified or untracked files); `git branch -d`, never `-D` |
| `ssk unbind` / rebinding | only `includeIf` entries whose value is one of ssk's generated files | `--unset-all` with an anchored, escaped value pattern; the user's own entries stay |
| Agent instructions | the Claude rules file only when its first line is olecharms' marker; elsewhere only the marked block | text outside the markers is copied through unchanged; `settings.json` gets a backup and is refused when it is not valid JSON |
| mise download | a fresh `mktemp -d` | installed only after its SHA-256 matches the release's list and it runs; a mise installed some other way is never replaced |
| Install scripts | a fresh `mktemp -d`, removed after the run | https only, run from a complete file (never piped), with `sudo`/`doas` stand-ins that refuse |
| MacVim download | a fresh `mktemp -d`; the image is detached before cleanup | cleaned with `rmdir` and one `rm -f`, never `rm -rf` (it may still hold the mount); `~/Applications/MacVim.app` is only written when none exists and the app passes `codesign` and `spctl` |
| Links into mise's installs, `mvim` | only links whose target is in mise's `installs/` (for that command's name) or a `MacVim.app`'s `mvim` | a broken mise link is re-pointed at the version mise has, else removed; `mvim` removed only when broken |

### Windows side from WSL
Windows' gVim cannot follow WSL symlinks and should not depend on WSL running, so it gets copies: the plugins olecharms already cloned for the terminal vim (without `.git`), pathogen and `olevimrc.vim`. Copies are stamped so updates can remove what olecharms put there and never touch anything else. Fonts are installed per user (HKCU), which needs no admin rights.

### Non-destructive plugin management
When a plugin directory exists, isn't a git repo, and carries no `.olecharms-bundled` stamp — i.e. it is the user's own — it's moved to `~/.vim/bundle_disabled/` with a timestamp before re-cloning. Nothing is deleted.

### Editing RC files in place
RC files are rewritten with `write_file_contents()`, which follows symlinks and swaps the new content in by rename. Symlinked dotfiles (stow, chezmoi, a `~/dotfiles` checkout) keep pointing at the real file, permissions and ownership survive, and an interrupted run cannot leave a half-written `~/.bashrc` behind.

### Random host color theme
On first Oh My Zsh install, a random HSL color (bright, readable range) is generated via awk and embedded in the zsh theme. This gives each machine a unique prompt color for visual identification. The color is preserved across updates.

## File Markers

These marker strings are used for idempotent management of lines in shell RC files (`~/.bashrc`, `~/.bash_profile`, `~/.zshrc`):

| Marker | Purpose |
|---|---|
| `# olecharms managed hook - do not remove this line` | Shell hook for scheduled cleanups |
| `# olecharms shell commands - do not remove this line` | Shell command loader |
| `# olecharms PATH - do not remove this line` | `~/.local/bin` PATH entry |
| `# olecharms editor - do not remove this line` | EDITOR/VISUAL environment variable |
| `" olecharms managed config - do not remove this line` | Source line in `~/.vimrc` |
| `# olecharms managed aliases - edit with 'olecharms alias'` | Header of `~/.config/olecharms/aliases` |

Blocks are added with `append_block()` (one blank separator line, none when the file is new) and removed with `rc_strip_block()`, which also absorbs that separator so repeated install/remove cycles do not accumulate blank lines.

## Testing

`tests/run.sh` runs every suite (about 600 checks, 5 minutes, offline; each suite is stopped after 15 minutes); `tests/run.sh --full` adds `09-full-update` (about 50 more), which runs a real `olecharms update` twice and the Windows `vim.exe` on the result, so it needs WSL with Windows Vim and the network. `tests/run.sh 05 07` runs only the suites whose names start that way; `--keep` keeps the sandbox and logs (they are always kept when something fails). A suite can also run alone: `bash tests/05-deletion-safety.sh`.

| Suite | Covers |
|-------|--------|
| `01-reliability` | Cleanup through a symlinked folder, hook/cron scheduling, generated scripts, aliases (gawk and mawk), CRLF config, switchsshkey, loader in zsh and bash |
| `02-oh-my-zsh` | Loader order with oh-my-zsh, alias precedence, its pinned version and self-update (needs `~/.oh-my-zsh`, or `OLECHARMS_TEST_OMZ`; skipped otherwise) |
| `03-paranoid` | Paranoid mode: cleanup age, previews, Linux and Windows gVim traces, doctor |
| `04-aliases` | aliaslast, history parsing, global aliases through a bare git remote, interactive picker |
| `05-deletion-safety` | Every destructive path: refused folders, ctime, checkouts, symlinks, mass-removal brake, per-file checks |
| `06-sync-doctor-quarantine` | sync, doctor checkout checks, daily doctor, quarantine and restore, plugin retirement |
| `07-clipboard-doctor-fix` | olecharms-clip, copy/paste, terminal Vim, doctor repairs (git helpers, old ~/.vimrc copy, Windows Terminal font), `--fix` prompts |
| `08-shared-secrets-extras` | Shared settings, secrets, zsh extras, proxy variables, bootstrap (incl. socket stdin) |
| `10-reload` | Reloading the terminal: load time, stale detection, notice, the wrapper's offer in real zsh and bash |
| `11-utilities` | Links in `~/.local/bin` (names taken, shims, moved checkout, a broken link of yours), trash (backends, batches, restore, refusals), running/murder, tryna, timer, jsonformat, url, line, scratch, ctlogs (against a local stand-in for the API: paging, failures, a stuck cursor, ~/.curlrc, runs at the same time), canreach (local servers: every result, a worker that dies, Ctrl-C, the perl resolver, ~/.curlrc, big bodies, a refusing proxy, only what connected unless `--all`, staggered ports and no request after an answer, formats, saving, the CSV for Excel), thog (a fake trufflehog), lingo (a local server), the proxy variables (a local proxy), tempe, wt, zoxide/fzf/mise in the loader, mise install with checksum, tldr |
| `12-identities` | ssk: add/set/list, bind/which/unbind (your own includeIf kept), run (key, author, GH_TOKEN), test, the old switch and its ssh-agent warning, doctor |
| `13-agents-history-startup` | Agent instructions (Claude rules file, Codex block, refresh, off/on, a file of yours), Claude Code permission rules, history with secrets left out in real zsh and bash, paranoid wipe, startup time and `--profile` |
| `14-home-installs` | Without root: sudo that cannot be used, a Mac without Homebrew, non-Debian; tools installed with mise (links, upgrade, prune), npm (the prefix in `~/.npmrc`, yours or nvm's left alone, doctor's offer) and install scripts (from a file, without sudo, https only); the summary; mise on a Mac without Homebrew and without GitHub; MacVim (install with signature checks, `mvim`, doctor, paranoid) |
| `09-full-update` | `--full` only: full update twice, Windows gVim sync and real `vim.exe`, doctor, local conf, config migration, self-update stash |

**How they stay harmless** (`tests/lib/sandbox.sh`): each suite works on a copy of the checkout (without `.git` and `scripts/`) inside a temporary folder marked `.olecharms-test` — nothing is deleted outside a marked folder. `HOME`, `XDG_CONFIG_HOME` and the crontab (a fake one backed by a file, first on `PATH`) are the sandbox's; a fake `sudo` and a fake `npm` refuse, so no package is installed (nor anything into your nvm's folder), and mise's install script points at a file that does not exist; `OLECHARMS_*`, `GIT_*`, `MISE_*` and npm's config variables (and `NVM_DIR`) are cleared and the system git config ignored; Windows' gVim home is redirected into the sandbox (`OLECHARMS_WIN_VIM_HOME`), and `09-full-update` uses its own folder in the Windows temp dir, removed at the end. Like a real update, `09` installs the Powerline fonts for the Windows user if they are missing.

Notes for writing tests:
- A file's mtime can be back-dated but not its ctime, so cleanup tests set `OLECHARMS_TEST_IGNORE_CTIME=1`.
- `$SB/repo/lib.sh` is the script without its final `main` call: `bash -c "source '$SB/repo/lib.sh'; some_function"` tests one function.
- Generated scripts that delete things are checked for paths outside the sandbox before they are run.
- They need Linux or WSL (GNU coreutils, util-linux `script`) plus bash, zsh, vim, git, python3 and rsync; `run.sh` says what is missing.
