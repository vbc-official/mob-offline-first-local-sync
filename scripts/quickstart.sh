#!/usr/bin/env bash
set -euo pipefail

SKILL_ID="080"
SKILL_SLUG="mob-offline-first-local-sync"
REPO_URL="https://github.com/vbc-official/mob-offline-first-local-sync.git"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

show_help() {
  cat <<EOF
Usage: bash scripts/quickstart.sh [--info | --inputs | --checklist | --template FILE | --validate FILE | --install DIR]
Skill: [${SKILL_ID}] ${SKILL_SLUG}
EOF
}

show_info() {
  printf 'Skill ID: %s\n' "${SKILL_ID}"
  printf 'Slug:     %s\n' "${SKILL_SLUG}"
  printf 'Repo:     %s\n' "${REPO_URL}"
}

show_inputs() {
  printf 'Required inputs for %s:\n' "${SKILL_SLUG}"
  printf '  - %s: %s\n' "Local Storage Engine" "Room (Android), SwiftData/CoreData/GRDB (iOS), SQLite/Drift (Flutter), or WatermelonDB/OP-SQLite (RN)."
  printf '  - %s: %s\n' "Sync Protocol" "Delta pull cursor/watermark API, batch push endpoint, and conflict policy."
  printf '  - %s: %s\n' "Data Volume & Retention" "Expected record counts, attachment caching, and local eviction rules."
  printf '  - %s: %s\n' "Background Constraints" "Network type requirements (Wi-Fi vs cellular), battery rules, and sync frequency."
}

show_checklist() {
  printf 'Verification checklist for %s:\n' "${SKILL_SLUG}"
  printf '%s\n' "1. [ ] Local DB schema with sync metadata and atomic outbox_mutations table."
  printf '%s\n' "2. [ ] Idempotent push/pull sync engine with exponential backoff and conflict handling."
  printf '%s\n' "3. [ ] OS-native background task registration (WorkManager / BGTaskScheduler)."
  printf '%s\n' "4. [ ] Automated tests covering offline writes, mid-sync termination, and 409 conflict resolution."
}

MODE="${1:---info}"
case "${MODE}" in
  --help|-h) show_help ;;
  --info) show_info ;;
  --inputs) show_inputs ;;
  --checklist) show_checklist ;;
  --template)
    OUT_FILE="${2:-input-template.json}"
    if command -v python >/dev/null 2>&1; then python "${SCRIPT_DIR}/run_skill.py" --template "${OUT_FILE}"; else node "${SCRIPT_DIR}/validate_skill.js" --template "${OUT_FILE}"; fi
    ;;
  --validate)
    IN_FILE="${2:?Missing input JSON file path}"
    if command -v python >/dev/null 2>&1; then python "${SCRIPT_DIR}/run_skill.py" --validate "${IN_FILE}"; else node "${SCRIPT_DIR}/validate_skill.js" --validate "${IN_FILE}"; fi
    ;;
  --install)
    TARGET_DIR="${2:-.agents/skills/${SKILL_SLUG}}"
    git clone "${REPO_URL}" "${TARGET_DIR}"
    ;;
  *)
    show_help
    exit 1
    ;;
esac
