# Local Ollama agents

This workspace contains four independent Node.js agents plus one unified orchestrator for Ollama's `qwen2.5-coder:7b` model:

- `file-operations`: confined file and directory operations with an explicit absolute-path working-directory change.
- `unit-tester`: Node.js test generation, execution, stdout/stderr capture, iterative repair, and `TESTING.md` reporting.
- `web-coding`: public HTML/PDF research combined with confined project code inspection and editing.
- `git-operations`: confined Git status, history, branch, staging, commit, and safe synchronization operations.
- `orchestrator`: one shared conversation over all four specialist capabilities.

Each agent has its own `package.json`, README, and `src/` directory. Start Ollama first, then run `npm install` and `npm start` from the agent directory. All agents use Ollama's OpenAI-compatible chat-completions endpoint.

The default configuration is:

```sh
OLLAMA_BASE_URL=http://192.168.56.1:11434/v1
OLLAMA_MODEL=qwen2.5-coder:7b
```

For a different Ollama host, set both variables before starting an agent:

```sh
OLLAMA_BASE_URL=http://192.168.1.50:11434/v1 \
OLLAMA_MODEL=qwen2.5-coder:7b \
npm start
```

`OLLAMA_BASE_URL` should normally end with `/v1` because the agents use Ollama's OpenAI-compatible API.

All agents write timestamped diagnostics to stderr, including the agent name. Tool calls appear as lines such as `[2026-10-19T12:34:56.000Z] [file-operations] [TOOL] list_directory {"directory":"."}`; tool failures use the `ERROR` level.

The agents also support a Qwen/Ollama compatibility fallback: if the model returns a JSON object containing `name` and `arguments` as normal message content instead of a native tool call, the agent executes it as a tool request and logs it with the `TOOL` level.

To prevent mindless retries, an identical tool call that fails twice stops the current task with a diagnostic. Test-repair workflows remain bounded separately by their configured iteration limits.

## Backend and frontend coding agents

This repository also provides two reusable coding-agent roles:

- `backend`: backend services, APIs, databases, integrations, and backend tests.
- `frontend`: web interfaces, browser behavior, accessibility, responsive design, and client-side tests.

The shared Markdown role definitions in [`agents/backend.md`](agents/backend.md) and [`agents/frontend.md`](agents/frontend.md) are the source of truth. Native discovery files make each role selectable in supported tools:

| Tool | Backend | Frontend |
| --- | --- | --- |
| GitHub Copilot | `.github/agents/backend.agent.md` | `.github/agents/frontend.agent.md` |
| Claude Code | `.claude/agents/backend.md` | `.claude/agents/frontend.md` |
| Codex | `.codex/agents/backend.toml` | `.codex/agents/frontend.toml` |

Copilot and Claude use Markdown agent definitions. Codex currently discovers custom agents through TOML files; those files are generated with the full role instructions embedded. These vendor-specific files are generated copies, not live links: **editing a canonical Markdown file does not update any generated or installed file automatically.** Select the corresponding agent from the tool's agent picker or invoke it by its name (`backend` or `frontend`). These are coding personas for a target project, separate from the local Ollama agents and launcher described below.

### Install agents for your Windows user account

The canonical agent instructions live in `agents/backend.md` and
`agents/frontend.md`. Run the PowerShell installer from any working directory:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\path\to\ai-agents\scripts\install-agents.ps1"
```

By default, the script creates the required folders and installs complete agent
definitions into `%USERPROFILE%\.copilot\agents`, `%USERPROFILE%\.claude\agents`,
and `%USERPROFILE%\.codex\agents`. Copilot and Claude receive the Markdown
definitions; Codex receives TOML generated with the full Markdown instruction
body embedded in `developer_instructions`.

After editing either canonical file, rerun the installer to regenerate the
copies. The default `-Scope User` updates only the user-level copies; use
`-Scope Workspace` to update only the repository copies or `-Scope All` to
update both. Use `-WhatIf` to preview file and directory operations. To target
a different user profile (also useful for testing), pass `-UserProfileRoot`.
For example, to regenerate both user-level and repository workspace agents:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\path\to\ai-agents\scripts\install-agents.ps1" -Scope All
```

The installer intentionally generates vendor-specific formats from the two
canonical Markdown definitions. Edit `agents/backend.md` or
`agents/frontend.md`, then rerun the installer instead of hand-editing generated
copies. Choose the native agent in each tool after installing; restart or reload
the tool if its agent picker was already open.

### Delegate work to an agent

These are role-specific coding agents. Select one directly for focused work, or
name it explicitly when asking a primary agent to delegate:

```text
Use the backend agent to implement the new API endpoint, update its contract,
and run the relevant backend tests.
```

```text
Delegate the responsive settings-page changes to the frontend agent. Keep the
existing API contract unchanged.
```

- **Copilot:** open Copilot Chat in Agent mode and select **Backend** or
  **Frontend** from the agent dropdown. To delegate from another agent, ask it
  explicitly to use the named custom agent; delegation depends on the active
  Copilot experience supporting custom-agent handoffs.
- **Claude Code:** ask Claude to delegate to the `backend` or `frontend`
  subagent (for example, “Use the backend subagent to…”). The repository or
  user-level agent files must be discoverable by Claude Code.
- **Codex:** explicitly request delegation by agent name (for example,
  “Delegate this API change to the `backend` agent”). Codex treats custom
  agents as subagents, so a direct request to delegate is the clearest way to
  invoke one.

For work spanning both sides, ask for a coordinated split: have the backend
agent own server behavior and the API contract, then have the frontend agent
consume that contract. Review the combined changes and run integration checks
before considering the task complete.

## Launcher

The root `run-agents.sh` script sets the Ollama environment variables, runs `npm install` for the selected agent, and can launch one agent, the unified orchestrator, or all five processes. On Linux, make it executable once with `chmod +x run-agents.sh`. Run one agent directly with `./run-agents.sh web-coding`, use the unified session with `./run-agents.sh orchestrator`, or run all five interactively in separate `tmux` windows with `./run-agents.sh all`. In `all` mode, dependencies for all five packages are installed before the `tmux` session is created.
