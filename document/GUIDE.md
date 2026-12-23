# llmemory

자기성장형 에이전트의 메모리 CLI. `<state-root>/cortex/` 의 markdown 노트를
`<state-root>/data/memory.db` (SQLite + FTS5) 와 동기화해 검색·연상 탐색·재구조화를 한다.

llmemory 는 anchor-free — `--home <state-root>` 로 상태 위치만 주면 binary 위치와
무관하게 동작한다. 상태(사용자 지식)는 이 패키지 밖에 있다.

## 첫 사용

```
llmemory init --home <state-root>
```

`data/` 와 `cortex/` 를 만들고 빈 schema 를 적용한다. idempotent — 기존 상태는 보존된다.

함께 두 가지가 심긴다:
- `<state-root>/README.md` — 이 문서의 파생 카피(뇌 *바깥*의 매뉴얼). 매 init 갱신.
- **기본 지식(seed)** — 배포본이 싣고 오는 `locked: true` 노트(뇌 *안*의 지식).
  특별한 자리가 없다 — 배포본이 주는 주소에 그냥 앉고, 일반 노트라서 연상 하강으로 인출된다.

바이너리를 올린 뒤 기존 brain 에 이 둘을 다시 적용하려면:

```
llmemory update --home <state-root>
```

스키마 마이그레이션을 적용하고, README 를 갱신하고, 기본 지식을 배포본으로 다시 쓰고, 재색인한다.
**범위는 기본 지식의 id 뿐** — 저작한 노트는 절대 안 건드리고, 무엇도 삭제하지 않는다.

**기본 지식의 id 는 항상 출고본이다** — 고쳐놨어도 다시 덮이고(`refreshed` 로 보고된다),
사람이 지웠어도 되살아난다. 로컬 분기가 필요하면 내용을 **새 id 노트로 복제하라**.
기본 지식을 원하지 않는 brain 은 매 호출에 `--no-seed` 를 준다 (brain 이 기억하는 설정이 아니다).

기본 지식 노트는 frontmatter 에 **`seed: true`** 를 달고 온다. 이게 "이 자리는 배포본의 것"이라는
유일한 표식이고, 전용 디렉터리 없이도 남의 노트와 구별되는 이유다. 그래서 배포본이 새로 추가한 id 를
**이미 저작 노트가 차지하고 있으면 충돌**이다 — 그땐 *아무것도 심지 않고* 충돌한 id 를 나열하며 exit 1
한다. 그 노트를 다른 id 로 옮기거나, 정말 덮을 거면 `--force`.

**`update` 는 복사가 아니라 대조다.** 배포본이 싣고 오는 id 만 훑으면 *더 이상 안 싣게 된* id 는 영영
안 보인다 — 아무도 갱신하지 않고 아무도 못 찾는데 계속 배포본 것이라고 주장하는 노트가 남는다. 그런
id 는 **`cortex/.trash/` 로 옮기고 `retired` 로 보고**한다 (지우지 않는다 — 배포본은 자기 사본의
소유를 놓을 뿐, 사람이 남긴 것을 없앨 자리가 아니다). 계속 갖고 싶으면 `seed: true` 줄을 지워
자기 노트로 삼으면 된다.
`locked` 는 "operations 수정 차단" 그 이상을 의미하지 않는다(소유권 아님).

## 호출 패턴

```
llmemory <subcommand> [options] --home <state-root>
```

**중요**: `--home` 은 subcommand 뒤에. swift-argument-parser 가 leaf option 이라
앞에 두면 `Unknown option '--home'` 으로 거절된다.

## 명령 그룹

전부 `--help` 가 가이드이며, 모든 subcommand 에 abstract + discussion + example 이
들어있다. 첫 표면은 항상 help.

```
llmemory --help                                  # 전체 그룹
llmemory query --help                            # 그룹 안내
llmemory query search --help                     # 옵션 + 예시
llmemory operations vocab --home <state-root>           # 최신 op 카탈로그
llmemory operations describe <op> --home <state-root>   # op 별 field schema + 예시
```

정본 철자는 `operations`, 축약 `ops` 도 같은 그룹에 닿는다 (alias).

