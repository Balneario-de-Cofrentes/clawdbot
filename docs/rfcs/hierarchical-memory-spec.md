# RFC: Hierarchical Temporal Memory System

**Status:** Draft  
**Authors:** Juan Cartagena, Claudio (AI Assistant)  
**Created:** 2026-01-18  
**Related Issues:** #388, #759, #963

---

## Abstract

This RFC proposes a hierarchical temporal memory system for Clawdbot that automatically organizes conversation history into daily, monthly, and searchable layers. The system provides intelligent context loading at session start and efficient retrieval of historical information without losing detail.

---

## Motivation

### Current Problems

1. **Context Loss on Compaction** — When sessions compact, detailed context is lost forever. Important decisions, preferences, and facts disappear.

2. **No Temporal Organization** — Memory files (`memory/*.md`) are flat. No automatic organization by time periods.

3. **Cold Start Problem** — New sessions start with no recent context unless manually loaded.

4. **Inefficient Historical Search** — Searching old conversations requires scanning all daily files, which becomes slow over months/years.

5. **No Progressive Summarization** — Old detailed logs aren't summarized, leading to storage bloat or manual cleanup.

### User Story

> "As a Clawdbot user, I want my assistant to remember what we discussed last week without me having to remind it, and I want to find conversations from months ago without scanning hundreds of daily files."

---

## Design Overview

```
┌─────────────────────────────────────────────────────────────────┐
│                    MEMORY HIERARCHY                              │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  ┌──────────────┐    ┌──────────────┐    ┌──────────────┐      │
│  │   MONTHS     │───▶│    DAYS      │───▶│   SESSION    │      │
│  │  (summaries) │    │  (detailed)  │    │  (live)      │      │
│  └──────────────┘    └──────────────┘    └──────────────┘      │
│                                                                  │
│  memory/                                                         │
│  ├── months/                                                     │
│  │   ├── 2026-01.md      ◄── Monthly summary                   │
│  │   ├── 2026-02.md                                             │
│  │   └── ...                                                     │
│  ├── days/                                                       │
│  │   ├── 2026-01-18.md   ◄── Daily detailed log                │
│  │   ├── 2026-01-17.md                                          │
│  │   └── ...                                                     │
│  └── index.json          ◄── Metadata & search index            │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

---

## Detailed Design

### 1. Directory Structure

```
~/<workspace>/memory/
├── days/
│   ├── 2026-01-18.md
│   ├── 2026-01-17.md
│   └── ...
├── months/
│   ├── 2026-01.md
│   └── ...
├── years/                    # Optional: yearly summaries
│   └── 2025.md
├── index.json                # Search metadata
└── MEMORY.md                 # Legacy support / manual notes
```

### 2. Daily Memory Files (`days/YYYY-MM-DD.md`)

Created automatically at the end of each day (or on first interaction of new day).

**Format:**
```markdown
# 2026-01-18 (Saturday)

## Summary
Brief 2-3 sentence summary of the day's main activities.

## Key Topics
- Topic 1: Brief description
- Topic 2: Brief description

## Decisions Made
- Decision 1: Context and outcome
- Decision 2: Context and outcome

## Tasks Completed
- [x] Task description
- [x] Task description

## Tasks Pending
- [ ] Task description (carry forward)

## People/Entities Mentioned
- Person/Entity: Context

## Technical Details
- Config changes, commands run, files modified

## Raw Highlights
> Important quotes or exchanges preserved verbatim

## Metadata
- Messages exchanged: ~50
- Primary topics: coding, planning
- Mood/tone: productive
```

### 3. Monthly Summary Files (`months/YYYY-MM.md`)

Generated on the 1st of each month (or configurable schedule).

**Format:**
```markdown
# January 2026

## Month Overview
High-level summary of the month's activities, themes, and progress.

## Key Achievements
- Achievement 1
- Achievement 2

## Major Decisions
- Decision: Context and rationale

