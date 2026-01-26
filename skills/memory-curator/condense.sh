#!/usr/bin/env bash
set -euo pipefail

# Memory curator - condense daily logs into structured memory

WORKSPACE="${WORKSPACE:-$HOME/clawd/workspaces/klaus}"
MEMORY_DIR="$WORKSPACE/memory"
TRACKING_DIR="$WORKSPACE/.memory-curator"
TRACKING_FILE="$TRACKING_DIR/processed.json"
MEMORY_FILE="$WORKSPACE/MEMORY.md"

MIN_AGE_DAYS=2
FORCE_FILE=""
PREVIEW_MODE=false
REPROCESS_MODE=false

# Parse arguments
while [[ $# -gt 0 ]]; do
  case $1 in
    --file)
      FORCE_FILE="$2"
      shift 2
      ;;
    --preview)
      PREVIEW_MODE=true
      shift
      ;;
    --reprocess)
      REPROCESS_MODE=true
      shift
      ;;
    --help)
      echo "Usage: $0 [--file memory/YYYY-MM-DD.md] [--preview] [--reprocess]"
      echo ""
      echo "Process daily logs and extract facts into long-term memory."
      echo ""
      echo "Options:"
      echo "  --file FILE    Force process specific file (skip age check)"
      echo "  --preview      Show extracted facts without writing (dry run)"
      echo "  --reprocess    Ignore tracking, reprocess even if marked done"
      exit 0
      ;;
    *)
      echo "Unknown option: $1"
      exit 1
      ;;
  esac
done

echo "🧠 Memory Curator"
[[ "$PREVIEW_MODE" == "true" ]] && echo "   (Preview Mode - no changes will be made)"
[[ "$REPROCESS_MODE" == "true" ]] && echo "   (Reprocess Mode - ignoring tracking)"
echo ""

# Check prerequisites
if [[ ! -d "$MEMORY_DIR" ]]; then
  echo "❌ Memory directory not found: $MEMORY_DIR"
  echo "Run init.sh first"
  exit 1
fi

if [[ ! -f "$TRACKING_FILE" ]]; then
  mkdir -p "$TRACKING_DIR"
  echo "{}" > "$TRACKING_FILE"
fi

# Load tracking data
TRACKING_DATA=$(cat "$TRACKING_FILE")

# Find files to process
TO_PROCESS=()

if [[ -n "$FORCE_FILE" ]]; then
  # Force specific file
  if [[ -f "$WORKSPACE/$FORCE_FILE" ]]; then
    TO_PROCESS+=("$WORKSPACE/$FORCE_FILE")
    echo "🎯 Force processing: $FORCE_FILE"
  else
    echo "❌ File not found: $FORCE_FILE"
    exit 1
  fi
else
  # Find daily logs > MIN_AGE_DAYS old
  CUTOFF_DATE=$(date -v-${MIN_AGE_DAYS}d +%Y-%m-%d 2>/dev/null || date -d "${MIN_AGE_DAYS} days ago" +%Y-%m-%d)
  
  echo "📅 Looking for daily logs older than $CUTOFF_DATE..."
  
  while IFS= read -r file; do
    # Extract date from filename
    filename=$(basename "$file")
    if [[ ! "$filename" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}\.md$ ]]; then
      continue
    fi
    
    filedate="${filename%.md}"
    
    # Skip if too recent
    if [[ "$filedate" > "$CUTOFF_DATE" ]]; then
      continue
    fi
    
    # Skip if already processed (unless reprocessing)
    relative_path="memory/$filename"
    if [[ "$REPROCESS_MODE" != "true" ]] && echo "$TRACKING_DATA" | jq -e ".\"$relative_path\".processed == true" > /dev/null 2>&1; then
      continue
    fi
    
    TO_PROCESS+=("$file")
  done < <(find "$MEMORY_DIR" -name "????-??-??.md" -type f 2>/dev/null || true)
fi

