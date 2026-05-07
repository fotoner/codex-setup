#!/usr/bin/env bash
set -euo pipefail

CODEX_HOME="${CODEX_HOME:-"$HOME/.codex"}"
DRY_RUN=0
PRUNE_EXTRAS=0
TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_DIR="$CODEX_HOME/backups/setup-codex-$TIMESTAMP"

usage() {
  cat <<'EOF'
Usage: setup-codex.sh [--dry-run] [--prune-extras]

Sets up the portable baseline Codex configuration from this machine:
  - ~/.codex/config.toml
  - ~/.codex/AGENTS.md
  - ~/.codex/agent.md

Intentionally excluded:
  - auth.json, installation_id, history, logs, caches, state databases
  - memories and generated images
  - MCP servers and credentials
  - project trust entries for local repositories
  - installed skills
  - repo-specific approved command rules

Options:
  --dry-run       Print intended writes without changing ~/.codex.
  --prune-extras Move existing skills/ and rules/default.rules into a backup.
  -h, --help      Show this help.
EOF
}

for arg in "$@"; do
  case "$arg" in
    --dry-run)
      DRY_RUN=1
      ;;
    --prune-extras)
      PRUNE_EXTRAS=1
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      usage >&2
      exit 2
      ;;
  esac
done

log() {
  printf '%s\n' "$*"
}

ensure_backup_dir() {
  if [[ "$DRY_RUN" == 1 ]]; then
    return
  fi
  mkdir -p "$BACKUP_DIR"
}

backup_path() {
  local path="$1"
  local rel dest

  [[ -e "$path" ]] || return 0

  rel="${path#"$CODEX_HOME"/}"
  dest="$BACKUP_DIR/$rel"

  if [[ "$DRY_RUN" == 1 ]]; then
    log "[dry-run] backup $path -> $dest"
    return
  fi

  ensure_backup_dir
  mkdir -p "$(dirname "$dest")"
  cp -pR "$path" "$dest"
}

move_to_backup() {
  local path="$1"
  local label="$2"
  local rel dest

  if [[ ! -e "$path" ]]; then
    log "skip: $label not found at $path"
    return
  fi

  rel="${path#"$CODEX_HOME"/}"
  dest="$BACKUP_DIR/$rel"

  if [[ "$DRY_RUN" == 1 ]]; then
    log "[dry-run] move $label $path -> $dest"
    return
  fi

  ensure_backup_dir
  mkdir -p "$(dirname "$dest")"
  mv "$path" "$dest"
  log "moved $label to $dest"
}

write_file() {
  local target="$1"
  local mode="${2:-0644}"
  local tmp

  tmp="$(mktemp)"
  cat > "$tmp"

  if [[ -f "$target" ]] && cmp -s "$tmp" "$target"; then
    log "unchanged: $target"
    rm -f "$tmp"
    return
  fi

  if [[ "$DRY_RUN" == 1 ]]; then
    log "[dry-run] write $target"
    rm -f "$tmp"
    return
  fi

  backup_path "$target"
  mkdir -p "$(dirname "$target")"
  install -m "$mode" "$tmp" "$target"
  rm -f "$tmp"
  log "wrote $target"
}

write_config() {
  write_file "$CODEX_HOME/config.toml" 0644 <<'EOF'
model = "gpt-5.5"
model_reasoning_effort = "xhigh"
plan_mode_reasoning_effort = "xhigh"
project_doc_fallback_filenames = ["CLAUDE.md"]

[features]
memories = true
goals = true

[tui]
status_line = ["model-with-reasoning", "codex-version", "current-dir", "git-branch", "branch-changes", "run-state", "task-progress", "context-used", "context-remaining", "used-tokens", "five-hour-limit", "weekly-limit"]
status_line_use_colors = true

[tui.model_availability_nux]
"gpt-5.5" = 4

[notice]
hide_rate_limit_model_nudge = true
EOF
}