| 그룹 | 역할 |
|------|------|
| `init` | 최초 setup (idempotent) — 스키마 + README + 기본 지식 |
| `update` | 기존 brain 을 이 바이너리로 이행 — 스키마·README·기본 지식 (저작 노트 불침범) |
| `query` | 읽기 — search / get / related / neighbors / entity / structure / stats / list / tree / history / lint / enrichment / template |
| `operations` | 쓰기 — apply / dry-run (atomic transaction) / vocab / describe |
| `index` | DB 유지보수 — build / verify (integrity/sources/terms) / vector |
| `consolidate` | 주기 정리 (관심사 분리) — integrate(A 비파괴) / homeostasis(H 메타가소성 틱) / candidates / report |
| `genome` | 가소성 파라미터 — list(카탈로그·현재값·provenance) / history(변이 이력) / shadow(후보값 offline reranking) |

## 인출 표면 — 연상 하강 (retrieval descent)

읽기 표면은 두 부류다. **연상 표면**(related / search / neighbors / entity)은 다음
탐색을 결정할 수 있는 정보 — 모든 히트의 `summary`, anchor 의 이웃 — 를 출력에
동반한다. 나머지(get / list / stats / …)는 각자의 역할(본문 읽기·열거·관측)만 한다.

표준 하강 루프 — 충분한 지식에 도달할 때까지:

```
1. 진입   query related --input '{"text":"<태스크 맥락>"}' --json     # cue 기반 연상
          (또는 키워드가 명확하면 query search "<키워드>" --json)
2. 본문   query get <id>                                              # 후보 읽기
3. 하강   query neighbors --id <id> --json                            # anchor 의 이웃 → 다음 hop
4. 반복   2–3 을 summary 를 보고 판단하며 반복
```

출력 파싱은 항상 `--json`. plain 출력은 사람이 읽는 테이블이다.

**대화 맥락에서 관련 노트 찾기** (capture/retrieval agent 의 표준 진입):
```
llmemory query related --input '{"text":"..."}' --json --home <state-root>
```
입력은 `--input` 또는 stdin.

**키워드 FTS 검색**:
```
llmemory query search "transfer" --tag tech --home <state-root>
```

**노트 본문 읽기** (직접 file Read 대신 — id 로 조회, 여러 개 동시 가능):
```
llmemory query get principles --home <state-root>
llmemory query get identity principles tone --home <state-root>
```

**긴 노트의 부분 읽기** (섹션 단위 — search/related 결과의 `section` path 를 그대로 사용):
```
llmemory query get <id> --toc --home <state-root>          # 섹션 목차 + 단어수
llmemory query get <id> --section '## 섹션명' --home <state-root>
llmemory query get <id> --budget 800 --home <state-root>   # 단어 예산까지만 — 어디를 열지 모를 때
```
FTS 인덱스도 섹션 단위 — 검색 결과에 매치 섹션 path 가 실리고(head 매치면 비어있음),
BM25 가 섹션 길이로 정규화돼 긴 멀티토픽 노트가 길이 패널티를 받지 않는다.

낱말은 앞부분으로 맞춘다. 한글로 끝나는 낱말은 끝 두 글자까지 떼고(두 글자는 남긴다) 그 앞부분으로
시작하는 낱말을 모두 찾으므로, `가중치를` 로 찾아도 `가중치가` 라고 쓴 노트가 나온다.

**바로 앞 질문이 순서를 거든다** (priming). 같은 세션이 최근 15분(`activation.window_gap_sec`) 안에 물은
마지막 질문의 낱말을 1/4 무게(`priming.weight`)로 함께 센다. 순서만 바뀌고, 이번 질문에 안 맞는 노트는 나오지
않는다. 세션은 `--session-id` 나 `MEMORY_SESSION_ID` 로 말하고, 말하지 않으면 이번 질문만 본다.

`--budget` 은 섹션 경계에서만 자른다(문장 중간 절단 없음). 잘리면 **잘렸다는 사실이 명시적으로
드러난다** — 생략된 섹션 전부가 단어수와 함께 나열되고, 이어 읽을 `--section` 명령이 그대로
붙는다(JSON 은 `truncated`/`omitted_sections`). 단일 wrapper 헤딩 아래 전부가 들어있는 노트는
wrapper 의 자식 단위로 내려가 자르고, 헤딩이 아예 없는 본문은 자를 경계가 없으므로 통짜로 나온다
— 그건 노트 모양의 문제라 lint(`note-oversized`)가 잡는다.

