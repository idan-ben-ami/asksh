# asksh

> AI-powered command generation for your terminal. Any LLM provider.

Type what you want in plain English, press **Ctrl+O**, pick from suggestions.

Works with **Azure OpenAI**, **OpenAI**, **Ollama** (local/free), or any OpenAI-compatible API.

<!-- TODO: Add demo GIF here -->
<!-- ![asksh demo](./demo.gif) -->

## Why asksh?

Other tools lock you into OpenAI. asksh is **provider-agnostic** — use whatever LLM you have access to, including free local models via Ollama.

| Feature | asksh | zsh-ai-commands |
|---------|-------|-----------------|
| Azure OpenAI | ✅ | ❌ |
| OpenAI | ✅ | ✅ |
| Ollama (local) | ✅ | ❌ |
| Custom endpoints | ✅ | ❌ |
| OS-aware prompts | ✅ | ❌ |
| Context files | ✅ | ❌ |
| Configurable auth | ✅ | ❌ |
| fzf picker | ✅ | ✅ |
| Flag explanations | ✅ | ✅ |

## Install

### Oh My Zsh

```bash
git clone https://github.com/idan-ben-ami/asksh.git ${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/asksh
```

Add to your `.zshrc`:

```zsh
plugins=(... asksh)
```

### Zinit

```zsh
zinit light idan-ben-ami/asksh
```

### Antidote

```
idan-ben-ami/asksh
```

### Manual

```bash
git clone https://github.com/idan-ben-ami/asksh.git ~/.asksh
echo 'source ~/.asksh/asksh.zsh' >> ~/.zshrc
```

## Configuration

Add to `~/.zshrc` (or `~/.zshrc.secrets` for API keys):

### Azure OpenAI

```zsh
export ASKSH_PROVIDER="azure"
export ASKSH_API_URL="https://YOUR_RESOURCE.openai.azure.com/openai/deployments/YOUR_DEPLOYMENT/chat/completions?api-version=2024-10-21"
export ASKSH_API_KEY="your-azure-key"
```

### OpenAI

```zsh
export ASKSH_PROVIDER="openai"
export ASKSH_API_KEY="sk-..."
```

### Ollama (local, free)

```zsh
export ASKSH_PROVIDER="ollama"
# Optional: export ASKSH_MODEL="llama3.1"
```

No API key needed — just have [Ollama](https://ollama.ai) running.

### Custom endpoint

Any OpenAI-compatible API:

```zsh
export ASKSH_API_URL="https://my-proxy.com/v1/chat/completions"
export ASKSH_API_KEY="my-key"
```

### Options

| Variable | Default | Description |
|----------|---------|-------------|
| `ASKSH_API_URL` | per provider | Chat completions endpoint |
| `ASKSH_API_KEY` | — | API key (not needed for Ollama) |
| `ASKSH_PROVIDER` | auto-detected | `azure`, `openai`, `ollama`, or omit |
| `ASKSH_MODEL` | `gpt-4.1-mini` | Model or deployment name |
| `ASKSH_HOTKEY` | `^o` (Ctrl+O) | Trigger keybinding |
| `ASKSH_SUGGESTIONS` | `5` | Number of command suggestions |
| `ASKSH_CONTEXT_FILE` | `~/.config/asksh/context.md` | Global context file path |

## Context files

asksh can load extra context to personalize suggestions. Two sources, both optional:

### Global context (`~/.config/asksh/context.md`)

Your preferences that apply everywhere:

```markdown
I prefer eza over ls, bat over cat, fd over find.
I use docker compose v2 (not docker-compose).
I use uv for Python, not pip.
Package manager is brew on macOS.
```

### Per-project context (`.asksh.md`)

Drop a `.asksh.md` in any project root with project-specific hints:

```markdown
This is a FastAPI project using alembic for migrations.
Run tests with: uv run pytest
Database is PostgreSQL on port 5433.
Use docker compose for local services.
```

When both exist, they're combined — global preferences + project context.

## Requirements

- [fzf](https://github.com/junegunn/fzf)
- [jq](https://github.com/jqlang/jq)
- curl

## How it works

1. You type a natural language description (e.g., `find all large files over 100MB`)
2. Press **Ctrl+O**
3. asksh sends your description to the configured LLM
4. You pick from suggestions in an fzf popup with flag explanations
5. The selected command is placed in your terminal — review and press Enter to run

## License

MIT
