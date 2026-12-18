#!/usr/bin/env node
"use strict";

const fs = require("fs");
const path = require("path");

const SKILL_SPEC = {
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
};

function buildTemplate() {
  const tpl = {};
  for (const item of SKILL_SPEC.inputsRequired) {
    tpl[item.field] = "";
  }
  return tpl;
}

function validateInput(payload) {
  const present = [];
  const missing = [];
  for (const item of SKILL_SPEC.inputsRequired) {
    const val = payload[item.field];
    if (val === undefined || val === null || String(val).trim() === "") missing.push(item.field);
    else present.push(item.field);
  }
  const total = SKILL_SPEC.inputsRequired.length;
  const score = total > 0 ? Math.round((present.length / total) * 1000) / 10 : 100;
  return { slug: SKILL_SPEC.slug, ready: missing.length === 0, readinessPercent: score, presentFields: present, missingFields: missing };
}

function main() {
  const args = process.argv.slice(2);
  const tplIdx = args.indexOf("--template");
  if (tplIdx !== -1 && args[tplIdx + 1]) {
    const target = path.resolve(args[tplIdx + 1]);
    fs.writeFileSync(target, JSON.stringify(buildTemplate(), null, 2) + "\n", "utf8");
    console.log("Created template:", target);
    return;
  }
  const valIdx = args.indexOf("--validate");
  if (valIdx !== -1 && args[valIdx + 1]) {
    const result = validateInput(JSON.parse(fs.readFileSync(path.resolve(args[valIdx + 1]), "utf8")));
    console.log(JSON.stringify(result, null, 2));
    if (!result.ready) process.exitCode = 2;
    return;
  }
  if (args.includes("--checklist")) {
    SKILL_SPEC.checklist.forEach((item, i) => console.log(`${i + 1}. [ ] ${item}`));
    return;
  }
  console.log(JSON.stringify({
    id: SKILL_SPEC.id,
    slug: SKILL_SPEC.slug,
    title: SKILL_SPEC.title,
    category: SKILL_SPEC.category,
    requiredFields: SKILL_SPEC.inputsRequired.map((x) => x.field),
  }, null, 2));
}

if (require.main === module) {
  main();
}

module.exports = { SKILL_SPEC, buildTemplate, validateInput };
