#!/usr/bin/env bash
# Remove everything installed by doxaventures-claude-hub.
set -euo pipefail

CLAUDE_HOME="$HOME/.claude"
AGENTS_DIR="$CLAUDE_HOME/agents"
SKILLS_DIR="$CLAUDE_HOME/skills"
CACHE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/.cache"

echo "This will remove:"
echo "  $AGENTS_DIR"
echo "  $SKILLS_DIR"
echo "  $CACHE_DIR"
echo
echo "Project-local .claude/ folders inside your project repos will NOT be touched."
echo

if [[ "${1:-}" != "--force" ]]; then
    read -r -p "Type 'yes' to confirm: " resp
    [[ "$resp" == "yes" ]] || { echo "Aborted."; exit 0; }
fi

for d in "$AGENTS_DIR" "$SKILLS_DIR" "$CACHE_DIR"; do
    if [[ -d "$d" ]]; then
        echo "removing $d ..."
        rm -rf "$d"
    fi
done

echo "Done."
echo "Note: $CLAUDE_HOME itself was left in place in case you have other config there."
