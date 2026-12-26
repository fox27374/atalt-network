#!/bin/bash
# Statusline wrapper: saves rate-limit usage for /work-issues, then renders the caveman statusline.
input=$(cat)
rl=$(jq -c '.rate_limits // empty' <<<"$input" 2>/dev/null)
[ -n "$rl" ] && jq -nc --argjson rl "$rl" --arg ts "$(date +%s)" '{ts: ($ts|tonumber), rate_limits: $rl}' \
  > ~/.claude/usage.json.tmp && mv ~/.claude/usage.json.tmp ~/.claude/usage.json
# Glob, not a fixed path: the plugin cache dir name changes on caveman updates.
cave=$(ls -d ~/.claude/plugins/cache/caveman/caveman/*/src/hooks/caveman-statusline.sh 2>/dev/null | tail -1)
[ -n "$cave" ] && bash "$cave" <<<"$input"
