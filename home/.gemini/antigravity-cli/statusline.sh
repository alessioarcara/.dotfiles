#!/bin/sh
# Antigravity CLI status line: caches the Gemini plan usage for tmux, prints nothing.
cache="$HOME/.cache/antigravity-usage.json"
jq -ce '
  def window: if . == null then null else
    {used_percentage: ((1 - (.remaining_fraction // 0)) * 100), resets_at: (.reset_time | fromdate)} end;
  .quota // empty | {five_hour: (.["gemini-5h"] | window), seven_day: (.["gemini-weekly"] | window)}
' >"$cache.tmp" 2>/dev/null && mv "$cache.tmp" "$cache"
rm -f "$cache.tmp"
