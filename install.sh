#!/usr/bin/env bash
# doxaventures-claude-hub — install all configured Claude Code agents and skills.
# Usage:
#   ./install.sh                # normal install
#   ./install.sh --dry-run      # show what would happen
#   ./install.sh --force        # overwrite without prompting (default behavior is overwrite anyway)

set -euo pipefail

DRY_RUN=0
for arg in "$@"; do
    case "$arg" in
        --dry-run) DRY_RUN=1 ;;
        --force)   : ;;  # accepted for parity with PowerShell version
        -h|--help)
            grep '^#' "$0" | sed 's/^# \{0,1\}//'
            exit 0
            ;;
        *) echo "unknown arg: $arg" >&2; exit 1 ;;
    esac
done

HUB_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SOURCES_FILE="$HUB_ROOT/sources.conf"
CACHE_DIR="$HUB_ROOT/.cache"
CLAUDE_HOME="$HOME/.claude"
AGENTS_DIR="$CLAUDE_HOME/agents"
SKILLS_DIR="$CLAUDE_HOME/skills"
LOG_FILE="$HUB_ROOT/install.log"

c_cyan='\033[0;36m'; c_green='\033[0;32m'; c_yellow='\033[0;33m'; c_red='\033[0;31m'; c_off='\033[0m'

step() { printf "${c_cyan}==> %s${c_off}\n" "$*"; }
ok()   { printf "    ${c_green}[ok]${c_off} %s\n" "$*"; }
warn() { printf "    ${c_yellow}[!]${c_off}  %s\n" "$*"; }
err()  { printf "    ${c_red}[x]${c_off}  %s\n" "$*"; }

log() { printf "%s  %s\n" "$(date -u +%FT%TZ)" "$*" >> "$LOG_FILE"; }

run() {
    log "$*"
    if [[ $DRY_RUN -eq 1 ]]; then
        printf "    [dry-run] %s\n" "$*"
    else
        eval "$@"
    fi
}

# preflight
step "doxaventures-claude-hub installer"
echo "    log: $LOG_FILE"
echo

if ! command -v git >/dev/null 2>&1; then
    err "git not found on PATH. Install git first."
    exit 1
fi
ok "git found: $(git --version)"

[[ -f "$SOURCES_FILE" ]] || { err "sources.conf not found at $SOURCES_FILE"; exit 1; }

step "Preparing directories"
for d in "$CLAUDE_HOME" "$AGENTS_DIR" "$SKILLS_DIR" "$CACHE_DIR"; do
    if [[ ! -d "$d" ]]; then
        run "mkdir -p \"$d\""
        ok "created $d"
    else
        ok "exists  $d"
    fi
done

# read sources into arrays
TYPES=(); NAMES=(); URLS=(); BRANCHES=()
while IFS= read -r line; do
    # strip whitespace; skip blanks and comments
    trimmed="$(echo "$line" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')"
    [[ -z "$trimmed" || "$trimmed" =~ ^# ]] && continue
    IFS='|' read -r t n u b <<< "$trimmed"
    if [[ -z "${t:-}" || -z "${n:-}" || -z "${u:-}" || -z "${b:-}" ]]; then
        warn "skipping malformed line: $trimmed"
        continue
    fi
    TYPES+=("$(echo "$t" | xargs)")
    NAMES+=("$(echo "$n" | xargs)")
    URLS+=("$(echo "$u" | xargs)")
    BRANCHES+=("$(echo "$b" | xargs)")
done < "$SOURCES_FILE"

count=${#NAMES[@]}
[[ $count -gt 0 ]] || { err "no sources configured"; exit 1; }
step "Found $count source(s) to process"
for i in $(seq 0 $((count-1))); do
    printf "    %-8s %-20s %s (%s)\n" "${TYPES[$i]}" "${NAMES[$i]}" "${URLS[$i]}" "${BRANCHES[$i]}"
done
echo

INSTALLED=(); SKIPPED=()

for i in $(seq 0 $((count-1))); do
    type="${TYPES[$i]}"
    name="${NAMES[$i]}"
    url="${URLS[$i]}"
    branch="${BRANCHES[$i]}"
    repo_cache="$CACHE_DIR/$name"

    step "[$type] $name"

    if [[ -d "$repo_cache/.git" ]]; then
        run "(cd \"$repo_cache\" && git fetch --quiet origin \"$branch\" && git reset --hard \"origin/$branch\" --quiet)"
        ok "updated cache"
    else
        run "git clone --depth 1 --branch \"$branch\" \"$url\" \"$repo_cache\""
        if [[ $DRY_RUN -eq 0 && ! -d "$repo_cache" ]]; then
            err "clone failed for $name"
            SKIPPED+=("$name")
            continue
        fi
        ok "cloned"
    fi

    case "$type" in
        agents)
            # copy every .md preserving subdirs, skipping repo-level docs
            copied=0
            while IFS= read -r -d '' f; do
                rel="${f#"$repo_cache"/}"
                top="${rel%%/*}"
                case "$top" in
                    README.md|LICENSE|LICENSE.md|CONTRIBUTING.md|CONTRIBUTING_zh-CN.md|SECURITY.md|CHANGELOG.md) continue ;;
                    .git|.github|examples|scripts|integrations) continue ;;
                esac
                dest="$AGENTS_DIR/$rel"
                run "mkdir -p \"$(dirname "$dest")\""
                run "cp -f \"$f\" \"$dest\""
                copied=$((copied+1))
            done < <(find "$repo_cache" -type f -name '*.md' -print0)
            ok "installed $copied agent file(s) to $AGENTS_DIR"
            INSTALLED+=("$name ($copied agents)")
            ;;
        skills)
            copied=0
            for d in "$repo_cache"/*/; do
                [[ -d "$d" ]] || continue
                base="$(basename "$d")"
                [[ "$base" == ".git" || "$base" == ".github" ]] && continue
                dest="$SKILLS_DIR/$base"
                run "rm -rf \"$dest\""
                run "cp -R \"$d\" \"$dest\""
                copied=$((copied+1))
            done
            ok "installed $copied skill(s) to $SKILLS_DIR"
            INSTALLED+=("$name ($copied skills)")
            ;;
        gstack)
            gstack_dest="$SKILLS_DIR/gstack"
            run "rm -rf \"$gstack_dest\""
            run "cp -R \"$repo_cache\" \"$gstack_dest\""
            if [[ -f "$gstack_dest/setup" ]]; then
                ok "running gstack ./setup"
                run "(cd \"$gstack_dest\" && bash ./setup)"
            else
                warn "gstack repo has no ./setup script — skipping"
            fi
            INSTALLED+=("gstack")
            ;;
        *)
            warn "unknown source type '$type' for $name — skipping"
            SKIPPED+=("$name")
            ;;
    esac
    echo
done

step "Summary"
if [[ ${#INSTALLED[@]} -gt 0 ]]; then
    printf "${c_green}Installed:${c_off}\n"
    for x in "${INSTALLED[@]}"; do echo "  - $x"; done
fi
if [[ ${#SKIPPED[@]} -gt 0 ]]; then
    printf "${c_yellow}Skipped:${c_off}\n"
    for x in "${SKIPPED[@]}"; do echo "  - $x"; done
fi
echo
echo "Agents installed under: $AGENTS_DIR"
echo "Skills installed under: $SKILLS_DIR"
echo "Cache (safe to delete): $CACHE_DIR"
echo
printf "${c_cyan}Open Claude Code in any project and the agents will be available globally.${c_off}\n"
