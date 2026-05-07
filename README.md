# codex-setup

`~/.codex`의 이식 가능한 기본 설정을 다시 세팅하는 Bash 스크립트 모음이다.

이 repo의 목적은 현재 머신의 Codex 사용 습관 중 재현 가능한 부분만 남기는 것이다. 인증, 로그, MCP credential, 설치된 skill처럼 개인 환경이나 다른 repo에 묶인 상태는 복사하지 않는다.

## Files

- `setup-codex.sh`: `~/.codex` 기본 설정과 루트 프롬프트를 생성한다.

## What It Sets Up

`setup-codex.sh`는 아래 파일만 생성하거나 갱신한다.

- `~/.codex/config.toml`
- `~/.codex/AGENTS.md`
- `~/.codex/agent.md`

기존 파일이 있고 내용이 달라질 경우, 덮어쓰기 전에 `~/.codex/backups/setup-codex-YYYYMMDD-HHMMSS/` 아래로 백업한다.

## What It Excludes

다른 환경에서 그대로 복사하면 안 되는 상태는 의도적으로 제외한다.

- `auth.json`, `installation_id`
- history, logs, cache, state database
- memories, generated images
- MCP servers and credentials
- local repository trust entries
- installed skills
- repo-specific approved command rules

## Usage

먼저 dry-run으로 변경 범위를 확인한다.

```bash
./setup-codex.sh --dry-run
```

기본 설정과 루트 프롬프트만 적용한다.

```bash
./setup-codex.sh
```

기존 `skills/`와 `rules/default.rules`도 제거하고 싶으면 `--prune-extras`를 사용한다. 실제 삭제하지 않고 backup 디렉터리로 이동한다.

```bash
./setup-codex.sh --prune-extras
```

다른 경로에 테스트 설치하려면 `CODEX_HOME`을 지정한다.

```bash
CODEX_HOME=/tmp/codex-test ./setup-codex.sh --prune-extras
```

## Verification

스크립트 문법 확인:

```bash
bash -n setup-codex.sh
```

TOML 파싱 확인:

```bash
python3 -c 'import pathlib, tomllib; tomllib.loads(pathlib.Path.home().joinpath(".codex/config.toml").read_text())'
```

macOS에서 기본 `python3`가 `tomllib`를 제공하지 않으면 최신 Python을 사용한다.

```bash
/opt/homebrew/bin/python3.14 -c 'import pathlib, tomllib; tomllib.loads(pathlib.Path.home().joinpath(".codex/config.toml").read_text())'
```
