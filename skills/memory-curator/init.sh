#!/usr/bin/env bash
set -euo pipefail

# Initialize memory-curator structure

WORKSPACE="${WORKSPACE:-$HOME/clawd/workspaces/klaus}"
MEMORY_DIR="$WORKSPACE/memory"
TRACKING_DIR="$WORKSPACE/.memory-curator"

echo "🧠 Initializing memory-curator..."

# Create directories
mkdir -p "$MEMORY_DIR"
mkdir -p "$TRACKING_DIR"

# Initialize MEMORY.md if missing
MEMORY_FILE="$WORKSPACE/MEMORY.md"
if [[ ! -f "$MEMORY_FILE" ]]; then
  cat > "$MEMORY_FILE" <<'EOF'
# Long-Term Memory

> Curated knowledge base. Updated by memory-curator from daily logs.
> This file is ALWAYS loaded in main session.

## System Configuration

### Clawdbot Setup
- Agent: klaus (guardian bear persona)
- Workspace: ~/clawd/workspaces/klaus
- Channels: Telegram (multiple groups), WhatsApp
- Memory: 3-layer system (daily → monthly → long-term)

### WhatsApp
- Groups do NOT support `activation` or `systemPrompt` (Telegram-only)
- Empty group config `{}` = responds only to direct questions
- Connected via Baileys (WhatsApp Web), running on your personal number

### Search
- Brave Search API configured: `config.web.braveApiKey`
- Used for web_search tool

## Tools & Skills

### Active Skills
- daily-routine: Morning goals + evening reflection (9:05 AM, 8:00 PM)
- memory-curator: Automatic memory condensation (2:00 AM)

### Important Tools
- memory_search: Semantic search over memory files
- memory_get: Read specific memory file content

## User Preferences

### Communication
- Direct and concise
- Bullet lists preferred over tables (especially in Telegram/WhatsApp)
- Actions > explanations
- Document decisions in memory files

### Workflow
- Bias toward action
- Confirm destructive operations
- Use trash over rm

## Errors & Solutions

### iCloud Blocking File Reads
- Problem: ~/Documents vault files exist but read operations hang
- Cause: iCloud Drive "optimizing storage" - metadata local, content remote
- Solution: Disable iCloud for Documents or use brctl to force download
- Status: Resolved (disabled iCloud Drive for Documents)

### Morning Routine Hanging
- Problem: morning.sh hung on reading Tasks.md and OKRs.md
- Cause: iCloud blocking (see above)
- Solution: Added error handling (2>/dev/null || echo "") to grep commands

## Lessons Learned

### Config Management
- Never edit config without understanding schema
- Use `clawdbot doctor --fix` to validate
- WhatsApp and Telegram have different group config options

### Memory Architecture
- "Mental notes" don't survive - must write to files
- Daily logs are temporary context (auto-load 2 days)
- MEMORY.md is permanent knowledge
- Use memory_search before answering context questions

---
*Last updated: 2026-01-26*
EOF
  echo "✅ Created MEMORY.md"
else
  echo "⏭️  MEMORY.md already exists"
fi

# Initialize current month summary if missing
CURRENT_MONTH=$(date +%Y-%m)
MONTH_SUMMARY="$MEMORY_DIR/${CURRENT_MONTH}-resumen.md"
if [[ ! -f "$MONTH_SUMMARY" ]]; then
  MONTH_NAME=$(date +%B)
  YEAR=$(date +%Y)
  
  cat > "$MONTH_SUMMARY" <<EOF
# ${MONTH_NAME} ${YEAR} Summary

> Auto-generated monthly memory summary.
> Updated by memory-curator from daily logs.

## Overview
- Month: ${MONTH_NAME} ${YEAR}
- Started: $(date +%Y-%m-01)

## Weekly Highlights

### Week 1 ($(date -v1d -v-$(($(date +%d)-1))d +%b\ %d) - ...)
- TBD

## Decisions Made
- TBD

## Problems Solved
- TBD

## New Tools/Skills
- TBD

---
*Auto-updated by memory-curator*
EOF
  echo "✅ Created monthly summary: $MONTH_SUMMARY"
else
  echo "⏭️  Monthly summary already exists: $MONTH_SUMMARY"
fi

# Initialize tracking file
TRACKING_FILE="$TRACKING_DIR/processed.json"
if [[ ! -f "$TRACKING_FILE" ]]; then
  echo "{}" > "$TRACKING_FILE"
  echo "✅ Created tracking file: $TRACKING_FILE"
else
  echo "⏭️  Tracking file already exists"
fi

echo ""
echo "✅ Memory-curator initialized!"
echo ""
echo "Next steps:"
echo "  1. Review MEMORY.md: $MEMORY_FILE"
echo "  2. Run manual curation: /opt/homebrew/lib/node_modules/clawdbot/skills/memory-curator/condense.sh"
echo "  3. Install cron job (see SKILL.md)"
