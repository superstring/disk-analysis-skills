---
name: disk-analyzer
description: Analyze disk usage of a directory, finding the top space-consuming paths with smart drill-down. Use this skill whenever the user asks about disk usage, storage consumption, what's taking up space, which files are large, directory size analysis, or wants to clean up disk space — even if they don't use the exact phrase "disk analysis."
---

# Disk Usage Analyzer

Analyze disk usage by finding the top space-consuming paths. Unlike a simple `du` sort, this skill **drills down** through intermediate directories that only contain subdirectories (no leaf files) to surface the actual meaningful paths consuming space.

## When to use

- "分析一下磁盘占用" / "查看磁盘使用情况"
- "What's taking up space in this directory?"
- "Which folders are the largest?"
- "Help me find what's eating my disk space"
- Any request about storage, disk usage, or directory sizes

## Quick Start

Run the analysis script with the target directory:

```bash
bash {{SKILL_PATH}}/scripts/disk-analyze.sh [directory] [max_depth] [top_n]
```

- `directory` — target path to analyze (default: current directory)
- `max_depth` — maximum recursion depth (default: 5)
- `top_n` — number of top results to return (default: 10)

## Output Format

Present results as a clean markdown table:

```markdown
| # | 路径 | 大小 | 占比 |
|---|------|------|------|
| 1 | /path/to/largest | 15G | 58% |
| 2 | /path/to/second | 3.8G | 15% |
| ... | ... | ... | ... |
```

After the table:
1. Show the total directory size
2. Summarize the top consumers and their combined percentage
3. Offer to drill deeper into any specific path

## Analysis Behavior

The script handles smart drill-down automatically:
- If a directory only contains subdirectories (no regular files), it expands into its children
- This continues until hitting leaf directories with actual files, or reaching max depth
- The result is a list of "meaningful" paths — not intermediate pass-through directories

## Parameters

When the user doesn't specify:
- **directory**: use the current working directory
- **max_depth**: default to 5
- **top_n**: default to 10

Users can override any parameter:
- "分析 /tmp 目录" → directory = /tmp
- "深度为 3" → max_depth = 3
- "显示前 20 个" → top_n = 20

## How to present results

1. Run the script: `bash {{SKILL_PATH}}/scripts/disk-analyze.sh [directory] [max_depth] [top_n]`
2. Parse the output between `---` and `---END---` markers
3. Present as a markdown table with: ranking, path (shortened relative to target), size, percentage
4. Below the table, show total size and a brief summary of the biggest consumers
5. Offer to analyze deeper into any specific path

## Smart drill-down logic

The script automatically handles drill-down:
- Directories that only contain subdirectories (no non-hidden regular files) are treated as pass-through and expanded
- This recurses until hitting directories with actual leaf files, or reaching max depth
- Hidden dotfiles (`.DS_Store`, `.gitkeep` etc.) are ignored when checking for leaf files, since they don't represent meaningful content
- Result: you get meaningful leaf paths, not intermediate container directories
