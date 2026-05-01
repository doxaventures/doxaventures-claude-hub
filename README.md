# doxaventures-claude-hub

Central installer for Wayland's Claude Code agent and skill stack across all machines.

One command. Every agent, every skill, every workflow tool installed and ready to use in any project.

---

## What this repo does

This repo is **not** an agent collection itself. It's a thin installer that pulls from your existing source repos and lays everything out in the correct directories for Claude Code (and the Claude desktop app) to find them.

It manages three layers:

| Layer | Source repo | Installs to | Purpose |
|---|---|---|---|
| **Agents** | `doxaventures/.claude-agents` | `~/.claude/agents/` | 147 specialized subagents across 12 divisions (engineering, design, marketing, sales, finance, etc.) |
| **Skills** | `doxaventures/.claude-skills` | `~/.claude/skills/` | Reusable skill modules |
| **Workflow** | `doxaventures/.claude-gstack` | `~/.claude/skills/gstack/` | Garry Tan's gstack — slash commands for `/office-hours`, `/review`, `/qa`, `/ship`, etc. |

Project-specific agents (e.g., the petstore.com nine-agent pipeline) stay in their own project repos under `<project>/.claude/agents/` — they're not globalized here.

---

## Repos that are intentionally NOT installed

These were audited and excluded from this hub. They remain on GitHub as reference only.

| Repo | Why excluded |
|---|---|
| `.claude-awesome-claude-code-subagents` | Reference list. Content overlaps with `.claude-agents`. |
| `.claude-awesome-claude-code` | Reference list of community resources. |
| `.claude-learn-claude-code` | Tutorial material, not installable agents. |
| `-.claude-everything-claude-code` | Likely typo'd duplicate (note leading dash). |
| `Claude-agents-agency-agents` | Duplicate of `.claude-agents` (older copy). |
| `.claude` | Personal config backup — handle manually if needed. |

**Recommendation:** Archive these on GitHub (Settings → Archive this repository) so they stop cluttering your active repo list but remain readable.

---

## Install — Windows (PowerShell)

```powershell
# Clone the hub
git clone https://github.com/doxaventures/doxaventures-claude-hub.git
cd doxaventures-claude-hub

# Run the installer
.\install.ps1
```

The script will:
1. Check for `git` (required) and warn about Git Bash if missing (needed by Claude Code itself, not by this installer).
2. Create `~\.claude\agents\` and `~\.claude\skills\` if they don't exist.
3. Clone or update each source repo into a cache directory.
4. Copy or link the agents/skills into the right places.
5. Run gstack's own `setup` script.
6. Print a summary of what was installed.

---

## Install — macOS / Linux (Bash)

```bash
git clone https://github.com/doxaventures/doxaventures-claude-hub.git
cd doxaventures-claude-hub
chmod +x install.sh
./install.sh
```

Same behavior as the Windows version.

---

## Update

When you push changes to any of the source repos, run:

**Windows:**
```powershell
.\update.ps1
```

**macOS / Linux:**
```bash
./update.sh
```

This pulls latest from each source repo and re-syncs the install directories.

---

## Uninstall

**Windows:**
```powershell
.\uninstall.ps1
```

**macOS / Linux:**
```bash
./uninstall.sh
```

Removes everything this hub installed. Your project-specific `.claude/` folders are not touched.

---

## Configuration

Edit `sources.conf` to add, remove, or pin specific source repos. Format:

```
# type | name | url | branch
agents | claude-agents | https://github.com/doxaventures/.claude-agents.git | main
skills | claude-skills | https://github.com/doxaventures/.claude-skills.git | main
gstack | claude-gstack | https://github.com/doxaventures/.claude-gstack.git | main
```

Lines starting with `#` are comments and ignored.

---

## Where things live after install

```
~/.claude/
├── agents/                ← all 147 agents from .claude-agents
│   ├── engineering/
│   ├── design/
│   ├── marketing/
│   ├── sales/
│   ├── finance/
│   └── ... (12 divisions total)
└── skills/
    ├── gstack/            ← Garry Tan's workflow system
    └── [other skills]/    ← from .claude-skills
```

On Windows this maps to `C:\Users\<you>\.claude\` (PowerShell expands `~` correctly).

---

## Per-machine workflow

**New machine:**
```
git clone https://github.com/doxaventures/doxaventures-claude-hub.git
cd doxaventures-claude-hub
.\install.ps1   # or ./install.sh on Mac
```

**Daily use:** Just open Claude Code in any project. All agents are available globally.

**After updating any source repo:**
```
.\update.ps1
```

---

## License

MIT — same as the source repos.
