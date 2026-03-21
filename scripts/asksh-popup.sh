#!/usr/bin/env bash
# asksh-popup.sh — Floating AI command generation for tmux
# Called from tmux display-popup. Sends selected command to the originating pane.

set -euo pipefail

# --- Config (passed via environment) ----------------------------------------

API_URL="${ASKSH_API_URL:?ASKSH_API_URL not set}"
API_KEY="${ASKSH_API_KEY:-}"
PROVIDER="${ASKSH_PROVIDER:-}"
MODEL="${ASKSH_MODEL:-gpt-4.1-mini}"
SUGGESTIONS="${ASKSH_SUGGESTIONS:-5}"
CONTEXT_FILE="${ASKSH_CONTEXT_FILE:-$HOME/.config/asksh/context.md}"
PANE_PATH="${1:-$HOME}"
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/asksh"
mkdir -p "$CACHE_DIR"

# --- Auth header -------------------------------------------------------------

auth_header() {
  case "$PROVIDER" in
    azure)  echo "api-key: $API_KEY" ;;
    ollama) echo "Authorization: Bearer unused" ;;
    *)      echo "Authorization: Bearer $API_KEY" ;;
  esac
}

# --- OS detection ------------------------------------------------------------

os_context() {
  local os="macOS"
  [[ "$(uname)" == "Linux" ]] && os="Linux"
  echo "zsh on $os"
}

# --- Load context files ------------------------------------------------------

load_context() {
  local ctx=""

  if [[ -f "$CONTEXT_FILE" ]]; then
    ctx=$(cat "$CONTEXT_FILE")
  fi

  if [[ -f "$PANE_PATH/.asksh.md" ]]; then
    [[ -n "$ctx" ]] && ctx="$ctx"$'\n'
    ctx="${ctx}$(cat "$PANE_PATH/.asksh.md")"
  fi

  echo "$ctx"
}

# --- Get user input (ESC or empty Enter to exit) ----------------------------

printf "\033[1;36m❯ \033[0m"

query=""
while IFS= read -r -s -n 1 char; do
  if [[ "$char" == $'\e' ]]; then
    # Distinguish standalone ESC from escape sequences (arrow keys, etc.)
    if IFS= read -r -s -n 1 -t 0.1 next_char; then
      # Escape sequence — consume remaining char and ignore
      [[ "$next_char" == "[" ]] && IFS= read -r -s -n 1 -t 0.1 _
      continue
    fi
    # Standalone ESC — exit
    exit 0
  elif [[ -z "$char" ]]; then
    # Enter key
    break
  elif [[ "$char" == $'\x7f' || "$char" == $'\b' ]]; then
    # Backspace
    if [[ -n "$query" ]]; then
      query="${query%?}"
      printf '\b \b'
    fi
  else
    query+="$char"
    printf '%s' "$char"
  fi
done

if [[ -z "$query" ]]; then
  exit 0
fi

printf "\n"

# --- Check cache -------------------------------------------------------------

cache_key=$(echo "$query" | md5sum 2>/dev/null || md5 -q 2>/dev/null <<< "$query")
cache_key="${cache_key%% *}"
cache_file="$CACHE_DIR/$cache_key"

if [[ -f "$cache_file" ]]; then
  response=$(cat "$cache_file")
else

printf "\033[2m  thinking...\033[0m"

# --- Build and call API ------------------------------------------------------

n="$SUGGESTIONS"
os_ctx="$(os_context)"
user_context="$(load_context)"

system_prompt="You generate $n different shell commands for $os_ctx. Rules:
- Output EXACTLY $n lines, one command per line
- Each line format: the command ## concise flag explanations separated by semicolons
- No markdown, no numbering, no backticks, no extra text
- Commands must be valid for $os_ctx"

if [[ -n "$user_context" ]]; then
  system_prompt="$system_prompt

User preferences and context:
$user_context"
fi

example_q="list files sorted by size descending"
example_a='ls -lSr ## -l long listing; -S sort by size; -r reverse order
du -sh * | sort -rh ## -s summarize; -h human readable; sort -rh reverse human numeric
find . -maxdepth 1 -exec ls -s {} + | sort -rn ## -maxdepth 1 current dir only; -s show size; -rn reverse numeric
eza -lrs size ## -l long; -r reverse; -s sort by size
stat -f "%z %N" * | sort -rn ## %z file size; %N file name; -rn reverse numeric'

body=$(jq -cn \
  --arg model "$MODEL" \
  --arg system "$system_prompt" \
  --arg eq "$example_q" \
  --arg ea "$example_a" \
  --arg query "$query" \
  '{
    model: $model,
    max_tokens: 1024,
    temperature: 0.8,
    messages: [
      { role: "system", content: $system },
      { role: "user", content: $eq },
      { role: "assistant", content: $ea },
      { role: "user", content: $query }
    ]
  }')

raw_response=$(curl -sS --max-time 15 "$API_URL" \
  -H "Content-Type: application/json" \
  -H "$(auth_header)" \
  -d "$body" 2>/dev/null) || {
  printf "\r\033[2K\033[31m  request failed — check your connection\033[0m\n"
  read -r -n 1
  exit 1
}

response=$(echo "$raw_response" | jq -r '.choices[0].message.content // empty' 2>/dev/null)

if [[ -z "$response" ]]; then
  err=$(echo "$raw_response" | jq -r '.error.message // .error.code // empty' 2>/dev/null)
  printf "\r\033[2K\033[31m  API error: %s\033[0m\n" "${err:-unknown error}"
  read -r -n 1
  exit 1
fi

# Strip markdown fences
response=$(echo "$response" | sed '/^```/d' | sed '/^[[:space:]]*$/d')

# Write to cache
echo "$response" > "$cache_file"

fi  # end cache check

# Parse commands and explanations
commands=$(echo "$response" | sed 's/ *##.*$//')
explanations=$(echo "$response" | awk -F ' *## *' '{print ($2 ? $2 : "")}')

# fzf picker
export _ASKSH_EXPLANATIONS="$explanations"

printf "\r\033[2K"
selected=$(echo "$commands" | fzf \
  --reverse \
  --height=100% \
  --header="⚡ pick a command (ESC to cancel)" \
  --preview-window=down:3:wrap \
  --preview='echo "$_ASKSH_EXPLANATIONS" | sed -n "$(({n}+1))p" | sed "s/ *; */\n/g"') || exit 0

# Write selected command to temp file (zsh widget reads it after popup closes)
selected="${selected%$'\n'}"
if [[ -n "$selected" ]]; then
  echo -n "$selected" > "$CACHE_DIR/.selection"

  # Log to history
  echo "$(date -Iseconds)	$query	$selected" >> "$CACHE_DIR/history.tsv"
else
  rm -f "$CACHE_DIR/.selection"
fi