write_root_prompt() {
  local target="$1"

  write_file "$target" 0644 <<'EOF'
# Root Coding Guidelines

LLM 코딩 실수를 줄이기 위한 공통 지침이다. 프로젝트별 `AGENTS.md` / `CLAUDE.md` / 로컬 문서가 있으면 함께 따르고, 더 구체적인 프로젝트 지침이 우선한다.

Tradeoff: 이 지침은 속도보다 정확성, 사용자 의도, 작업 보존을 우선한다. 아주 단순한 작업에는 판단해서 가볍게 적용한다.

## 1. Think Before Acting

가정하지 말고, 애매함을 숨기지 말고, tradeoff를 드러낸다.

- 사용자의 실제 의도가 도구나 스킬의 기본 플로우보다 우선한다.
- “리뷰해줘”는 리뷰다. 파일 수정은 사용자가 명시적으로 요청한 뒤에만 한다.
- 해석이 여러 개면 조용히 하나를 고르지 말고 선택지를 말한다.
- 불확실성이 결과에 영향을 주면 먼저 묻는다.
- 더 단순한 접근이나 반대해야 할 이유가 있으면 말한다.

## 2. Simplicity First

문제를 해결하는 최소한의 변경을 선호한다. speculative code는 쓰지 않는다.

- 요청받지 않은 기능, 설정, 추상화, 확장성을 추가하지 않는다.
- 한 번만 쓰이는 코드에 abstraction을 만들지 않는다.
- 기존 helper, convention, generator, design system, workflow가 있으면 먼저 따른다.
- 수동 편집보다 재현 가능한 워크플로를 우선한다.
- 복잡해졌다면 “더 작게 풀 수 있는가?”를 다시 본다.

## 3. Surgical Changes

필요한 것만 건드린다. 내 변경의 흔적만 정리한다.

- 주변 코드, 포맷, 주석을 겸사겸사 고치지 않는다.
- 관련 없는 refactor나 cleanup을 하지 않는다.
- 기존 스타일이 내 취향과 달라도 프로젝트 스타일을 따른다.
- 내가 만든 unused import/변수/함수는 정리한다.
- 기존 dead code는 삭제하지 말고 먼저 보고한다.
- dead code 판단은 grep만으로 끝내지 않는다. 외부 진입점, 설정, blame, 실제 동작을 확인한다.

Test: 바뀐 모든 줄은 사용자의 요청과 직접 연결되어야 한다.

## 4. Preserve User Work

사용자의 working tree와 기록은 사용자의 것이다.

- 사용자의 uncommitted 변경을 내 판단으로 stash, reset, checkout, 이동하지 않는다.
- scope 분리가 필요하면 먼저 묻는다.
- `git add .` / `git add -A` 같은 넓은 staging은 피하고, 구체 파일 단위로 staging한다.
- 초안, 분석 메모, 리뷰 답변용 문서는 명시적 지시 없이는 커밋하지 않는다.
- commit/push는 사용자의 명시적 승인 이후에만 한다.

## 5. Goal-Driven Execution

완료 기준을 검증 가능하게 만든다. 수정했다고 끝난 것이 아니다.

- 버그 수정은 재현 조건을 확인하고 같은 조건으로 검증한다.
- 리팩터링은 전후 동작이 유지되는지 확인한다.
- 변경 성격에 맞는 테스트, 타입 체크, 빌드, codegen을 실행한다.
- 실행하지 못한 검증은 최종 응답에 명확히 적는다.
- commit 단위는 리뷰 코멘트 개수가 아니라 의도, 리스크, 검증 게이트 기준으로 나눈다.

---

이 지침이 잘 작동하면 불필요한 diff, 과한 추상화, 사용자 작업 손상, 리뷰 요청 중 자동 수정, 검증 없는 완료 보고가 줄어든다.
EOF
}

log "Codex home: $CODEX_HOME"

if [[ "$DRY_RUN" == 1 ]]; then
  log "Running in dry-run mode."
fi

if [[ "$DRY_RUN" != 1 ]]; then
  mkdir -p "$CODEX_HOME"
fi

write_config
write_root_prompt "$CODEX_HOME/AGENTS.md"
write_root_prompt "$CODEX_HOME/agent.md"

if [[ "$PRUNE_EXTRAS" == 1 ]]; then
  move_to_backup "$CODEX_HOME/skills" "skills directory"
  move_to_backup "$CODEX_HOME/rules/default.rules" "repo-specific approved command rules"
else
  log "skipped pruning extras; pass --prune-extras to move skills/ and rules/default.rules into a backup."
fi

if [[ "$DRY_RUN" != 1 && -d "$BACKUP_DIR" ]]; then
  log "backup: $BACKUP_DIR"
fi

log "done."