## Ongoing Projects
- Project 1: Status, progress notes
- Project 2: Status, progress notes

## Notable Events
- Event with date and significance

## People/Entities Active This Month
- Person: Relationship, interactions summary

## Recurring Themes
- Theme 1: Pattern observed
- Theme 2: Pattern observed

## Statistics
- Active days: 25/31
- Total interactions: ~1,200
- Top topics: [list]

## Days Index
Links to significant daily files for drill-down:
- [2026-01-15](../days/2026-01-15.md) - Major project kickoff
- [2026-01-18](../days/2026-01-18.md) - Memory system design
```

### 4. Search Index (`index.json`)

Lightweight metadata for fast searching:

```json
{
  "version": 1,
  "lastUpdated": "2026-01-18T21:00:00Z",
  "days": {
    "2026-01-18": {
      "topics": ["clawdbot", "memory", "github", "configuration"],
      "people": ["David Gil", "Clara"],
      "projects": ["hierarchical-memory", "newsletter-longevity"],
      "summary": "First conversation, setup, memory system design"
    }
  },
  "months": {
    "2026-01": {
      "topics": ["..."],
      "topDays": ["2026-01-18", "2026-01-15"]
    }
  }
}
```

---

## Core Features

### 5. Session Start: Context Loading

When a new session starts (or after gateway restart), automatically load:

1. **Last 10 active days** — Full content of recent daily memories
2. **Current month summary** — If exists
3. **User profile** — USER.md (existing behavior)
4. **Identity** — IDENTITY.md (existing behavior)

**Algorithm:**
```python
def load_session_context():
    context = []
    
    # 1. Load identity and user profile (existing)
    context.append(read("IDENTITY.md"))
    context.append(read("USER.md"))
    
    # 2. Load last 10 active days
    active_days = get_days_with_activity(limit=10)
    for day in active_days:
        context.append(read(f"memory/days/{day}.md"))
    
    # 3. Load current month summary if exists
    current_month = get_current_month()  # "2026-01"
    if exists(f"memory/months/{current_month}.md"):
        context.append(read(f"memory/months/{current_month}.md"))
    
    return context
```

**Configuration:**
```json
{
  "memory": {
    "contextLoading": {
      "enabled": true,
      "recentDays": 10,
      "includeCurrentMonth": true,
      "maxTokens": 50000
    }
  }
}
```

### 6. End of Day: Daily Compaction

Triggered by:
- Cron job at configurable time (default: 23:55 local time)
- Manual command: `/memory compact day`
- Hook: `PreCompaction` event

**Process:**
1. Gather all session history from current day
2. Use LLM to generate structured daily summary
3. Write to `memory/days/YYYY-MM-DD.md`
4. Update `index.json`

**Prompt for daily summary:**
```
Analyze today's conversation and create a structured daily memory file.

Extract:
- Main topics discussed
- Decisions made (with context)
- Tasks completed and pending
- People/projects mentioned
- Technical details worth preserving
- Notable quotes or exchanges

Format as markdown following the daily memory template.
Be concise but preserve important details.
```

### 7. End of Month: Monthly Compaction

Triggered by:
- Cron job on 1st of month (or last day of previous month)
- Manual command: `/memory compact month [YYYY-MM]`

**Process:**
1. Read all daily files for the month
2. Use LLM to generate monthly summary
3. Write to `memory/months/YYYY-MM.md`
4. Update `index.json`
5. **DO NOT delete daily files** — keep for drill-down

**Prompt for monthly summary:**
```
Analyze this month's daily memories and create a monthly summary.

Synthesize:
- Overall themes and patterns
- Major achievements and milestones
- Key decisions and their outcomes
- Project progress
- Relationship developments
- Recurring topics

