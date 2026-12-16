#!/bin/sh
# Reopen each Claude Code conversation after tmux-resurrect restores the panes.
#   claude-resume.sh save   resurrect hook: note the conversation of each pane
#   claude-resume.sh        typed by resurrect into a restored claude pane
# agent-state.sh keeps the conversation of a pane in @claude_session.
map=~/.tmux/claude-sessions

if [ "$1" = save ]; then
  tmux list-panes -a -f '#{@claude_session}' -F '#{@claude_session} #S:#I.#P' > "$map"
  exit
fi

# resurrect puts the pane back at the same session:window.pane
pane=$(tmux display -p -t "$TMUX_PANE" '#S:#I.#P')
id=$(awk -v pane="$pane" 'substr($0, length($1) + 2) == pane { print $1 }' "$map")
if [ -n "$id" ]; then exec claude --resume "$id"; fi
exec claude --continue
