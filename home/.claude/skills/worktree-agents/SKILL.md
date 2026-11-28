---
name: worktree-agents
description: Starts and watches other coding agents (Claude Code or Codex) from inside the user's tmux, each in its own git worktree and its own tmux window, using the user's `wt` command and the agent-state badges on the window tabs. Use it whenever the user asks to hand a task to another agent, run several agents in parallel, try the same task with more than one agent, get a second opinion from Codex, open a worktree for a task, or asks what the other agents are doing, or whether one has finished ("lancia un agente", "fallo fare a codex", "apri un worktree", "in parallelo", "a che punto sono gli agenti"). Also use it before running `git worktree add` or `tmux new-window` by hand for an agent — `wt` already does both the way the user expects.
---

# Agents in worktrees

The user runs coding agents side by side in tmux: one window per agent, the agent on the left
and a shell in its worktree on the right. The tab of each window shows the agent's state and
the user gets a desktop notification when one needs them. Agents you start through this
interface show up there like the ones the user starts, so the user can watch, answer or take
over any of them. Agents started any other way are invisible to the user, which is the reason
to go through `wt`. Steering them is the user's job: you start them, watch them and collect
the result.

## When this is the right tool

Use it when the user asks for it, or when a task splits into pieces that are independent, long,
and need their own checkout (two refactors touching the same files, the same task tried three
ways, a Codex review of your branch). Each agent is a full session on the user's plan, so say
what you are about to start and why before starting more than one.

For a quick search or a question about the code, your own subagents are cheaper and need no
worktree.

It only works inside tmux. Check first, because outside tmux `wt` runs the agent in the
foreground and your shell call never returns:

```bash
[ -n "$TMUX" ] && echo in tmux || echo not in tmux
```

## Start an agent

```bash
wt -d fix-loader "fix the flaky test in tests/test_loader.py"          # Claude
wt -d codex review-auth "review the diff of main..HEAD for bugs"       # Codex
wt -n 3 refactor "split train.py into data, model and loop modules"    # three agents, same task
```

- `-d` opens the window in the background. Always pass it: without it tmux jumps to the new
  window and takes the user's screen away from what they were looking at. `-n <count>` is
  already in the background and names the windows `<name>-1` … `<name>-<count>`.
- The worktree is `<main checkout>/.claude/worktrees/<name>`, on branch `worktree-<name>`,
  created from the main checkout's HEAD. Work you have not committed is not in it: commit
  first if the other agent needs it.
- `wt` works from any directory of the repo, including from inside another worktree.
- The other agent knows nothing about this conversation. Write the prompt as a complete brief:
  the goal, the files, what is already known, how to tell it is done, and to commit when done.
- `wt` returns 0 as soon as the window exists, even if the agent then fails to start. Read the
  agent's pane a few seconds later: on failure it keeps the error on screen ("claude exited
  with status 1, press enter"). The usual cause is a repository the user has never opened with
  Claude ("Workspace trust not yet accepted"): accepting it is the user's decision, so tell
  them to run `claude` there once, and close the failed window with `tmux kill-window -t <pane>`.
- The shell pane links the repo's `data` folder and builds the worktree's own virtualenv
  (`wt-setup`), which can take a minute; the agent starts without waiting for it.

## See what the agents are doing

```bash
tmux list-panes -a -F '#{pane_id} #{session_name}:#{window_index} #{window_name} [#{@agent_state}] #{pane_current_command} #{pane_current_path}'
```

In an agent's window, pane 1 is the agent and pane 2 is its shell. Your own pane is
`$TMUX_PANE`. The window is named after the worktree, so the agent's pane id is:

```bash
tmux list-panes -a -F '#{pane_id} #{window_name}' | awk '$2 == "fix-loader" { print $1; exit }'
```

The state between brackets is:

| State | Meaning |
| --- | --- |
| `running` | working |
| `waiting` | blocked on the user: a permission prompt or a question |
| `done` | finished, and the user has not looked at it yet |
| `error` | the turn failed |
| empty | idle: not started yet, or finished and the user has already seen it |

Read what an agent has on screen (the last 200 lines):

```bash
tmux capture-pane -p -t %12 -S -200
```

## Wait for an agent

Poll the state instead of sleeping for a guessed time. This returns when the agent stops
working, for whatever reason, or after about nine minutes; run it again if it timed out, or
run it in the background and carry on with your own work.

```bash
pane=%12; seen=false
for i in $(seq 180); do
  tmux list-panes -a -F '#{pane_id}' | grep -qx "$pane" || { s=gone; break; }
  s=$(tmux show -pqv -t "$pane" @agent_state)
  case "$s" in
    running) seen=true ;;
    waiting | done | error) break ;;
    *) { $seen || [ "$i" -gt 10 ]; } && break ;;
  esac
  sleep 3
done
echo "state: ${s:-idle}"
```

`idle` after a wait means the agent is no longer working: either it finished and the user has
already looked at its window (looking clears `done`), or it never started. Read its screen to
tell which.

`gone` means the pane was closed. `waiting` means the agent needs the user, not you: tell the
user which window is waiting and for what. Do not type into another agent's pane with
`send-keys`: a permission prompt exists so that the user decides, and a follow-up is theirs
to give.

## Collect the result

The work is on the branch, so read it with git rather than from the screen:

```bash
main=$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")
git -C "$main" log --oneline HEAD..worktree-fix-loader
git -C "$main" diff HEAD...worktree-fix-loader
git -C "$main/.claude/worktrees/fix-loader" status --short   # anything left uncommitted
```

Merging or cherry-picking it into the user's branch is the user's call unless they already
asked for it.

## Clean up

```bash
wt --rm fix-loader
```

It removes the worktree and its branch. It refuses if there are uncommitted changes or
unmerged commits, and while the Claude session in it is still open (the worktree is locked
until the user exits it); do not force it, report what is left instead. Claude asks the user
about its own worktree when it exits; Codex does not, so its worktrees always need
`wt --rm`. Leave the windows open unless the user asked you to close them: they may still
want to read them.