**기록 없이 둘러보기** (사람이 직접 찾아볼 때 — 뇌의 쓰임에 끼지 않는다):
```
llmemory query search "transfer" --no-record --home <state-root>
```
`search` / `related` / `neighbors` / `get` / `template` 이 받는다. 답은 같고 이 조회는 어디에도 남지 않는다 —
이벤트, 열람 횟수, 다음 검색의 priming, 링크 학습에 안 들어간다. 그 전에 끝난 읽기를 배우는 일은 이때 일어날 수
있는데, 언제 배우든 결과가 같다. 자주 쓰면 셸 함수가 편하다:
```
mem() { llmemory query "$@" --no-record --home <state-root>; }
```

**조건으로 노트 나열** (eager/stale 등 — plain 은 id/title/summary 테이블,
스크립트에서 id 추출은 `--json` 파싱으로):
```
llmemory query list --priority eager --home <state-root>
llmemory query list --tag skill --json --home <state-root>
llmemory query list --tag journal --field affect=high --home <state-root>
```
필터는 AND 조합: `--priority` / `--tag` / `--field` / `--stale` / `--source-stale` / `--limit`.
`--tag` 와 `--field` 는 반복 가능하고 전부 만족해야 걸린다.

**분류는 태그, 주소는 id.** **id 는 파일이 놓인 자리 그 자체다** — `cortex/a/b/c.md` 를 만들면
그 노트의 id 가 `a.b.c` 다. frontmatter 에 `id:` 를 쓰지 않는다(쓰면 못 읽은 줄로 알린다). 주소를 적는
자리가 하나뿐이라 어긋날 두 값이 없고, `index build` 는 파일 위치만 보고 전부 맞춘다.
지식의 분류는 전적으로 태그가 한다 — 하나의 지식이 여러 갈래에 걸치므로 단일 값인 주소로는
분류가 안 된다. 나열과 좁혀 찾기가 태그 위에서 돈다.

**계층은 위치일 뿐이다.** `a.b` 와 `a.b.c` 가 요지/낱개일 수도 아닐 수도 있다 — 주소는
파일을 두는 자리이지 그 지식이 무엇에 관한 것인지의 답이 아니고, 요지/낱개 관계는
`sibling`·`promoted_to` 엣지가 나른다. 지금 어떤 갈래가 있고 각각 몇 개인지는 `query tree`:

```
llmemory query tree --home <state-root>                    # 최상위 접두사와 노트 수
llmemory query tree --prefix journal --home <state-root>   # 그 아래 한 단계
```

접두사는 저장하지 않는다 — `notes.id` 에서 센다.

**커스텀 frontmatter 필드.** frontmatter 는 일급 필드(title/summary/tags/…) 외에
아무 키나 실을 수 있고, 그 값은 `note_extra` 로 투영돼 `--field` 로 질의된다.
`create_note`·`set_frontmatter` 둘 다 op 스키마에 없는 키를 그대로 노트의 필드로 받는다
(한 줄 문자열, 숫자도 문자열로 준다. `set_frontmatter` 에서 값이 `null` 이면 삭제). 파일이 언제나 SSoT 다 —
지식만 옮긴 뇌에서도 이 값은 파일과 함께 따라온다.

**손으로 고친 파일은 줄 단위로 읽힌다.** `index build` 는 파일을 거절하지 않는다. 꼴이 틀린 줄(`tags: a, b`,
`stale: yes`, 닫히지 않은 목록)은 없는 줄로 치고 나머지를 읽은 뒤, 고칠 때까지 매번 파일과 줄 번호로 알린다(exit 1).

```
$ llmemory index build --home <state-root>
ERROR cortex/a/b.md: line 4: 'tags' must be a list in brackets, such as [a, b]
```

- 그런 줄이 있는 파일에는 op 이 거절된다. 다시 쓰면 그 줄이 사라지기 때문이다. 파일을 열어 고치고 다시 부른다.
- frontmatter 가 아예 없는 파일은 제목 없는 노트다. 본문은 그대로 검색된다.
- 이름이 id 가 될 수 없는 파일(`README.md`, `a.b.md`)은 노트가 아니고, 있다고 알린다.
- `cortex/` 가 없거나 그 안의 폴더나 파일을 못 읽으면 아무것도 바꾸지 않는다. 못 본 것은 지워진 것이 아니다.
- `query get` 은 파일을 지금 있는 대로 보여 주고, 검색과 나열은 마지막 `index build` 때의 내용으로 답한다.

