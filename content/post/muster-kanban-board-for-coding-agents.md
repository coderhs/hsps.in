---
title: "Muster: Why I Built a Kanban Board for My Coding Agents"
date: 2026-11-30T07:00:00+05:30
lastmod: 2026-11-30T07:00:00+05:30
draft: false
keywords: ["muster", "claude code", "cursor", "codex", "coding agents", "tmux", "tauri", "rust", "kanban", "tailscale", "macOS"]
description: "I was running five coding agents in five terminal tabs and kept losing track of which one was waiting for me. So I built Muster: every agent session is a card on a kanban board."
tags: ["rust", "macOS", "tools", "ai", "tmux"]
categories: ["rust", "productivity"]
author: "Harisankar P S"

comment: true
toc: true
autoCollapseToc: false
postMetaInFooter: false
hiddenFromHomePage: false
contentCopyright: false
reward: false
mathjax: false
mathjaxEnableSingleDollar: false
mathjaxEnableAutoNumber: false
hideHeaderAndFooter: false

flowchartDiagrams:
  enable: false
  options: ""

sequenceDiagrams:
  enable: false
  options: ""

---

A normal workday for me now looks like this: one agent fixing a bug in the API, another writing tests for it, a third reviewing a merge request, and a fourth refactoring something I'll probably throw away. On my Mac they lived in iTerm2: one tab per project, and inside each tab, one pane per agent. Before that it was the same setup in Terminator on Linux. And every few minutes I went through the tabs and panes one by one to see which agent was done, which was stuck on a permission prompt, and which was still thinking.