if [[ ${#TO_PROCESS[@]} -eq 0 ]]; then
  echo "✅ No files to process"
  exit 0
fi

echo "📝 Found ${#TO_PROCESS[@]} file(s) to process:"
for file in "${TO_PROCESS[@]}"; do
  echo "  - $(basename "$file")"
done
echo ""

# Process each file
for file in "${TO_PROCESS[@]}"; do
  filename=$(basename "$file")
  echo "🔍 Processing: $filename"
  
  # Read file content
  content=$(cat "$file")
  
  # Skip if empty or only has header
  if [[ -z "$content" ]] || [[ $(echo "$content" | wc -l) -lt 3 ]]; then
    echo "  ⏭️  Skipping (empty or too short)"
    continue
  fi
  
  # Extract facts using AI analysis
  echo "  🤖 Extracting facts (AI-powered)..."

  # Create prompt for AI analysis
  PROMPT="Analyze this daily log and extract ONLY significant facts. Be very selective.

## PERMANENT (→ MEMORY.md) - knowledge that won't change:
- Configuration gotchas (tool X needs Y to work)
- Lessons learned (tried X, failed because Y, solution is Z)
- User preferences discovered
- Architectural decisions made
- Tool setup notes (how to configure X)

## MONTHLY (→ resumen) - temporal context:
- Project milestones achieved
- New systems/features initialized
- Integration setups completed

## SKIP completely:
- Connection logs (reconnects, heartbeats, status checks)
- Routine operations (syncs that ran as expected)
- Section headers without substantive content
- Timestamps alone

RULES:
- Each fact should be one concise line (under 150 chars)
- Include context: what + why or what + how
- Don't extract things that are just \"X happened\" without insight

OUTPUT FORMAT (exactly this, no preamble):

## PERMANENT
- [category] Brief fact with context

## MONTHLY
- [type] Brief activity description

Use (none) if no facts worth extracting.

---
LOG:
$content"

  # Call claude for AI analysis
  AI_OUTPUT=$(echo "$PROMPT" | claude -p --model haiku --dangerously-skip-permissions 2>/dev/null || echo "## PERMANENT
(none)

## MONTHLY
(none)")

  # Parse AI output
  PERMANENT=$(echo "$AI_OUTPUT" | sed -n '/^## PERMANENT/,/^## MONTHLY/p' | grep "^- " | head -15)
  MONTHLY=$(echo "$AI_OUTPUT" | sed -n '/^## MONTHLY/,$p' | grep "^- " | head -15)

  # Quality validation
  total_facts=0
  warnings=""

  if [[ -n "$PERMANENT" ]]; then
    perm_count=$(echo "$PERMANENT" | wc -l | tr -d ' ')
    total_facts=$((total_facts + perm_count))
    # Check for long facts
    while IFS= read -r fact; do
      if [[ ${#fact} -gt 200 ]]; then
        warnings="${warnings}  ⚠️  Long fact (>${#fact} chars): ${fact:0:50}...\n"
      fi
    done <<< "$PERMANENT"
  fi

  if [[ -n "$MONTHLY" ]]; then
    month_count=$(echo "$MONTHLY" | wc -l | tr -d ' ')
    total_facts=$((total_facts + month_count))
    while IFS= read -r fact; do
      if [[ ${#fact} -gt 200 ]]; then
        warnings="${warnings}  ⚠️  Long fact (>${#fact} chars): ${fact:0:50}...\n"
      fi
    done <<< "$MONTHLY"
  fi

  if [[ $total_facts -gt 20 ]]; then
    warnings="${warnings}  ⚠️  High fact count ($total_facts) - review for noise\n"
  fi

  if [[ -n "$warnings" ]]; then
    echo -e "$warnings"
  fi

  # Check if we got facts
  if [[ -z "$PERMANENT" ]] && [[ -z "$MONTHLY" ]]; then
    echo "  ⏭️  No relevant facts found"
    if [[ "$PREVIEW_MODE" != "true" ]]; then
      relative_path="memory/$filename"
      TRACKING_DATA=$(echo "$TRACKING_DATA" | jq \
        --arg path "$relative_path" \
        --arg date "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
        '.[$path] = {
          "processed": true,
          "processedAt": $date,
          "factsExtracted": 0,
          "destinations": [],
          "note": "No facts extracted (routine content)"
        }')
    fi
    continue
  fi

  # Preview mode: show what would be extracted
  if [[ "$PREVIEW_MODE" == "true" ]]; then
    echo ""
    echo "  📋 PREVIEW - Facts to be extracted:"
    if [[ -n "$PERMANENT" ]]; then
      echo "  ┌─ PERMANENT (→ MEMORY.md)"
      echo "$PERMANENT" | sed 's/^/  │ /'
      echo "  └─"
    fi
    if [[ -n "$MONTHLY" ]]; then
      echo "  ┌─ MONTHLY (→ resumen)"
      echo "$MONTHLY" | sed 's/^/  │ /'
      echo "  └─"
    fi
    echo ""
    continue
  fi
  
  facts_count=0
  destinations=()
  
  # Append to MEMORY.md if we have permanent facts
  if [[ -n "$PERMANENT" ]]; then
    echo "" >> "$MEMORY_FILE"
    echo "## Facts from $filename" >> "$MEMORY_FILE"
    echo "$PERMANENT" >> "$MEMORY_FILE"
    echo "  ✅ Added to MEMORY.md"
    facts_count=$((facts_count + $(echo "$PERMANENT" | wc -l)))
    destinations+=("MEMORY.md")
  fi
  
  # Append to monthly summary if we have monthly facts
  if [[ -n "$MONTHLY" ]]; then
    CURRENT_MONTH=$(date +%Y-%m)
    MONTH_SUMMARY="$MEMORY_DIR/${CURRENT_MONTH}-resumen.md"
    
    # Ensure monthly summary exists
    if [[ ! -f "$MONTH_SUMMARY" ]]; then
      echo "# $(date +%B\ %Y) Summary" > "$MONTH_SUMMARY"
      echo "" >> "$MONTH_SUMMARY"
      echo "## Daily Highlights" >> "$MONTH_SUMMARY"
    fi
    
    echo "" >> "$MONTH_SUMMARY"
    echo "### $filename" >> "$MONTH_SUMMARY"
    echo "$MONTHLY" >> "$MONTH_SUMMARY"
    echo "  ✅ Added to monthly summary"
    facts_count=$((facts_count + $(echo "$MONTHLY" | wc -l)))
    destinations+=("$CURRENT_MONTH-resumen.md")
  fi
  
  # Mark as processed
  relative_path="memory/$filename"
  destinations_json=$(printf '%s\n' "${destinations[@]}" | jq -R . | jq -s .)
  TRACKING_DATA=$(echo "$TRACKING_DATA" | jq \
    --arg path "$relative_path" \
    --arg date "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
    --argjson count "$facts_count" \
    --argjson dests "$destinations_json" \
    '.[$path] = {
      "processed": true,
      "processedAt": $date,
      "factsExtracted": $count,
      "destinations": $dests
    }')
  
  echo "  ✅ Processed ($facts_count facts)"
  echo ""
done

# Save tracking data (skip in preview mode)
if [[ "$PREVIEW_MODE" != "true" ]]; then
  echo "$TRACKING_DATA" | jq > "$TRACKING_FILE"
  echo "✅ Processing complete"
else
  echo "✅ Preview complete - no changes made"
  echo "   Run without --preview to apply changes"
fi