**행위가 불러오는 노트.** 노트는 `governs` 에 자기가 다스리는 행위의 이름을 적는다. 그 행위를 하려는 순간,
찾지 않았어도 답 옆에 `governed_by` 로 그 노트의 id 와 title, summary 가 따라온다. 쓰는 법을 다룬 노트는
글을 쓸 때 필요한데, 그때 손에 든 글은 그 노트의 낱말이 아니라서 검색으로는 떠오르지 않기 때문이다.

```
llmemory operations apply --input '{"ops":[{"op":"set_frontmatter","id":"<노트>","fields":{"governs":["create_note","patch_section"]}}],"rationale":"..."}' --home <state-root>
```

- op 이름은 `operations describe <op>`, `dry-run`, `apply`(거절돼도)가 스스로 묻는다. describe 로 제대로 걸렸는지 본다.
- 이름은 소문자로 시작하고 소문자, 숫자, `_` 만 쓴다. op 이 아닌 이름(`commit`, `deploy`)도 적을 수 있고, 그 일을
  하는 쪽이 `query list --governs commit` 으로 묻는다. 꼴이 틀린 이름(`create-note`)은 적을 때도 물을 때도 거절한다.
- 같은 세션이 최근 15분(`activation.window_gap_sec`) 안에 열었거나 받은 노트는 다시 안 준다. 세션은
  `--session-id` 나 `MEMORY_SESSION_ID` 로 알린다. 없으면 매번 준다.
- 합치면 `governs` 도 합쳐지고, 쪼개면 남은 본문이 있는 원본이 갖거나 새 노트가 모두 갖는다. stale 노트는 안 온다.
- 직접 거는 것이라 저절로 늘거나 줄지 않는다. 하나의 행위에 많이 걸수록 덜 읽힌다.

**재주소화는 인용을 데리고 간다.** `migrate_note` 로 id 를 바꾸면 그 id 를 인용하던 모든
노트의 본문이 새 id 로 다시 쓰인다 — 두 표기(`` `id` ``·`[[id]]`) 모두. **옛 id 를 이어주는
alias 는 두지 않는다**: 부채를 쌓는 대신 인용을 정본화한다. 그래서 brain *밖*에 적힌 옛 id
(슬랙·PR 등)는 끊긴다 — 받아들이는 비용이다.

**파일을 직접 옮기면 그게 곧 재주소화다** — 다음 `index build` 가 옛 주소의 행을 지우고 새
주소로 넣는다. 다만 인용은 안 따라가므로, 참조를 살리려면 파일을 손으로 옮기지 말고
`migrate_note` 를 쓴다.

**분화·승격의 사실 엣지**: `split_note` 는 자식들 사이에 `sibling` 을 자동으로 심는다.
승격(낱개 → 요지/면)은 `link_lineage` 로 남긴다 — `propose_link`(안 쓰이면 잊히는 연상 제안)와 달리
weight 1.0 사실 엣지이고 decay 면제다. 방향은 **`src <kind> dst` 를 문장으로 읽는다** — 하나의
"새것→옛것" 규약이 아니다: 원본 journal 이 추출된 노트로 `promoted_to` 되고(src=원본), 대체 노트가
옛것을 `supersedes` 한다(src=새것).

단 **사실성과 랭킹 발언권은 분리**돼 있다: `sibling` 은 저장 weight 1.0 그대로 가족 인식·삭제
가드·decay 면제에 쓰이지만, 연상 표면(related 확장·neighbors)의 랭킹에는 할인돼 들어간다
(`links.sibling_rank_weight`, 기본 0.3). N-clique 의 구성원마다 N-1개 만점 엣지가 생겨 형제가
연상을 도배하고 요지를 밀어내기 때문 — 사실은 남기고 확성기만 뺏는다.

**`linked` 의 순서**: related 의 `linked` 와 `search --expand` 는 매치된 노트 여럿에서 링크를 따라간다.
가까운 것이 먼저고, 같은 거리면 `activation` 이 큰 것이 먼저다. `activation` 은 그 노트로 이어 준
링크를 모두 더한 값이라, 매치된 노트 셋이 함께 인용하는 노트는 3, 하나만 인용하는 노트는 1 이다.

```
llmemory operations apply --input '{"ops":[{"op":"link_lineage","src":"<원본 회차>","dst":"<추출된 원리>","kind":"promoted_to","reason":"..."}],"rationale":"..."}' --home <state-root>
```

**transaction 쓰기**:
```
llmemory operations apply --input '{"ops":[...],"rationale":"..."}' --json --home <state-root>
```
입력은 `--input` 또는 stdin (heredoc).

