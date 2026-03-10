#!/bin/zsh
# asksh — Provider-agnostic AI command generation for your terminal
# https://github.com/idan-ben-ami/asksh
#
# Usage: press Ctrl+O (or your hotkey) to open the asksh popup.
#
# ============================================================================
# Configuration (set in ~/.zshrc or ~/.zshrc.secrets)
# ============================================================================
#
#   ASKSH_API_KEY        - Your API key (required unless using Ollama)
#   ASKSH_API_URL        - Chat completions endpoint (required unless using a preset)
#   ASKSH_PROVIDER       - Preset: "azure", "openai", "ollama" (optional, auto-detected)
#   ASKSH_MODEL          - Model or deployment name (default: gpt-4.1-mini)
#   ASKSH_HOTKEY         - Keybinding (default: ^o / Ctrl+O)
#   ASKSH_SUGGESTIONS    - Number of suggestions (default: 5)
#   ASKSH_CONTEXT_FILE   - Global context file (default: ~/.config/asksh/context.md)
#
# --- Context files ---
#
# asksh loads context from two sources (both optional):
#   1. Global: ~/.config/asksh/context.md (or ASKSH_CONTEXT_FILE)
#   2. Per-project: .asksh.md in the current directory
#
# --- Provider presets ---
#
# Azure OpenAI:
#   export ASKSH_PROVIDER="azure"
#   export ASKSH_API_URL="https://RESOURCE.openai.azure.com/openai/deployments/DEPLOYMENT/chat/completions?api-version=2024-10-21"
#   export ASKSH_API_KEY="your-azure-key"
#
# OpenAI:
#   export ASKSH_PROVIDER="openai"
#   export ASKSH_API_KEY="sk-..."
#
# Ollama (local, no key needed):
#   export ASKSH_PROVIDER="ollama"
#   export ASKSH_MODEL="llama3.1"
#
# ============================================================================

# --- Preflight checks -------------------------------------------------------

(( ! $+commands[fzf] )) && { echo "asksh: fzf is required but not found."; return }
(( ! $+commands[curl] )) && { echo "asksh: curl is required but not found."; return }
(( ! $+commands[jq] )) && { echo "asksh: jq is required but not found."; return }

# --- Defaults & provider detection ------------------------------------------

: ${ASKSH_HOTKEY:='^o'}
: ${ASKSH_SUGGESTIONS:=5}
: ${ASKSH_PROVIDER:=}
: ${ASKSH_CONTEXT_FILE:=$HOME/.config/asksh/context.md}

# Auto-detect provider from URL if not set
if [[ -z "$ASKSH_PROVIDER" && -n "$ASKSH_API_URL" ]]; then
  case "$ASKSH_API_URL" in
    *openai.azure.com*) ASKSH_PROVIDER="azure" ;;
    *api.openai.com*)   ASKSH_PROVIDER="openai" ;;
    *localhost*|*127.0.0.1*) ASKSH_PROVIDER="ollama" ;;
  esac
fi

# Apply provider presets
case "$ASKSH_PROVIDER" in
  azure)
    : ${ASKSH_MODEL:=gpt-4.1-mini}
    ;;
  openai)
    : ${ASKSH_API_URL:=https://api.openai.com/v1/chat/completions}
    : ${ASKSH_MODEL:=gpt-4.1-mini}
    ;;
  ollama)
    : ${ASKSH_API_URL:=http://localhost:11434/v1/chat/completions}
    : ${ASKSH_MODEL:=llama3.1}
    ;;
  *)
    : ${ASKSH_MODEL:=gpt-4.1-mini}
    ;;
esac

# Validate required config
if [[ -z "$ASKSH_API_URL" ]]; then
  echo "asksh: ASKSH_API_URL or ASKSH_PROVIDER not set. Plugin not loaded."
  echo "asksh: See https://github.com/idan-ben-ami/asksh#configuration"
  return
fi

if [[ "$ASKSH_PROVIDER" != "ollama" && -z "$ASKSH_API_KEY" ]]; then
  echo "asksh: ASKSH_API_KEY not set (required for provider: ${ASKSH_PROVIDER:-custom}). Plugin not loaded."
  return
fi

# --- Resolve plugin directory ------------------------------------------------

ASKSH_DIR="${0:A:h}"

# --- Export config for the popup script --------------------------------------

export ASKSH_API_URL ASKSH_API_KEY ASKSH_PROVIDER ASKSH_MODEL
export ASKSH_SUGGESTIONS ASKSH_CONTEXT_FILE

# --- Widget: opens tmux popup ------------------------------------------------

_asksh_popup() {
  if [[ -z "$TMUX" ]]; then
    zle -M "asksh: tmux is required for the popup UI"
    return 1
  fi

  local pane_path selection_file
  pane_path=$(tmux display-message -p '#{pane_current_path}')
  selection_file="${XDG_CACHE_HOME:-$HOME/.cache}/asksh/.selection"

  rm -f "$selection_file"

  tmux display-popup \
    -w 80% -h 40% -y S \
    -e "ASKSH_API_URL=$ASKSH_API_URL" \
    -e "ASKSH_API_KEY=$ASKSH_API_KEY" \
    -e "ASKSH_PROVIDER=$ASKSH_PROVIDER" \
    -e "ASKSH_MODEL=$ASKSH_MODEL" \
    -e "ASKSH_SUGGESTIONS=$ASKSH_SUGGESTIONS" \
    -e "ASKSH_CONTEXT_FILE=$ASKSH_CONTEXT_FILE" \
    -E "bash '$ASKSH_DIR/scripts/asksh-popup.sh' '$pane_path'"

  # Read selection after popup closes
  if [[ -f "$selection_file" ]]; then
    BUFFER=$(cat "$selection_file")
    CURSOR=$#BUFFER
    rm -f "$selection_file"
  fi

  zle -R
}

zle -N _asksh_popup
bindkey "$ASKSH_HOTKEY" _asksh_popup
