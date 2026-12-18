---
name: mob-offline-first-local-sync
description: >-
  Use when: Building mobile apps that must read and write reliably in zero-connectivity environments. Engineers resilient offline-first mobile storage with local SQLite/Room/WatermelonDB persistence, mutation outboxes, and conflict-safe background synchronization. Produces: Local DB schema with sync metadata and atomic outbox_mutations table. | Kích hoạt khi cần: Lưu trữ Dữ liệu Mobile Offline-First và Đồng bộ Nền An toàn Xung đột - Xây dựng tầng lưu trữ mobile offline-first bền bỉ với SQLite/Room/WatermelonDB cục bộ, hàng đợi mutation outbox và đồng bộ nền xử lý xung đột an toàn..
---

# Offline-First Mobile Data Storage and Conflict-Safe Background Sync (Lưu trữ Dữ liệu Mobile Offline-First và Đồng bộ Nền An toàn Xung đột)

> **Language Rule / Quy tắc ngôn ngữ:** Respond in the user's language (English or Vietnamese) or bilingually when requested.
> **Category / Danh mục:** Mobile, Desktop & Extensions | **Repository:** `vbc-official/mob-offline-first-local-sync`
> **VI Summary:** Xây dựng tầng lưu trữ mobile offline-first bền bỉ với SQLite/Room/WatermelonDB cục bộ, hàng đợi mutation outbox và đồng bộ nền xử lý xung đột an toàn.

## 1. When to Use / Khi nào kích hoạt
- Building mobile apps that must read and write reliably in zero-connectivity environments.
- Designing a mutation queue (outbox) with idempotent retries and conflict resolution.
- Integrating Android WorkManager or iOS BGTaskScheduler for background sync.

## 2. Core Principles & Standards / Nguyên tắc & Tiêu chuẩn
- Make the local database the single source of truth for all UI queries; network responses update the local DB.
- Record local writes in an ordered, durable outbox table with client-generated UUIDs and idempotency keys.
- Use deterministic conflict resolution (server timestamps, version vectors, or field-level LWW) rather than silent overwrites.

## 3. Required Inputs / Dữ liệu đầu vào
| Input Field | Requirement & Format |
| :--- | :--- |
| **Local Storage Engine** | Room (Android), SwiftData/CoreData/GRDB (iOS), SQLite/Drift (Flutter), or WatermelonDB/OP-SQLite (RN). |
| **Sync Protocol** | Delta pull cursor/watermark API, batch push endpoint, and conflict policy. |
| **Data Volume & Retention** | Expected record counts, attachment caching, and local eviction rules. |
| **Background Constraints** | Network type requirements (Wi-Fi vs cellular), battery rules, and sync frequency. |

## 4. Step-by-Step Workflow / Quy trình thực hiện
### Step 1: Design Local Schema and Sync Metadata
  - Add id (UUIDv4), updated_at, sync_status (synced, pending, failed), and version/etag columns to entities.
  - Create a persistent outbox_mutations table storing operation type, payload JSON, idempotency key, and retry count.

### Step 2: Implement Optimistic Local Writes
  - Write entity changes and outbox entries inside a single atomic SQLite transaction.
  - Emit reactive DB query streams to the UI immediately so offline edits feel instantaneous.

### Step 3: Build Idempotent Push and Delta Pull Engine
  - Flush pending outbox mutations in FIFO order with exponential backoff + jitter on transient 5xx/network errors.
  - Pull server changes using a monotonic cursor (last_synced_at or sequence_id) and upsert within a transaction.

### Step 4: Implement Conflict Detection and Resolution
  - Send base version/ETag on updates so the server can detect stale writes and return 409 Conflict.
  - Apply the chosen policy (Last-Write-Wins, server-wins, or user merge prompt) and mark resolved state.

### Step 5: Schedule OS Background Sync Tasks
  - Use WorkManager (Connected network constraint) on Android and BGAppRefreshTask/BGProcessingTask on iOS.
  - Test airplane-mode toggles, mid-sync app kills, and 409 conflict scenarios.

## 5. Rules, Formulas & Guardrails / Quy tắc kiểm soát
- Retry backoff formula: delay = min(maxDelay, baseDelay * 2^attempt) + randomJitter(0..1000ms).
- Never delete an outbox item until the server returns 2xx or a non-retryable 4xx error is explicitly handled.
- Always run pull-merge and outbox-cleanup inside database transactions to prevent partial state.

## 6. Common Pitfalls & Verification Checklist / Lỗi thường gặp & Checklist nghiệm thu
### Common Pitfalls to Avoid
- [!] Using client device wall-clock time for Last-Write-Wins without server-assigned monotonic timestamps.
- [!] Retrying 400/422 validation errors infinitely and blocking the entire outbox queue.
- [!] Syncing large binary attachments inside the JSON outbox instead of separate chunked/resumable uploads.

### Verification Checklist
- [ ] Local DB schema with sync metadata and atomic outbox_mutations table.
- [ ] Idempotent push/pull sync engine with exponential backoff and conflict handling.
- [ ] OS-native background task registration (WorkManager / BGTaskScheduler).
- [ ] Automated tests covering offline writes, mid-sync termination, and 409 conflict resolution.