**주기 정리** (LLM 0) — 관심사별로 분리됨. cadence 가 다르니 따로 호출:
```
llmemory consolidate integrate --home <state-root>   # A: 비파괴 정리·벡터 재생성 (자주, 복구용)
```

## 구조화 문서 (document / template / locked)

대부분 노트는 포맷 없는 지식이지만, *문서*(테크스펙 등)는 정해진 뼈대를 따른다. 동작은
**frontmatter 2필드**가 운반한다:

- `template: <id>` — 이 노트는 그 템플릿 노트의 heading **frame** 을 따른다. operations mutation 이
  frame 을 깨면(필수 섹션 삭제·개명·외래 섹션·순서) 거부된다. 내용·빈 섹션·더 깊은 하위 heading 은 자유.
  정리(split/merge) 후보에서 제외되되 검색·랭킹은 일반 노트와 동일.
- `locked: true` — 봇 전용 operations mutation 차단(사람이 파일 직접 수정). `flag` 등 DB-only 신호는 허용.
  템플릿 노트가 대표 사례. 범용 — 아무 노트에나 붙는다.

```
llmemory query template <template-id> --home <state-root>      # 뼈대 + 섹션별 가이드
# 문서 생성 (content 비우면 frame 이 빈 섹션으로 scaffold):
llmemory operations apply --input '{"ops":[{"op":"create_note","id":"spec....","title":"...","summary":"...","tags":["spec"],"template":"<template-id>"}],"rationale":"..."}' --json --home <state-root>
```

템플릿 frame: 선언된 모든 heading 이 필수다(마커 없음). 선언 레벨은 닫힘(외래 섹션 거부)·순서
보존, 잎 아래(`###`+) 와 섹션 내용은 자유(빈 섹션 OK). heading 매칭은 정규화(NFC·소문자·선행
번호/불릿 제거). 템플릿을 사람이 고쳐 frame 이 바뀌면 `query lint` 의 `template-drift` 가
어긋난 문서를 표면화한다.

## 출력 / Exit code — 레벨 × 포맷 직교

출력은 두 직교 축의 곱이다. **레벨**(데이터 양)과 **포맷**(표현식)은 독립이며,
같은 레벨이면 plain 이든 `--json` 이든 **같은 데이터**를 담는다.

- 레벨: 기본 = 의미 코어(id/title/summary + 랭킹 점수). `--verbose` = +메타데이터
  (타임스탬프·path·tags·라이프사이클 플래그·점수 성분·candidates 상세·related 의
  cooccur/vocab 섹션). 레벨은 모델 구성 단계에서 결정 — 기본 레벨의 JSON 엔
  detail 키 자체가 없다. `--verbose` 는 레벨 차가 실존하는 커맨드에만 있다
  (list / search / get / neighbors / related / candidates).
- 포맷: 기본 = 사람이 읽는 plain 테이블, `--json` = JSON 한 줄 (mutating 명령은
  결과 요약, query 는 데이터). 예외: `consolidate report` 은 plain 전용.
- 디테일이 필요한 소비자는 `--verbose --json` (capture/consolidate 워크플로우가 이 형태).
- stderr: 에러·진단.
- exit code: `0` 정상, `1` 검증 실패 또는 결과 status≠ok, `2` 옵션 누락.

## lint — 유도하는 관측층

`query lint` 는 결정론적 관측이다. **error** = 무결성 위반(고쳐야 함), **warn** = 판단 요청.
llmemory 는 강제하지 않는다 — 규칙을 세워도 운용은 전적으로 agent 가 하므로, 할 수 있는 일은
*큰 범위의 가이드와 가드*, 즉 "이건 문제로 보인다"를 짚고 **다음 hop 을 손에 쥐여주는 것**이다.
그래서 warn 메시지는 판정 근거 수치와 다음 명령을 같이 싣는다("too large" 로 끝나는 경고는
매번 다시 읽히고 매번 무시된다).

분화 정책(brain `knowledge-fragmentation`)을 살리는 룰 셋:

