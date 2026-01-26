---
name: memory-curator
description: Automatic memory curation - condenses daily logs into medium/long-term memory layers (monthly summaries + MEMORY.md)
homepage: internal
metadata: {"clawdbot":{"emoji":"🧠"}}
---

# memory-curator

Automatic memory management skill that processes daily logs and extracts facts into structured long-term memory.

## Memory Architecture

```
Corto plazo (1-2 días)    → memory/YYYY-MM-DD.md        [auto-load: today + yesterday]
Medio plazo (mes actual)  → memory/YYYY-MM-resumen.md   [auto-load: current month]
Largo plazo (permanente)  → MEMORY.md                   [auto-load: always in main session]
Archivo (búsqueda)        → memory/YYYY-MM-DD.md (old)  [semantic search only]
```

## What It Does

1. **Nightly processing (2 AM)**: Finds daily notes > 2 days old that haven't been processed
2. **Fact extraction**: Reads each file and identifies:
   - Architectural decisions
   - Problems solved (+ solutions)
   - Preferences discovered
   - Important configurations
   - Lessons learned
   - Mistakes made
3. **Classification**: Routes facts to appropriate destination:
   - `MEMORY.md` → permanent knowledge
   - `memory/YYYY-MM-resumen.md` → monthly context
   - Skip → routine logs/noise
4. **Tracking**: Marks files as processed (no reprocessing)
5. **Preservation**: Never deletes original files (available for semantic search)

## Setup

### 1. Initialize memory structure

```bash
/opt/homebrew/lib/node_modules/clawdbot/skills/memory-curator/init.sh
```

This creates:
- `MEMORY.md` (if missing)
- Current month summary (if missing)
- `.memory-curator/` tracking directory

### 2. Install cron job

```bash
# Runs daily at 2 AM
clawdbot cron add \
  --name "memory-curator" \
  --description "Process daily logs into condensed memory" \
  --cron "0 2 * * *" \
  --tz "Europe/Madrid" \
  --agent klaus \
  --session main \
  --system-event "🧠 Memory curation (2:00 AM)

Execute memory curation:
1. Run: /opt/homebrew/lib/node_modules/clawdbot/skills/memory-curator/condense.sh
2. Process unprocessed daily logs (> 2 days old)
3. Extract facts to MEMORY.md and monthly summary
4. Report summary to main session

This is automatic maintenance. Reply NO_REPLY unless errors occur."
```

### 3. Manual run (test)

```bash
/opt/homebrew/lib/node_modules/clawdbot/skills/memory-curator/condense.sh
```

## How Condensation Works

### Input Analysis

Script reads unprocessed daily logs and identifies:

**Permanent facts (→ MEMORY.md):**
- Configuration decisions: "WhatsApp groups don't support activation field"
- Tool setup: "Brave API key stored in config.web.braveApiKey"
- Architectural patterns: "Use sessions_spawn for long-running tasks"
- Preferences: "User prefers bullet lists over tables in Telegram"
- Errors to avoid: "iCloud blocking file reads - vault must be local"

**Monthly context (→ YYYY-MM-resumen.md):**
- Weekly activities: "Week 4: Fixed WhatsApp config, added Brave search"
- Project progress: "balneariosdeeuropa: MVP in progress, using Claude Code"
- Routine maintenance: "Daily routine skill created and configured"

**Skip (routine/noise):**
- Connection logs: "WhatsApp gateway reconnected"
- Heartbeats
- Status checks

### Extraction Format

**MEMORY.md structure:**
```markdown
# Long-Term Memory

## System Configuration
- Key: Value
- Decision: Rationale

## Tools & Skills
- Tool: How it works / gotchas

## User Preferences
- Preference: Details

## Errors & Solutions
- Problem: Solution applied

## Lessons Learned
- Context: What we learned
```

**Monthly summary structure:**
```markdown
# 2026-01 Summary

## Week 1 (Jan 1-7)
### Key Activities
- Thing done

## Week 2 (Jan 8-14)
...

## Decisions Made
- Decision: Context

## Problems Solved
- Problem → Solution
```

## Tracking System

Uses `.memory-curator/processed.json`:

```json
{
  "memory/2026-01-25.md": {
    "processed": true,
    "processedAt": "2026-01-27T02:00:00Z",
    "factsExtracted": 3,
    "destinations": ["MEMORY.md", "2026-01-resumen.md"]
  }
}
```

This prevents reprocessing the same file multiple times.

## Manual Management

### Force reprocess a file

```bash
/opt/homebrew/lib/node_modules/clawdbot/skills/memory-curator/condense.sh --file memory/2026-01-25.md
```

### Reset tracking

```bash
rm ~/clawd/workspaces/klaus/.memory-curator/processed.json
```

### View processing status

```bash
cat ~/clawd/workspaces/klaus/.memory-curator/processed.json | jq
```

## Integration with memory_search

- Old daily logs remain indexed for semantic search
- You don't need to load them in context
- Query examples:
  - "How did we fix WhatsApp config in January?"
  - "What was the problem with iCloud?"
  - "Configuration for Brave API"

## Configuration

Edit `condense.sh` to tune:

- `MIN_AGE_DAYS=2` - How old before processing
- Fact extraction patterns
- Destination rules

## Notes

- Processing is idempotent (safe to run multiple times)
- Never modifies original daily logs
- MEMORY.md grows over time (periodic manual curation recommended)
- Monthly summaries are auto-created when first needed

---

Created: 2026-01-26  
Inspired by: Zettelkasten progressive summarization + GTD weekly review
