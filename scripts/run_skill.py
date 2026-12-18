#!/usr/bin/env python3
"""Python runner and input validator for mob-offline-first-local-sync."""

import argparse
import json
import sys
from pathlib import Path
from typing import Any, Dict, List

SKILL_SPEC: Dict[str, Any] = json.loads(r"""{
  "id": "080",
  "slug": "mob-offline-first-local-sync",
  "title": "Offline-First Mobile Data Storage and Conflict-Safe Background Sync",
  "description": "Engineers resilient offline-first mobile storage with local SQLite/Room/WatermelonDB persistence, mutation outboxes, and conflict-safe background synchronization.",
  "category": "Mobile, Desktop & Extensions",
  "language": "en",
  "nd30Compliant": false,
  "inputsRequired": [
    {
      "field": "Local Storage Engine",
      "detail": "Room (Android), SwiftData/CoreData/GRDB (iOS), SQLite/Drift (Flutter), or WatermelonDB/OP-SQLite (RN)."
    },
    {
      "field": "Sync Protocol",
      "detail": "Delta pull cursor/watermark API, batch push endpoint, and conflict policy."
    },
    {
      "field": "Data Volume & Retention",
      "detail": "Expected record counts, attachment caching, and local eviction rules."
    },
    {
      "field": "Background Constraints",
      "detail": "Network type requirements (Wi-Fi vs cellular), battery rules, and sync frequency."
    }
  ],
  "workflowSteps": [
    {
      "stepTitle": "Design Local Schema and Sync Metadata",
      "actions": [
        "Add id (UUIDv4), updated_at, sync_status (synced, pending, failed), and version/etag columns to entities.",
        "Create a persistent outbox_mutations table storing operation type, payload JSON, idempotency key, and retry count."
      ]
    },
    {
      "stepTitle": "Implement Optimistic Local Writes",
      "actions": [
        "Write entity changes and outbox entries inside a single atomic SQLite transaction.",
        "Emit reactive DB query streams to the UI immediately so offline edits feel instantaneous."
      ]
    },
    {
      "stepTitle": "Build Idempotent Push and Delta Pull Engine",
      "actions": [
        "Flush pending outbox mutations in FIFO order with exponential backoff + jitter on transient 5xx/network errors.",
        "Pull server changes using a monotonic cursor (last_synced_at or sequence_id) and upsert within a transaction."
      ]
    },
    {
      "stepTitle": "Implement Conflict Detection and Resolution",
      "actions": [
        "Send base version/ETag on updates so the server can detect stale writes and return 409 Conflict.",
        "Apply the chosen policy (Last-Write-Wins, server-wins, or user merge prompt) and mark resolved state."
      ]
    },
    {
      "stepTitle": "Schedule OS Background Sync Tasks",
      "actions": [
        "Use WorkManager (Connected network constraint) on Android and BGAppRefreshTask/BGProcessingTask on iOS.",
        "Test airplane-mode toggles, mid-sync app kills, and 409 conflict scenarios."
      ]
    }
  ],
  "rules": [
    "Retry backoff formula: delay = min(maxDelay, baseDelay * 2^attempt) + randomJitter(0..1000ms).",
    "Never delete an outbox item until the server returns 2xx or a non-retryable 4xx error is explicitly handled.",
    "Always run pull-merge and outbox-cleanup inside database transactions to prevent partial state."
  ],
  "pitfalls": [
    "Using client device wall-clock time for Last-Write-Wins without server-assigned monotonic timestamps.",
    "Retrying 400/422 validation errors infinitely and blocking the entire outbox queue.",
    "Syncing large binary attachments inside the JSON outbox instead of separate chunked/resumable uploads."
  ],
  "checklist": [
    "Local DB schema with sync metadata and atomic outbox_mutations table.",
    "Idempotent push/pull sync engine with exponential backoff and conflict handling.",
    "OS-native background task registration (WorkManager / BGTaskScheduler).",
    "Automated tests covering offline writes, mid-sync termination, and 409 conflict resolution."
  ]
}""")


def build_template() -> Dict[str, str]:
    """Create starter JSON keyed by every required field."""
    return {item["field"]: "" for item in SKILL_SPEC["inputsRequired"]}


def validate_payload(payload: Dict[str, Any]) -> Dict[str, Any]:
    """Validate input JSON against required fields."""
    missing: List[str] = []
    present: List[str] = []
    for item in SKILL_SPEC["inputsRequired"]:
        field = item["field"]
        val = payload.get(field)
        if val is None or (isinstance(val, str) and not val.strip()):
            missing.append(field)
        else:
            present.append(field)
    total = len(SKILL_SPEC["inputsRequired"])
    score = round((len(present) / total) * 100, 1) if total else 100.0
    return {
        "skill": SKILL_SPEC["slug"],
        "ready": len(missing) == 0,
        "readinessPercent": score,
        "presentFields": present,
        "missingFields": missing,
    }


def render_runbook(payload: Dict[str, Any]) -> str:
    """Render structured Markdown runbook from supplied inputs."""
    lines = [
        f"# Runbook: [{SKILL_SPEC['id']}] {SKILL_SPEC['title']}",
        f"- Category: {SKILL_SPEC['category']}",
        "",
        "## Provided Inputs",
    ]
    for item in SKILL_SPEC["inputsRequired"]:
        field = item["field"]
        lines.append(f"- **{field}**: {payload.get(field, '<missing>')}")
    lines.append("")
    lines.append("## Workflow Steps")
    for idx, step in enumerate(SKILL_SPEC["workflowSteps"], start=1):
        lines.append(f"{idx}. **{step['stepTitle']}**")
        for act in step["actions"]:
            lines.append(f"   - {act}")
    lines.append("")
    lines.append("## Checklist")
    for chk in SKILL_SPEC["checklist"]:
        lines.append(f"- [ ] {chk}")
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description=f"Runner for {SKILL_SPEC['slug']}")
    parser.add_argument("--info", action="store_true")
    parser.add_argument("--checklist", action="store_true")
    parser.add_argument("--template", metavar="FILE")
    parser.add_argument("--validate", metavar="FILE")
    parser.add_argument("--runbook", metavar="FILE")
    args = parser.parse_args()

    if args.template:
        out_path = Path(args.template)
        out_path.write_text(json.dumps(build_template(), indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"Wrote starter input template to {out_path}")
        return 0
    if args.validate:
        data = json.loads(Path(args.validate).read_text(encoding="utf-8"))
        report = validate_payload(data)
        print(json.dumps(report, indent=2, ensure_ascii=False))
        return 0 if report["ready"] else 2
    if args.runbook:
        data = json.loads(Path(args.runbook).read_text(encoding="utf-8"))
        print(render_runbook(data))
        return 0
    if args.checklist:
        for idx, chk in enumerate(SKILL_SPEC["checklist"], start=1):
            print(f"{idx}. [ ] {chk}")
        return 0

    print(json.dumps({
        "id": SKILL_SPEC["id"],
        "slug": SKILL_SPEC["slug"],
        "title": SKILL_SPEC["title"],
        "category": SKILL_SPEC["category"],
        "requiredInputCount": len(SKILL_SPEC["inputsRequired"]),
        "workflowStepCount": len(SKILL_SPEC["workflowSteps"]),
    }, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