| code | 무엇을 본다 | 왜 |
|------|-----------|-----|
| `note-oversized` | 큰 노트를 한 번 열 때 평균으로 돌려준 양 | 한 질문에 답하려 통째로 로드하는 낭비. 절로 나눠 읽거나 안 여는 큰 노트는 걸리지 않는다 |
| `growth-unbounded` | 날짜 섹션이 쌓이는 성장 *구조* | 크기와 무관 — 시점 문제일 뿐이고, 커진 뒤엔 푸는 비용이 크다. 이미 기간을 id 에 박은 노트(봉인된 버킷)는 제외 |
| `fragment-unlinked` | 파편 가족에 요지·형제 링크가 없음 | 분화가 손실로 끝난 상태. 링크 없는 분할은 정리가 아니다. 가족당 1건으로 보고 |

어느 노트를 줄이거나 나누면 읽는 양이 가장 많이 주는지는 `consolidate candidates --kind costly` 가 답한다.
노트마다 열릴 때 돌려준 단어를 세고(7일마다 절반으로 준다), 하루에 돌려주는 양이 많은 것부터 늘어놓는다.
1,000단어짜리라도 매번 통째로 읽히면 앞에 온다. 늘 읽혀야 마땅한 노트면 `dismiss_candidate kind="costly"` 로 닫는다.

> 가족 인식은 **`sibling` 엣지의 연결 컴포넌트가 1차**다(도구가 심은 사실 — 엣지가 증거라 2개면
> 성립). 어느 컴포넌트에도 안 속한 노트만 이름 stem 으로 묶는다(작명 관례 오라클 — 약하지만 우리
> 관례). 순서가 오탐을 막는다: 한 가족 안에서 더 긴 접두를 공유하는 구성원들이 유령 하위 가족으로
> 재해석되지 않는다. 도구로 쪼갠 가족은 `sibling` 이 직접 심기므로 고립된 채로 태어날 수 없다.

**warn 은 닫을 수 있다 (습관화).** 검토하고 그대로 두기로 했으면
`dismiss_candidate kind="lint:<code>"`. 기각은 **finding 하나에 묶인다** — 한 노트에 같은 코드
finding 이 여럿이면 `finding` 필드로 어느 것인지 지목해야 하고(안 하면 거부), 그 하나만 노트
형태가 의미 있게 달라지거나 corpus 재편이 재개방할 때까지 조용해진다. 코드째 닫히면 나머지 진짜
결함과 나중에 생길 것까지 묻히기 때문이다. 살아있는 finding 이 없는 기각도 거부된다(조용한 no-op
방지). 닫을 방법이 없으면 같은 오탐을 매 사이클 재심하게 된다
(실측: cleaner 가 dangling-ref 59건을 네 회차 연속 전수 재심해 동일 결론에 도달). 억제된 것을
보려면 `--include-dismissed`. **error 는 기각 불가** — 무결성 위반은 의견의 문제가 아니다.

**finding 의 대상은 두 종류다 (`target_scope`/`subject`).** `target_scope=note` 면 `subject` 가 노트 id 이고
`id` 로 기각한다 — 재개방은 그 노트의 형태 발산(탈습관화) 또는 corpus 재편. `target_scope=corpus` 면
어떤 노트도 소유하지 않는 사실(예: 태그 쌍 `tag-pair:금리|금융`)이고 `target` 으로 기각한다 —
노트 형태는 코퍼스 사실의 증거가 아니므로 **재개방은 corpus 재편뿐**이다. 둘을 하나의 note id
슬롯에 밀어넣었던 시절엔 corpus warn 이 `note_id:""` 로 흘러 억제도 기각도 불가능했다 — 카탈로그는
dismissible 이라 광고하는데 문은 닫혀 있는, 습관화가 막으려던 바로 그 상태.

## 원칙

- **Single source of truth**: cortex/ 의 markdown 이 진실. DB 는 파생.
- **본문 통째 덮어쓰기 없음**: 모든 mutation 은 `operations apply` 의 op vocabulary 안에서.
  가장 거친 단위는 `patch_section`.
- **Atomic transaction**: 다중 op 은 한 transaction 으로 묶여 validate → snapshot →
  apply → rollback. 부분 실패 시 새로 만든 파일·DB row 까지 cleanup.
- **Anchor-free**: `--home` 만 받음. 외부 경로 가정 없음.
- **차가움은 비용이 아니다**: 활성 사다리도, "보관하되 숨기는" 층도 없다 — 안 불리는 노트는
  인출 비용을 만들지 않으므로 감출 이유가 없다. `hit_count`/`last_retrieved_at` 은 순수
  관측값이고 **노트의 생애주기를 파생하지 않는다** (활성화 기록이 조정하는 것은 아래 genome 의
  read-path 파라미터뿐, 노트가 아니다). 인출 품질의 전제는 망각이 아니라 **분화** — 비대한
  지식은 숨기지 말고 쪼갠다 (요지/면/낱개). 폐기는 판단으로 `delete_note`(→ `.trash/`).
