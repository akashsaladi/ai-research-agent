<div align="center">

# AI Research Agent Setup

**One command that gives Claude Code and Codex real internet research, on any laptop**

[![Follow @akashsaladi](https://img.shields.io/badge/Follow-@akashsaladi-181717?style=for-the-badge&logo=github)](https://github.com/akashsaladi)
[![Star this repo](https://img.shields.io/badge/Star-this%20repo-e3b341?style=for-the-badge&logo=github)](https://github.com/akashsaladi/ai-research-agent)

![Windows](https://img.shields.io/badge/Windows-tested-0078D4)
![macOS and Linux](https://img.shields.io/badge/macOS%20%7C%20Linux-untested-lightgrey)

[Features](#features) •
[Quick start](#quick-start) •
[Logins](#sites-that-need-a-login) •
[Limitations](#limitations)

</div>

## Overview

Claude Code and Codex can search the web, but they often stop at the first few articles. This repo installs three free research tools and one skill that tells the agent how to use them. After that you only ask your question. You do not have to write "search Reddit, GitHub and papers, check the sources" every time.

> **Bottom line:** web search, GitHub, YouTube, Hacker News, Stack Overflow, arXiv and OpenAlex worked without any login or API key when tested on Windows 11 on 30 December 2026. Reddit did not, and most social sites need you to log in.

## Features

- **One setup script** for Windows and one for macOS and Linux. Run it again to update.
- **Automatic deep research.** The [`internet-research`](skills/internet-research/SKILL.md) skill starts when you ask for research, ideas or comparisons.
- **Honest reports.** Each answer lists sources, opposing views and what could not be checked.
- **Read only by instruction.** The skill tells the agent never to post, like, message or buy.
- **A check script** that tries every source and shows what works.

## How it works

```mermaid
flowchart LR
    Q["Your question"] --> S["internet-research skill"]
    S --> W["Built-in web search"]
    S --> A["Agent Reach"]
    S --> O["OpenCLI"]
    S --> L["Last30Days"]
    W & A & O & L --> C["Cross-check"] --> R["Answer with sources<br/>and what was not checked"]
```

| Tool | What it adds |
|---|---|
| [Agent Reach](https://github.com/Panniantong/Agent-Reach) | GitHub, YouTube with subtitles, web pages, and other sites you add |
| [OpenCLI](https://github.com/jackwener/OpenCLI) | Commands for many sites, such as arXiv, OpenAlex and Hacker News, and control of Chrome |
| [Last30Days](https://github.com/mvanhorn/last30days-skill) | What people said about a topic in the last month |

## Quick start

**You need:** [Claude Code](https://code.claude.com/docs) or [Codex](https://github.com/openai/codex), already signed in. On Windows the script installs Git, Node.js and uv if they are missing. On macOS and Linux, install Git and Node.js 20.18.1 or newer first.

**Windows** (PowerShell)

```powershell
git clone https://github.com/akashsaladi/ai-research-agent.git
cd ai-research-agent
powershell -ExecutionPolicy Bypass -File .\setup.ps1
```

**macOS and Linux**

```bash
git clone https://github.com/akashsaladi/ai-research-agent.git
cd ai-research-agent
bash setup.sh
```

It took about 6 minutes on the test laptop. Then restart Claude Code or Codex and check the result:

```bash
node check.mjs
```

Every line under Tool and Skill should say `OK`. A source marked `--` may be busy or need a login.

Now ask something:

> Find final-year computer science project ideas that solve real, unsolved problems.

## Usage

| You want to | Do this |
|---|---|
| Research a topic | Just ask. To force the skill in Claude Code: `/internet-research your question` |
| Hear only about the last month | `/last30days your topic` in Claude Code |
| See what works | `node check.mjs` |
| Update everything | Run the setup script again |
| Change how research is done | Edit `skills/internet-research/SKILL.md`, then run the setup again |

### Sites that need a login

The setup never signs in anywhere. Add a site only if you need it, and **use a spare account**: sites may restrict accounts that are used by programs.

```bash
agent-reach add reddit
agent-reach login reddit
```

A window opens and you log in yourself. `twitter`, `instagram`, `facebook` and `linkedin` work the same way. Agent Reach calls X, Instagram and Facebook experimental. `agent-reach logout reddit` removes the login.

Reddit refuses hidden browsers, so it needs a real window. On Windows the skill opens that window by itself, minimized, with your saved login. It may flash for a moment when it opens and does not take the keyboard. On macOS and Linux the window is not minimized for you.

To let the agent use Chrome itself, make a separate Chrome profile called "AI Research" and install the [OpenCLI extension](https://chromewebstore.google.com/detail/opencli/ildkmabpimmkaediidaifkhjpohdnifk) only there. The extension can read and control **every page in its profile**, so keep banking, email and personal accounts out of it.

## Project structure

```
ai-research-agent/
├── setup.ps1                          setup for Windows
├── setup.sh                           setup for macOS and Linux
├── check.mjs                          tries every tool and source
├── LICENSE                            MIT
└── skills/internet-research/
    ├── SKILL.md                       how the agent should research
    └── scripts/reddit-window.ps1      keeps the Reddit window minimized (Windows)
```

The setup puts skills in `~/.claude/skills` and `~/.agents/skills`. Agent Reach keeps its files in `~/.agent-reach`, and Last30Days its settings in `~/.config/last30days`.

## Limitations

- "Read only" is an instruction to the agent, not a lock. OpenCLI also has commands that post or change things, so keep your agent's permission prompts on.
- Reddit needs its window to be open, minimized or not, and one login by you. With the window closed, Agent Reach uses a hidden browser, which Reddit blocked in the test (HTTP 403). Semantic Scholar limits how often you can ask without a free key.
- X (Twitter) has not worked in testing yet. The login was saved, but every search timed out on a laptop with its processor at 100%. Reddit, which had worked before, timed out then too.
- Patents have no tool of their own here. The agent uses normal web search for them.
- The macOS and Linux script has only been checked for syntax, not run.
- The tools are always installed in their latest version. Tested with Agent Reach 1.6.3, OpenCLI 2.2.0 and Last30Days 5.1.2.
- Websites change, so a source that works today can stop working.

## Troubleshooting

| Problem | Fix |
|---|---|
| `agent-reach` is not found | Run `uv tool update-shell` and open a new terminal |
| Agent Reach prints Chinese text | Normal. Its developer writes some messages only in Chinese. The setup switches its agent instructions to English, but it has no setting for the rest. Look for `"ok": true` |
| Reddit says "blocked by network security" | On Windows run `skills\internet-research\scripts\reddit-window.ps1`, elsewhere `agent-reach login reddit`, and search again. If it is still blocked, wait and do not keep retrying |
| Reddit or X says `TIMEOUT` | The computer is probably too busy. Plug in the charger, close other heavy programs, wait for antivirus scans to finish, and try once more |
| The window shows a login page although you are signed in | Ignore it. Agent Reach opens its window with a command called `login`, which always loads that page |
| Semantic Scholar says 429 | Wait a minute, or set `SEMANTIC_SCHOLAR_API_KEY` ([free key](https://www.semanticscholar.org/product/api)) |
| The installer rates Last30Days "Critical" | Snyk flags it mainly because the project hides some developer scripts from scanners. Those files were read on 30 December 2026 and held no secrets or harmful code. Decide for yourself before installing |
| `pip install agent-reach` gives something else | That package belongs to another project. Use the setup script |

## Author

**Harsha Siva Akash Saladi** ([@akashsaladi](https://github.com/akashsaladi))

## Acknowledgements

- [Agent Reach](https://github.com/Panniantong/Agent-Reach) (MIT), [OpenCLI](https://github.com/jackwener/OpenCLI) (Apache 2.0) and [Last30Days](https://github.com/mvanhorn/last30days-skill) (MIT). This repo installs them and does not copy their code.

## License

[MIT](LICENSE)