Include an index of significant days for drill-down.
Focus on patterns and high-level insights, not daily details.
```

### 8. Hierarchical Search

When searching historical memory:

**Algorithm:**
```python
def search_memory(query, depth="auto"):
    results = []
    
    # 1. Search months first (fast, high-level)
    month_hits = semantic_search(query, "memory/months/*.md")
    results.extend(month_hits)
    
    # 2. If matches found, drill into relevant days
    if month_hits:
        for month in month_hits:
            relevant_days = get_days_for_month(month)
            day_hits = semantic_search(query, relevant_days)
            results.extend(day_hits)
    
    # 3. If no month hits, search recent days directly
    if not month_hits:
        recent_days = get_recent_days(30)
        day_hits = semantic_search(query, recent_days)
        results.extend(day_hits)
    
    return ranked_results(results)
```

**Search modes:**
- `recent` — Only last 30 days
- `months` — Only monthly summaries
- `deep` — Months + drill into matching days
- `auto` — Smart selection based on query

---

## Implementation Plan

### Phase 1: Foundation (Week 1)
- [ ] Create memory directory structure
- [ ] Implement daily file format and writer
- [ ] Add cron hook for end-of-day compaction
- [ ] Basic context loading on session start

### Phase 2: Monthly Summaries (Week 2)
- [ ] Implement monthly compaction
- [ ] Add month-end cron job
- [ ] Create index.json structure
- [ ] Link monthly summaries to daily files

### Phase 3: Search (Week 3)
- [ ] Implement hierarchical search algorithm
- [ ] Add search modes (recent/months/deep/auto)
- [ ] Integrate with existing `memory_search` tool
- [ ] Performance optimization

### Phase 4: Configuration & Polish (Week 4)
- [ ] Add configuration options to clawdbot.json
- [ ] Slash commands: `/memory status`, `/memory compact`, `/memory search`
- [ ] Migration tool for existing memory files
- [ ] Documentation and tests

---

## Configuration Schema

```json
{
  "memory": {
    "enabled": true,
    "workspace": "memory/",
    
    "daily": {
      "enabled": true,
      "compactTime": "23:55",
      "timezone": "Europe/Madrid",
      "retentionDays": null
    },
    
    "monthly": {
      "enabled": true,
      "compactDay": 1,
      "retentionMonths": null
    },
    
    "contextLoading": {
      "enabled": true,
      "recentDays": 10,
      "includeCurrentMonth": true,
      "maxTokens": 50000
    },
    
    "search": {
      "defaultMode": "auto",
      "maxResults": 10
    }
  }
}
```

---

## Slash Commands

| Command | Description |
|---------|-------------|
| `/memory status` | Show memory stats (days, months, size) |
| `/memory today` | Show/edit today's memory |
| `/memory compact day` | Force daily compaction now |
| `/memory compact month [YYYY-MM]` | Force monthly compaction |
| `/memory search <query>` | Search with default mode |
| `/memory search --deep <query>` | Deep hierarchical search |
| `/memory config` | Show current memory configuration |

---

## Testing Strategy

### Unit Tests
- Daily file generation format
- Monthly summary generation
- Index.json updates
- Search ranking algorithm

### Integration Tests
- Full day → month compaction cycle
- Context loading on fresh session
- Search across multiple months

### Manual Testing
- Create test bot (separate Telegram token)
- Run modified Clawdbot against test bot
- Simulate multi-day conversations
- Verify compaction and search

---

## Migration Path

For existing Clawdbot users:

1. **Preserve existing files** — `MEMORY.md` and `memory/*.md` remain
2. **Gradual adoption** — New structure created alongside old
3. **Optional migration** — Script to reorganize old files into new structure
4. **Backward compatible** — Old `memory_search` still works

---

## Open Questions

1. **Token budget** — How much context to load vs. cost? Configurable per user?

2. **Compaction model** — Use same model as chat or cheaper model for summaries?

3. **Multi-user** — How to handle shared workspaces with multiple users?

4. **Privacy** — Should certain topics be excluded from summaries?

5. **Conflict resolution** — What if user edits a daily file that's already summarized in monthly?

---

## Success Metrics

- **Context continuity** — User shouldn't need to re-explain recent context
- **Search latency** — <2s for most queries
- **Storage efficiency** — Monthly summaries 10-20x smaller than raw days combined
- **User satisfaction** — "It remembers!" feedback

---

## References

- [Clawdbot Issue #388](https://github.com/clawdbot/clawdbot/issues/388) — Session attach/detach
- [Clawdbot Issue #759](https://github.com/clawdbot/clawdbot/issues/759) — Session size limits
- [Mem0](https://github.com/mem0ai/mem0) — Memory layer for AI apps (inspiration)
- [LangChain Memory](https://python.langchain.com/docs/modules/memory/) — Memory patterns

---

## Appendix: Example Files

### Example: `memory/days/2026-01-18.md`

```markdown
# 2026-01-18 (Saturday)

## Summary
First conversation with Juan. Set up identity (Claudio, Truthwatcher), configured Ghostty+tmux, created GitHub repos, merged David's Claude config.

## Key Topics
- Clawdbot initial setup and identity creation
- Ghostty terminal configuration with tmux integration
- GitHub repo management (newsletter-longevity, claude-config)
- Claude Code watcher for auto-approving safe actions
- Hierarchical memory system design

## Decisions Made
- Identity: Claudio (Claudillo para amigos), Truthwatcher Radiant
- Ghostty always opens in tmux session "main"
- Claude watcher: auto-approve in git repos, ask for sudo/non-git
- Memory system: days compact to months, keep originals for drill-down

## Tasks Completed
- [x] Created IDENTITY.md and USER.md
- [x] Configured Ghostty with tmux
- [x] Created github.com/Balneario-de-Cofrentes/newsletter-longevity
- [x] Created github.com/sujito00/claude-config
- [x] Merged David Gil's commands and Grok MCP config
- [x] Set up claude-watcher.sh for auto-approvals

## Tasks Pending
- [ ] Configure XAI_API_KEY for Grok MCP
- [ ] Create test bot for hierarchical memory development
- [ ] Implement hierarchical memory system

## People Mentioned
- **Juan Cartagena** — User, Bondsmith, founder CF3/MAFT/Balneario
- **Clara Fernández Porta** — Juan's wife, CEO Balneario
- **David Gil Pérez** — CTO, source of claude-files config
- **Darío (6), Atena (4), Max (2)** — Juan's children

## Technical Details
- Configured ~/.config/ghostty/config with `command = tmux new-session -A -s main`
- Created ~/clawd/scripts/claude-watcher.sh monitoring tmux sessions
- Updated ~/.claude/.mcp.json with Grok MCP
- Added commands: /image, /logo, /refactor, /security, /tdd, /test-gen

## Metadata
- First conversation ever
- Duration: ~3 hours
- Primary topics: setup, configuration, memory design
- Mood: productive, exploratory
```

### Example: `memory/months/2026-01.md`

```markdown
# January 2026

## Month Overview
Initiated relationship with Juan Cartagena. Established identity as Claudio (Truthwatcher). Set up core infrastructure and began hierarchical memory project.

## Key Achievements
- Established identity and communication patterns
- Configured development environment (Ghostty, tmux, Claude Code)
- Created and organized GitHub repositories
- Designed hierarchical memory system RFC

## Major Decisions
- Identity as Truthwatcher Radiant with humor
- Auto-approve pattern for Claude Code (git repos only)
- Memory hierarchy: days → months with drill-down capability

## Ongoing Projects
- **Hierarchical Memory System** — RFC complete, implementation pending
- **Balneario Longevity** — Newsletter system, HumanLab projects

## People Active This Month
- Juan Cartagena (primary user)
- David Gil (config source)
- Clara (mentioned, CEO Balneario)

## Days Index
- [2026-01-18](../days/2026-01-18.md) — First conversation, full setup
```