- **파일이 없는 노트는 지워진 게 아니라 자리를 비운 것이다**: 파일이 사라진 채 색인하면(브랜치 전환,
  동기화) 그 노트는 어디에도 안 나오지만 배운 링크와 용어는 id 밑에 남고, 파일이 돌아오면 이어진다.
  학습 링크는 그동안에도 감쇠한다. 정말 버리려면 파일을 지우지 말고 `delete_note` 를 쓴다. 이미 파일이
  없는 노트도 `delete_note` 로 지울 수 있다. 손으로 옮긴 파일은 새 노트다. 옮기기는 `migrate_note` 로 한다.
- **연상 동반**: 연상 표면(related/search/neighbors/entity)의 모든 히트는 summary 를
  싣는다 — 출력은 답이 아니라 다음 하강을 결정하는 경유지다.

## 활성화 기록 + Genome (기질의 자기 관측과 가소성 파라미터)

뇌는 발화 로그를 원본으로 남기지 않는다 — 발화는 구조에 흔적을 남기고 신호는 사라진다.
같은 원리로 raw `events` 는 retention(기본 30일) 후 폐기되되, 폐기 전에 영속 흔적으로
**승계**된다 (integrate 가 순서를 강제):

- `activity_windows` — 태스크 세션의 *추정*. 호출자 correlation id(`--session-id`,
  `MEMORY_SESSION_ID`)가 있으면 그 라벨로, 없으면 시간 근접(gap)으로 묶는다. 추정임을
  타입 이름에 남긴다 — retrieval_session 이 아니다. gap 은 라벨에도 적용된다(닫힌
  윈도는 다시 열리지 않는다 — exactly-once 가 라벨 연속성보다 우선).
- `retrieval_hits` — surfaced(무엇이 떠올랐나) + `used_signal`(약한 사용 신호:
  reported=호출자 신고 / content_overlap=응답 겹침 휴리스틱 — 인과 증명이 아니다).
  used 마킹은 `mark_used` op 로, 최근 윈도에 출현한 노트만 수용한다.

**Genome** — 가소성 파라미터의 카탈로그를 데이터로 만든 층. *선언*(유전자 목록·bounds·
wild-type·mutable 여부)은 코드가 SSoT — 종-수준이고 바이너리와 함께 버전된다. *브레인별
현재값*(epigenome)만 DB 에 있고, 행이 없는 유전자는 wild-type 로 동작한다. 같은 바이너리의
두 브레인이 파라미터까지 다른 뇌가 되는 자리다.

쓰기 문은 둘뿐:
- **`set_gene` op** — 직접 값 설정. 전 유전자, bounds 검증, value 생략 = wild-type 리셋.
  모든 변경은 genome_events 에 provenance 로 남는다.
- **`consolidate homeostasis`** — 결정론 메타가소성 틱 (LLM 0). mutable(read-path)
  유전자만, 활성화 기록의 낭비 신호에만 반응하고(분포 미학 금지 — 특정 축이 많이 발화하는
  것은 전문성이지 불균형이 아니다), 조정은 1스텝·bounds 안·wild-type 상한. 윈도는
  watermark 로 정확히 한 번 소비되고 증거는 min_sample 까지 누적되므로 호출 빈도는 숨은
  파라미터가 아니다. get 추적 도입 이전의 윈도는 증거에서 제외된다(눈먼 코호트 가드 —
  계측 없던 시절의 0 은 낭비의 증거가 아니라 관측의 부재다).

관찰 표면: `genome list`(카탈로그·현재값·source), `genome history`(변이 provenance),
`genome shadow`(보존창 내 search/related 로그를 현 corpus 에서 후보값으로 A/B 재실행 —
offline reranking 이지 반사실이 아니다), `query stats` 의 activation 섹션.

## 링크의 무게

사실 링크(인용·계보·형제)는 늘 1 이다. 학습 링크는 **같은 활동 윈도에서 함께 읽힌 노트** 사이에 생기고,
읽힐수록 세지고, 안 쓰이면 `links.half_life_days` 마다 세기가 절반이 된다. 검색에 같이 뜬 것은
증거가 아니다. 무게는 물을 때의 시각으로 계산되므로 정리 명령을 몇 번 부르든 같다 — 닫힌 윈도는
다음 기록되는 조회가 알아서 거둔다.