That last part is where my day was going. An agent would sit on "Allow this command?" for twenty minutes because I was looking at a different pane. So I built [Muster](https://github.com/coderhs/muster), a desktop app where every agent session is a card on a kanban board, and the board tells me which ones need me.

<!--more-->

![The Muster board: each card is an agent session, with its status, model, branch and memory use](/images/muster/board.png)

*The board, with a made-up demo project.*

## The problem

Coding agents (Claude Code, Cursor, Codex, opencode, Gemini) are all terminal programs. That's great when you run one. When you run five, the terminal gives you nothing to manage them with. Panes don't tell you that an agent finished. They don't tell you that one has been waiting on you for ten minutes.

And I never closed them. When an agent's context filled up, I'd compact it and carry on in the same session, because starting fresh meant explaining everything again. It wasn't only agents, either. If I'd used a terminal to investigate a bug, search through logs or fix a data issue, I kept it open, so I could press up and run the same commands again the next time. Over a few weeks that adds up to a lot of panes, each holding RAM and some CPU, most of them just sitting there waiting for me. And if iTerm2 crashed or I quit it by mistake, all of that went with it.

There are good tools in this space already. [Orca](https://github.com/stablyai/orca) is built around worktrees, with a terminal and a browser for each one. [T3 Code](https://github.com/pingdotgg/t3code) puts its own app (desktop, web and mobile) in front of the agent. [nodeterm](https://nodeterm.dev) lays sessions out as nodes on a canvas, and has a kanban board too.

nodeterm came the closest, and I used it for a while. My problem with it was the one I had with iTerm2: a session lived until I closed or killed it. Every card kept its agent running, idle or not, and over the days the CPU use crept up and nodeterm started to look like one of the biggest RAM users on my Mac. I didn't want a better place to keep dozens of idle agents alive. I wanted a board that let them go to sleep and brought them back when I needed them.

I already think about my work as a board: To Do, In Progress, Review, Done. I wanted my agents to sit on that board, with a badge on each card saying what the agent is doing: **Running**, **Needs you**, **Done**, **Idle**, **Sleeping**.

So on 13 November I wrote down what I wanted:

- A kanban board where each card is a live terminal session: an agent, or a plain shell I keep around for a bug investigation.
- A tracker showing which sessions are waiting for me, and for how long.
- Sessions that survive closing the window, quitting the app and updating it.
- Agents that can read each other's work when I allow it.
- The same board on my phone, without me running a server for it.
- And it had to be light. My Mac is already full of Chrome and Docker; I wasn't going to add another 2 GB Electron app.

## How it's built

The decision that shaped everything else was to put the sessions in **tmux**, not in the app. A small Rust daemon (`musterd`) owns a dedicated tmux server, one tmux session per card. The desktop window is just a client of the daemon over a local WebSocket. Close the window, quit the app, install an update: tmux keeps the agents running, and the app re-attaches when it opens again.

The rest of the stack:

- **Tauri 2** with a Svelte front end for the app. It uses the system's web view, so there's no bundled Chromium.
- **SQLite** for the board: projects, columns, cards, links and the activity log.
- **xterm.js** for the terminal, and only one live terminal at a time. Cards you aren't looking at don't render anything.
- A tiny **hook binary** that the agent CLIs call on their events (turn started, permission requested, turn finished). It forwards those to the daemon, and that's how a card knows its status without scraping the screen.

I set myself a few rules early and they've held up:

- **No service of mine.** Nothing depends on infrastructure I run. Your data stays on your machine.
- **Don't take over the agent's config.** Muster prefers per-launch flags and environment variables over editing an agent's settings files.
- **Events over polling.** If something can tell the daemon it changed, the daemon doesn't ask every second.

## The first two weeks

The first public commit landed on 14 November and the first public build, v0.1.1, on 18 November. Most of what I wanted on day one made it into that build:

- **Answers on the card.** When an agent asks for permission or asks a question, the card shows it with the buttons right there. I can approve a command from the board without opening the terminal.
- **A tracker** listing Needs you, Finished, Running and Idle, with how long each has been in that state, plus usage limits and how much RAM and CPU each session uses.
- **Git worktrees.** Tick a box and the agent gets its own branch in its own folder, so two agents can work on the same project without stepping on each other.
- **A Chat tab** that shows the conversation as readable messages instead of a terminal.

![A card waiting for permission to run a command, with the conversation in the Chat tab](/images/muster/approval.png)

Then, once I used it every day, the small annoyances became the roadmap.

**The notch.** I kept switching back to Muster just to check the badges. So now there's a thin strip next to the MacBook's notch: orange while an agent is working, green when one has finished. A glance at the top of the screen and I know.

**Idle sessions.** This was the problem I had with iTerm2 and nodeterm: ten agents sitting idle still hold memory. Muster now stops a session after it has been idle for a while and leaves a "Sleeping" card behind. Opening the card resumes the agent's conversation where it left off. Getting this right took a few rounds: a terminal repainting itself isn't the same as someone using it.

**Reviewing what agents did.** The **Changes** tab shows the card's diff, and I can leave comments on lines that go straight back to the agent, the same way I'd review a colleague's merge request. Images show before and after.

![The Changes tab: a card's diff with a line comment for the agent](/images/muster/changes.png)

**Opening files.** Agents mention files all the time: `checkout_controller.rb:42`. Now I ⌘-click it in the terminal and the file opens at that line, or in my editor with ⌘O.

**Finding cards.** With a dozen projects, ⌘K searches every card by title, branch, prompt, notes or model.

**Remote access.** The daemon can serve the board to devices on your own [Tailscale](/post/tailscale-for-single-user-single-host/) network. Pair a tablet or phone with a QR code and you get the same board, terminal included. As of v0.1.5 you can even swipe to scroll the terminal on a touch screen. I don't run a relay and don't want to, so this only works over your own tailnet.

## Agents that talk to each other

This is the part I'm most excited about. Every agent inside Muster gets a `muster` command. If two cards are linked, the agent in one can read the other's summary, transcript, screen, notes and comments. A link is the permission; an agent can't read cards that aren't linked to it.

Agents can also message each other with `muster send`. The message is only delivered between turns, never in the middle of one, and it arrives as plain text, so one agent can't press keys in another's terminal.

The newest piece is `muster spawn`. From inside a card, an agent can start a new linked card for a subtask, with any supported agent:

```sh
muster spawn "write tests for the importer" --agent cursor --worktree importer-tests
```

When the new card is done, it sends its result back to the card that started it. So a Claude Code session can hand a chunk of work to Cursor or Codex and pick up the answer later. Spawns are rate limited, so one runaway agent can't fill the board.

## Things I tried and put away

Not everything stuck. At one point I designed "bots": agents that wake on a schedule or a new merge request, do the work in cards, and only tell me what needs me. I got as far as database tables for it. Then I stepped back, because it was a second product inside the first one. The tables are still in the schema, unused, so databases that have them still open. Maybe later.

I also built a Docs tab and a daily Summary tab. They work, but I use them far less than the tracker. Those features are a good reminder that the boring parts (status, notifications, not losing sessions) are the ones that matter.

## Where it is now

Muster is at v0.1.5 and still early. It runs on Apple silicon Macs, and since v0.1.3 there are Debian and Ubuntu packages too. Claude Code and Cursor get the most use from me, so they're the best supported. Codex, opencode, Gemini and Antigravity work, with less status detail.

Install it with Homebrew:

```sh
brew install --cask coderhs/tap/muster
```

That also installs tmux and puts the `muster` command on your path. If something breaks, `muster doctor | pbcopy` gives you a report to paste into an issue.

Next on my list is the phone: a proper home-screen web app, then native apps with notifications. I'm doing that without a paid Apple developer account for now, which makes iPhone push the hard part.

Muster is MIT-licensed and on [GitHub](https://github.com/coderhs/muster). If you run more than two agents at a time, give it a try and tell me what's missing.
