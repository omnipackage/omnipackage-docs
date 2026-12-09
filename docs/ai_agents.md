---
description: "Use OmniPackage with AI coding agents: install the Claude Code skill as a plugin, or point any agent at the full docs in one file."
---

# Use with AI agents

OmniPackage ships an agent skill so AI coding assistants can scaffold, fill, and debug your package configuration.

## Claude Code

Install the skill as a plugin. It triggers on packaging tasks and updates with the tool:

```
/plugin marketplace add omnipackage/omnipackage-rs
/plugin install omnipackage@omnipackage
```

CLI equivalent: `claude plugin marketplace add omnipackage/omnipackage-rs && claude plugin install omnipackage@omnipackage`. Refresh later with `claude plugin update omnipackage@omnipackage`.

## Any other agent

Point it at the full documentation in one file:

- <https://docs.omnipackage.org/llms-full.txt>: the whole site as a single Markdown file
- <https://docs.omnipackage.org/llms.txt>: a short index of the pages

Both use the [llms.txt](https://llmstxt.org/) convention. Paste the URL into your agent, or `curl` it in.