## Semantic enrichment (retrieval 의미층)

lexical(BM25)·그래프 위에 *의미층* 을 더한다. 두 갈래 — ① LLM 이 capture 때 심는
의미 데이터(alias·cue·`assoc` edge), ② 그래프에서 유도한 알고리즘 벡터
(`note_vectors`, PPMI+SVD). retrieval 은 계속 **LLM 0**.

**경계** — llmemory 가 슬롯·검증·retrieval 의 SSoT, 외부는 LLM artifact 를
*생성* 만 하는 교체 가능 client. 검증은 llmemory 안에 있어, 약한 모델이 노이즈를 줘도
인덱스를 오염시키지 않는다 (graceful degradation — 최악이 no-op).

**write 계약** (`operations describe <op>`):
- `add_retrieval_terms` — alias/cue 텍스트. round-trip + IDF 검증 후 `notes_fts` 의
  `enrich` 컬럼에 색인 (본문에 없는 말로 묻는 경우를 메움).
- `propose_link` — LLM 의미 연상 edge (`assoc`). 혼자서는 따라갈 weight 가 안 되고, 두 노트가
  같이 읽혀야 따라간다. 안 읽히면 잊힌다 — 쓰임이 곧 validator.
- `purge_enrichment` — provenance 단위 회수.

**상태 관찰**: `query enrichment` — term active/pending/rejected, `assoc` edge,
벡터 커버리지, provenance 별 모델 노이즈율.

**알고리즘 벡터**: `index vector` — `note_links` 그래프를 PPMI+SVD 로 분해해
`note_vectors` 를 빌드 (`index build --rebuild` 이 끝에 자동 재생성). `query related` 가
`vector_linked` 로 키워드를 안 공유하는 의미상 가까운 노트를 확장. `consolidate integrate` 가
주기적으로 refactorize (호출 시 항상 재분해).

**스키마 버전 (마이그레이션)**: 스키마는 순서 있는 migration 으로 관리된다 — 적용 이력은
DB 안의 migration 원장에 남는다. brain 이 binary 보다 뒤처져 있으면(원장에 미적용 migration 존재)
모든 명령이 fast-fail 하며, `llmemory update` 가 앞으로 옮겨 심는다 (실행 전
`sqlite3 data/memory.db ".backup backup.db"` 백업 권장 — WAL-safe; 단순 파일 복사는
체크포인트 안 된 -wal 내용을 놓친다). 더 새로운 binary 가 만진 brain 은 이 binary 가
읽지 않는다 — binary 를 올려라.

> **주의 — DB 삭제는 "cortex 에서 재구성"이 아니라 "의미층 폐기"다.** markdown 이 SSoT 인 것은
> `notes`(+tags/entities/source) 뿐이고, **의미층과 이력은 DB 에만 있다** — assoc/cooccur 엣지,
> retrieval terms(alias·cue), ripple flag, candidate dismissal, lifecycle 이벤트,
> hit 관측값. 지우면 전부 사라지고 재구성되지 않는다(enrich 가 시간을 들여 다시 쌓아야 한다).
> migration 이 있으므로 스키마 변경으로 DB 를 지울 일은 원칙적으로 없다 — 손상 등으로
> 재구성이 불가피하면 **먼저 `memory.db` 를 복사해두고**, init 후 그 사본에서 위 테이블을
> 옮겨 심는다.

각 op·명령의 계약·검증 규칙은 llmemory 자체 표면이 SSoT — `operations describe <op>`,
`index <cmd> --help`, `query enrichment`. (별도 설계 문서에 의존하지 않는다.)

## 데이터 위치

```
<state-root>/
  data/
    memory.db         — catalog, FTS5 index, events(30일) + 영속 활성화 흔적
                        (activity_windows/retrieval_hits) + genome(epigenome)
  cortex/
    a/b/c.md          — id `a.b.c` 의 노트. 경로는 id 의 함수이고, 그 아래에
                        `a/b/c/d.md`(id `a.b.c.d`)가 나란히 앉을 수 있다
                        기본 지식(seed)도 여기 섞여 앉는다 — 전용 디렉터리가 없다.
                        그 id 들은 init/update 가 배포본으로 다시 쓴다 (`--no-seed` 로 생략).
    .trash/           — soft-deleted (사람 검토 대기)
```
