---
title: "Codex CLI shortcuts and tips for using fewer tokens"
date: 2026-12-19
description: How to steer a running task, queue follow-ups, fork a conversation and trim command output with RTK.
tags: [Codex, CLI, RTK]
cover: terminal.png
---

This guide covers Codex CLI 0.179.0 and RTK 1.3.0. The shortcuts below use the default bindings. Run `/keymap` to check or change yours.

## Keyboard shortcuts

| What you want to do | What to type or press in Codex |
| --- | --- |
| Correct a task in progress | Type your correction and press `Enter` |
| Wait for the current task to finish | Type the next task and press `Tab` to queue it |
| Edit an earlier message | With the input empty, press `Esc` twice, select a message with `←` or `→`, then press `Enter` |
| Find an old prompt | Press `Ctrl+R` to search, `Enter` to reuse it or `Esc` to cancel |
| Browse input history | `↑` and `↓` |
| Reference a project file | Type `@` and the filename, then pick a match |
| Write a long prompt in an editor | Press `Ctrl+G` to launch `VISUAL` or `EDITOR`. Save and exit to return |
| View the full transcript | `Ctrl+T` |
| Copy the last reply | Press `Ctrl+O` for the whole reply or use `/copy` to select a snippet |
| Ask a quick question | `/btw What does this error code mean?` |
| Inspect changes | `/diff` |
| Run a local command | Type `!rtk git status`. Current permissions and sandbox settings apply |

**During a task, the key you press determines when Codex handles your message.** If you notice halfway through a refactor that the API needs to stay compatible, type “Keep the public API unchanged” and press `Enter`. To add tests after the refactor, type “Add compatibility tests for the old API” and press `Tab`.

## Revisit B without losing C

Suppose you sent messages A, B and C. Here’s how to keep both versions of the conversation.

1. Use `/rename` to give the original a memorable name like “Startup failure, first attempt”.
2. Use `/fork` to create a copy. Switch to the copy before rewinding.
3. Wait for the task to finish. Clear the input and press `Esc` twice. The most recent message, C, is selected by default.
4. Press `←` to select B and `Enter` to confirm. You can cancel with `Esc` before confirming.
5. B is now in the input box. Edit it into B′, press `Enter` and continue with C′. Use `/resume` to return to the original.

```text
A ── B  ── C     Original
└─── B′ ── C′    Fork
```

**Rewinding changes the conversation history. Commands you ran and edits you made still take effect.** Two sessions in the same working directory see the same files. Use separate Git worktrees to try two implementations independently. If you only need the wording of B, use `Ctrl+R` to retrieve it and keep the conversation intact.

## Manage context

| Situation | Command | Effect |
| --- | --- | --- |
| Cluttered screen | `Ctrl+L` | Clear the screen and keep the context |
| Long conversation about one task | `/compact` | Summarize earlier messages to free up context |
| Unrelated task | `/new` | Start a session and leave the terminal display intact |
| New task and a clean screen | `/clear` | Clear the screen and start a session |
| Quick question during a task | `/side` or `/btw` | Keep a separate exchange while the main task continues |
| Try a different approach | `/fork` | Copy the conversation and keep the original |
| Return to earlier work | `/resume` | Pick a saved session |

Codex compacts context automatically. Manual compaction can help at a natural break, such as the transition from diagnosis to implementation. Summarizing costs tokens and can lose details. Write down constraints, failing cases and verification commands first, then restore missing details as needed. Side questions still use tokens, and a fork inherits the existing history.

## Use fewer tokens

### Choose reasoning effort by task

Use `/model` to choose a model and reasoning effort. For GPT-6.3 Astra, try these starting points. The available choices depend on your local menu.

| Task | Starting point |
| --- | --- |
| Look up a command, explain an error or fix a known issue | Low |
| Routine development, debugging or adding tests | Medium |
| Refactor across modules, debug concurrency or handle tricky edge cases | High, then raise it if necessary |

Higher effort generally takes longer and uses more tokens. The `/fast` option speeds up generation and may use more of your account allowance.

### Limit what Codex reads and writes

Describe the failure, the entry point and how to verify the fix. Give Codex room to look further if the evidence is inconclusive.

```text
The program exits on startup if the config file is missing.
Start with init_config() in @src/main.cpp, the last 100 lines of app.log
and any relevant stack traces. Check callers if the cause is still unclear.
After fixing it, test with and without the config file.
Report only the cause, changes, test results and remaining risks.
```

Use `/diff` to inspect changes yourself. Use `/review` to ask Codex to look for defects. History search and presets save typing. Resubmitted text still counts toward the context window.

### Trim command output with RTK

Run these commands in a terminal. In Codex, prefix a command with `!`, as in `!rtk log app.log`.

| Goal | Terminal commands |
| --- | --- |
| Inspect the working tree and changes | `rtk git status`, `rtk git diff` |
| Browse directories and search for symbols | `rtk tree`, `rtk rg "init_config" src` |
| Filter file contents and deduplicate logs | `rtk read src/main.cpp`, `rtk log app.log` |
| Focus on build errors and warnings | `rtk err make` |
| Shorten test output | `rtk pytest`, `rtk ctest` |
| Estimate savings globally or for this project | `rtk gain`, `rtk gain --project` |

Filters can hide important lines. Use `rtk proxy` to inspect a specific range verbatim, as in `rtk proxy sed -n '80,120p' src/main.cpp`. Pasting the entire raw output back into the chat cancels the savings.

### Track context, usage and savings separately

| What to check | Where to look |
| --- | --- |
| Session model, permissions and token usage | `/status` |
| How much context is in use | Select `context-used` in `/statusline` |
| Account usage | `/usage`, or `/usage daily` and `/usage weekly` with supported sign-in methods |
| Estimated savings from filtering output | Run `rtk gain` in a terminal |

The context percentage describes the current window. Check `/usage` for your account allowance. RTK’s estimates cannot be converted directly to a bill.

## Reuse prompts in everyday work

Press `n` in `/presets` to save a prompt or slash command. Next time, open `/presets` and press its number. Here are three prompts you can save separately.

- **Code review** — Report only reproducible issues or findings backed by clear evidence. Sort by severity and include the file, line and trigger.
- **Implementation** — Make the change and run the relevant tests. Summarize the changes, results and remaining risks. Skip the full code recap.
- **Technical question** — Lead with the answer and give one runnable example. Explain when it applies and skip the introductory material.

A typical session might look like this.

1. **Start** with `/new` and name the session with `/rename`. For complex requirements, use `/plan` first.
2. **Work** from a file you reference with `@`. Steer with `Enter`, queue with `Tab` and ask quick questions with `/btw`.
3. **Verify** changes with `/diff`, check the tests and use `/review` when needed.
4. **Wrap up** by checking background terminals with `/ps`. Use `/stop` only when you can stop all of them.
5. **Resume** with `/resume` in Codex, or run `rtk proxy codex resume --last` in a terminal to reopen your last session.

Other useful commands include `/config` for terminal preferences, `/vim` for Vim input mode, `/skills` to list skills and `/init` to draft a project-level `AGENTS.md`.

## References

- [Codex CLI interactive shortcuts](https://developers.openai.com/codex/cli/reference/#interactive-shortcuts)
- [Codex CLI slash commands](https://developers.openai.com/codex/cli/slash-commands/)
- [Models and reasoning effort](https://learn.chatgpt.com/docs/models)
- [Message selection and rewinding in 0.179.0](https://github.com/openai/codex/blob/rust-v0.179.0/codex-rs/tui/src/app_backtrack.rs)
