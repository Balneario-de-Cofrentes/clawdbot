# memory-curator

Automatic memory management for Clawdbot - condenses daily logs into structured long-term memory.

## Quick Start

```bash
# 1. Initialize structure
/opt/homebrew/lib/node_modules/clawdbot/skills/memory-curator/init.sh

# 2. Test manual run
/opt/homebrew/lib/node_modules/clawdbot/skills/memory-curator/condense.sh

# 3. Install cron job (see SKILL.md)
```

## Memory Layers

| Layer | Files | Auto-load | Purpose |
|-------|-------|-----------|---------|
| **Short** | `memory/YYYY-MM-DD.md` (today + yesterday) | ✅ Yes | Immediate context |
| **Medium** | `memory/YYYY-MM-resumen.md` (current month) | ✅ Yes | Monthly facts |
| **Long** | `MEMORY.md` | ✅ Yes (main only) | Permanent knowledge |
| **Archive** | `memory/YYYY-MM-DD.md` (old) | ❌ No | Semantic search only |

## What Gets Extracted

**Permanent (→ MEMORY.md):**
- Configuration decisions
- Tool setup/gotchas
- Problems solved (+ solution)
- User preferences
- Architectural patterns
- Errors to avoid

**Monthly (→ YYYY-MM-resumen.md):**
- Key activities
- Project progress
- New tools/skills added

**Skipped:**
- Connection logs
- Heartbeats
- Routine status checks

## Files Created

```
~/clawd/workspaces/klaus/
├── MEMORY.md                    # Long-term knowledge
├── memory/
│   ├── YYYY-MM-DD.md           # Daily logs
│   └── YYYY-MM-resumen.md      # Monthly summaries
└── .memory-curator/
    └── processed.json           # Tracking data
```

## How It Works

1. **Nightly cron (2 AM)**: Finds unprocessed daily logs > 2 days old
2. **AI Analysis**: Reads each file, extracts relevant facts
3. **Classification**: Routes facts to MEMORY.md or monthly summary
4. **Tracking**: Marks files as processed (no reprocessing)
5. **Preservation**: Never deletes originals (available for semantic search)

## Commands

```bash
# Manual run (process all unprocessed files)
./condense.sh

# Force specific file
./condense.sh --file memory/2026-01-25.md

# View tracking status
cat ~/clawd/workspaces/klaus/.memory-curator/processed.json | jq

# Reset tracking (reprocess everything)
rm ~/clawd/workspaces/klaus/.memory-curator/processed.json
```

## Integration with memory_search

Old daily logs remain indexed for semantic search:

```
memory_search("How did we fix the WhatsApp config?")
→ Finds memory/2026-01-25.md even though it's not auto-loaded
```

## Cron Job Setup

```bash
clawdbot cron add \
  --name "memory-curator" \
  --cron "0 2 * * *" \
  --tz "Europe/Madrid" \
  --agent klaus \
  --session main \
  --system-event "Memory curation: process daily logs, extract facts to MEMORY.md and monthly summary. Reply NO_REPLY unless errors occur."
```

## Configuration

Edit `condense.sh` to tune:
- `MIN_AGE_DAYS=2` - How old before processing
- Extraction patterns
- Destination rules

## Notes

- Processing is idempotent (safe to run multiple times)
- Originals never modified
- MEMORY.md grows over time (manual curation recommended periodically)
- Monthly summaries auto-created when needed
- Uses isolated agent session for AI analysis

---

**Status:** ✅ Implemented  
**Created:** 2026-01-26  
**Version:** 1.0.0
