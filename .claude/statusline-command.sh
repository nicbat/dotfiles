#!/usr/bin/env bash
# Claude Code status line script

input=$(cat)

# --- ANSI color codes ---
RESET='\033[0m'
BOLD='\033[1m'
DIM='\033[2m'
CYAN='\033[36m'
YELLOW='\033[33m'
GREEN='\033[32m'
BLUE='\033[34m'
MAGENTA='\033[35m'

SEP="${DIM} | ${RESET}"

# --- Prefix: [user@host dir] ---
prefix="${BOLD}${CYAN}[$(whoami)@$(hostname -s) $(basename "$(pwd)")]${RESET}"

# --- Model ---
model_raw=$(echo "$input" | jq -r '.model.display_name // empty')
if [ -n "$model_raw" ]; then
  model="${YELLOW}${model_raw}${RESET}"
else
  model=""
fi

# --- Context usage ---
used_pct=$(echo "$input" | jq -r '.context_window.used_percentage // empty')
if [ -n "$used_pct" ]; then
  ctx_str="${DIM}ctx:${RESET}${GREEN}$(printf '%.0f' "$used_pct")%${RESET}"
else
  ctx_str=""
fi

# --- Rate limits ---
five_pct=$(echo "$input" | jq -r '.rate_limits.five_hour.used_percentage // empty')
if [ -n "$five_pct" ]; then
  five_str="${DIM}5h:${RESET}${CYAN}$(printf '%.0f' "$five_pct")%${RESET}"
else
  five_str=""
fi

wk_pct=$(echo "$input" | jq -r '.rate_limits.seven_day.used_percentage // empty')
if [ -n "$wk_pct" ]; then
  wk_str="${DIM}wk:${RESET}${CYAN}$(printf '%.0f' "$wk_pct")%${RESET}"
else
  wk_str=""
fi

# --- Assemble ---
parts=("$prefix")
[ -n "$model" ]    && parts+=("$model")
[ -n "$ctx_str" ]  && parts+=("$ctx_str")
[ -n "$five_str" ] && parts+=("$five_str")
[ -n "$wk_str" ]   && parts+=("$wk_str")

printf '%b' "${parts[0]}"
for part in "${parts[@]:1}"; do
  printf '%b%b' "$SEP" "$part"
done
printf '%b\n' "$RESET"
