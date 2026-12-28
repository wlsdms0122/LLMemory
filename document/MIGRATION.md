# MIGRATION: legacy v1 brain 을 현재 v1 로 옮기기

2026-08-11 안정화에서 v1 스키마가 슬림해졌다. 버전 번호는 그대로 v1 이다. 개발 중의 재정의이므로 migration 카탈로그에 v2 를 쌓지 않고 baseline 자체를 고쳤다. 그 대신 이전 모양의 DB 를 쓰던 brain 은 **별도 스크립트 한 번**으로 현재 모양에 올라탄다.

> **이 관행은 릴리스 전까지만 유효하다.** 릴리스가 나기 전에는 baseline 이 정본이고, 이전 모양의 brain 은 전부 이 스크립트로 한 번에 올라탄다. 그래서 스키마 변경은 카탈로그를 늘리는 게 아니라 baseline 을 고친다. `notes.seed` 도 한때 `Migration2` 로 쌓였다가 baseline 으로 접혔다.
>
> **릴리스 이후에는 반대다.** baseline 은 이미 적용을 마친 brain 이 다시는 돌리지 않는 코드라, 거기를 고치면 *아직 존재하지 않는 brain* 의 스키마만 자란다. 기존 brain 은 컬럼이 영영 안 생기고 형상 게이트에 걸려 모든 명령이 멈춘다. 그때부터는 migration 을 쌓는다.
>
> 쌓아도 형상 게이트와 충돌하지 않는다 (실측): 게이트는 *카탈로그 전체를 돌려 나온* DDL 과 실제 DB 의 DDL 을 대조하는데, 갓 만든 brain 도 이행된 brain 도 같은 카탈로그를 끝까지 돌므로 결과 DDL 이 같아진다. baseline CREATE 끝에 컬럼이 이어붙은 모양으로 양쪽이 일치한다.

## 무엇이 달라졌나

| 대상 | 처분 | 이유 |
|------|------|------|
| `ruleset` / `rule` 테이블 | 삭제 (기능 제거) | 정책 게이트인데 쓰기 경로가 없어 손 SQL 없이는 동작 자체가 불가능한 미완 기관 |
| `note_meta` 테이블 | 삭제 (`note_extra` 로 대체) | DB 에만 사는 지식이었다. 같은 역할을 frontmatter 커스텀 필드가 하고, `note_extra` 가 그걸 투영한다 |
| `axes` 테이블, `notes.axis` | 삭제 (개념째 제거) | id 가 주소가 됐다. 점으로 이은 라벨이 곧 위치라 축이 할 일이 남지 않는다 |
| `notes.path` 컬럼 | 삭제 | 경로는 id 의 순수 함수다. 저장하면 자기 자신과 어긋날 수 있는 값이 하나 생길 뿐 |
| `notes.file_mtime`, `notes.indexed_at` | 컬럼 삭제 | 쓰기만 있고 읽기 없음: 증분/verify 판정은 `content_hash` 가 한다 |
| `note_source.source_checked_at` | 컬럼 삭제 | 소비자 없는 관측 타임스탬프 |
| meta 키 `note_count`, `last_build_at`, `last_consolidation_at`, `last_consolidation_note_count`, `vectors.model` | 행 삭제 | write-only 스탬프: 아무도 읽지 않는다 |
| meta 키 `config.*` | 행 삭제 (파라미터로 통합) | 손 SQL 로만 넣을 수 있던 설정이다. 이제 전부 `genome list` 에 보이고 `set_gene` 으로 바꾼다. 넣어 둔 값이 있으면 스크립트가 끝에 찍는다 |

CLI 표면에서는 `ruleset` 그룹, `operations apply/dry-run` 의 `--ruleset`, env `LLMEMORY_RULESET(_LOCKED)`, `query meta`, op `set_note_meta`/`delete_note_meta`, op `set_axis_description`, `create_note` 의 `axis_description`, split routing 의 `type:"meta"` 가 함께 사라졌다.

## id 가 주소가 됐다

**id 는 파일이 놓인 자리 그 자체다**. `cortex/a/b/c.md` 를 만들면 그 노트는 id `a.b.c` 다. 위치를 담던 것(축·`notes.path`)이 전부 여기로 접혔고, **frontmatter 의 `id:` 필드도 없어졌다**. 주소를 적는 자리가 하나뿐이라 어긋날 두 값이 아예 없다.

- **`axis` 소멸**: `notes.axis`·`axes` 테이블·frontmatter `axis:` 필드·op `rename_axis` ·`create_note`/`split_note` 의 `axis` 필드가 전부 없어졌다. `create_note` 에 `axis` 를 주면 모르는 필드라 커스텀 필드로 적히고, 노트는 `id` 에 적힌 자리에 생긴다. `migrate_note` 의 `new_axis` 도 없다. 옮기는 것이 곧 개명이라 `new_id` 하나면 된다.
- **`query axes` → `query tree`**: 축 테이블을 세던 자리를 id 접두사를 세는 것으로 갈아끼웠다. `--prefix` 로 한 단계씩 내려간다. `query stats --axis` 와 `query structure --axis` 는 `--prefix` 가 됐다(그 접두사 *아래 전부*의 집계).
- **인용 재작성**: `migrate_note` 가 옛 id 를 인용하던 모든 노트의 본문을 새 id 로 다시 쓴다 (`` `id` ``·`[[id]]` 둘 다). **alias 테이블은 두지 않는다**. 부채를 쌓는 대신 인용을 정본화한다. brain *밖*(슬랙·PR)의 옛 id 는 끊긴다.
- **`id:` 필드 소멸**: 마이그레이션이 `axis:` 와 함께 지운다. 파일을 옮기는 것이 곧 재주소화이고, `index build` 는 파일 위치에서 id 를 복원한다. 중복 id 검사도 사라졌다. 두 파일은 두 위치이고 두 위치는 두 주소라, 남의 id 를 주장할 방법이 없다. lint `invalid-id` 는 점 표기를 허용하도록 넓어졌고, 이제 "이 경로가 id 가 될 수 있는 이름인가" 를 본다.
- **`cortex/.innate/` → `cortex/innate/`, 시스템 공간 아님**: 배포본이 싣고 오는 노트(기본 지식)는 전용 구역에 살지 않는다. `innate` 는 이제 코드가 모르는 평범한 브랜치이고, 점 디렉터리 예외도 opt-out 도 foreign 청소도 없다. 배포본이냐는 *어디 있냐*가 아니라 *어디서 왔냐*의 문제라 자리로 표시하지 않는다. id 는 `innate.knowledge-fragmentation` 이 되고, `update` 가 그 id 에 배포본을 다시 쓴다.
- **예약 파일명 없음**: `README.md`·`INDEX.md`·`GUIDE.md`·`_` 접두를 스캔에서 건너뛰던 분기가 사라졌다. cortex 아래는 전부 지식이다. **대신 아무 메모나 떨어뜨려 두면 안 된다**. frontmatter 없는 파일은 인덱싱 에러가 되고, `index build --rebuild` 는 에러가 하나라도 있으면 전체를 중단한다(부분 재구축을 남기지 않는 기존 방침). 일반 인덱싱은 그 파일만 에러로 싣고 계속 간다. 초안은 cortex 밖에 둔다.

`query search`/`query list` 의 `--axis`(및 `--exclude-axes`)는 `--tag`/`--exclude-tags` 로 바뀌었다. 분류는 태그가 한다. L3 lint 의 `axis-tag-missing`/`axis-unregistered` 도 없어졌다 (강제할 규약 자체가 사라짐). `tag-only-axis` 는 `tag-underclassified` 로 바뀌었다. 판정(태그 1개)은 같고 이유가 "축 태그뿐"에서 "들어오는 길이 하나뿐"으로 정정됐다. **코드가 바뀌었으니 이 코드로 걸어둔 기존 dismissal 은 끊기고 경고가 한 번 되살아난다.** `tag-near-duplicate` 는 축 이름인 태그를 건너뛰던 예외가 사라졌다. 이제 그냥 태그다. `unknown-field` 는 `field-typo` 로 좁아졌다: 모르는 필드는 이제 기능이라 결함이 아니고, 일급 필드와 edit-distance 1 인 것(`summry`)만 짚는다.

## 왜 스크립트인가

`llmemory update` 의 migration 게이트는 L0 schema-shape 검증(코드 스키마와 라이브 DB 의 DDL/테이블/컬럼 비교)에 걸리면 하드 실패한다. 이전 모양의 DB 는 잉여 테이블·컬럼 때문에 이 게이트를 통과하지 못하므로, ALTER 로 깎는 대신 **정본 DDL 로 새 DB 를 만들고 비투영 상태를 이식**한다. sqlite_master 의 DDL 텍스트까지 정본과 일치해야 하기 때문.

## 사전 검사: 무엇도 옮기기 전에

무엇을 옮기기 전에, 스크립트는 **아무것도 건드리지 않은 상태에서** 세 가지를 먼저 본다. 4단계의 이식은 `sqlite3 -bail` 한 트랜잭션이라, 없는 컬럼 하나가 **이식 도중에** 늦게 터지고 그때는 이미 구 DB 가 옆으로 치워진 뒤다. 이름 대조는 싸니까 먼저 전부 한다.

1. **shape 대조**: 이식이 이름으로 읽는 테이블의 전 컬럼을 `PRAGMA table_info` 로 대조하고, 없는 것을 **한 번에 모두** 찍고 중단한다. `notes.axis`/`notes.path` 도 목록에 있는데, 그게 곧 구 모양이라 **두 번째 실행이 여기서 걸린다**. 이미 옮긴 brain 을 다시 돌려 코퍼스를 두 번 재주소화하는 사고를 막는 자리다.
2. **`note_meta` 잔존 확인**: 행이 남아 있으면 그대로 사라지므로, **어느 파일에 어떤 줄을 넣어야 하는지** 를 파일 경로와 함께 찍고 중단한다. `set_frontmatter` op 를 안내하지 않는 이유는 이 시점에 그 op 를 돌릴 수 있는 바이너리가 없기 때문이다. 구 바이너리는 커스텀 키를 거부하고, 신 바이너리는 파일을 쓴 뒤 아직 없는 `note_extra` 에 투영하다 죽는다. 반면 markdown 한 줄은 편집기로 넣을 수 있고 3단계 재투영이 그대로 집어간다. `(note, namespace, key)` 중 namespace 만 다른 동명 key, frontmatter 키 규칙 (`[A-Za-z_]\w*`)을 못 맞추는 key, 여러 줄 값은 한 줄로 접을 수 없으므로 **따로 열거만 하고 자동으로 뭉개지 않는다.** 값을 의도적으로 버릴 거면 `ALLOW_NOTE_META_LOSS=1`.

3. **이름만으로 정해지지 않는 인용**: `` `tone` `` 은 노트를 가리킬 수도, 속성 이름일 수도 있다. 하이픈 없는 id 와 `AMBIGUOUS` 에 적은 id 가 백틱 안에 선 자리를 `CITATIONS=<file>` 에 한 줄씩 적고 멈춘다. 각 줄의 `?` 를 `note` 나 `literal` 로 정하고 다시 돌린다. 이미 정한 줄은 다시 묻지 않는다.

`note_meta` 의 값은 frontmatter 커스텀 필드로 옮기면 `note_extra` 에 투영돼 `query list --field <key>=<value>` 로 계속 질의된다. 이번엔 파일이 SSoT 다.

## 따라 할 순서

뇌를 옮기는 사람이나 에이전트가 위에서부터 그대로 하면 되는 순서다. `<저장소>` 는 이 저장소를 받은 폴더, `<뇌>` 는 `cortex/` 와 `data/` 가 든 폴더다. `swift` 6.3 이상과 `python3`, `sqlite3` 가 있어야 한다.

1. **멈춘다.** 그 뇌를 쓰는 세션과 예약된 작업을 모두 끝낸다. 쓰기가 끝나지 않았으면 스크립트가 거절한다. 지금 쓰는 `llmemory` 바이너리는 되돌릴 때를 위해 따로 복사해 둔다.
2. **새 바이너리를 짓는다.** `<저장소>` 에서 `tool/deploy.sh` 를 돌리면 `build/llmemory` 가 생긴다. 아직 옛 바이너리 자리에 놓지 않는다.
3. **사본으로 해 본다.** 뇌를 폴더째 복사해 그 사본에 돌린다.

   ```
   cp -Rp <뇌> <사본>
   CITATIONS=<파일> <저장소>/tool/migrate-legacy.sh <사본> <저장소>/build/llmemory
   ```

   손으로 정할 것이 있으면 아무것도 건드리지 않고 멈춘다. 멈추는 자리는 둘이다.
   - `note_meta still holds ...`: 찍힌 줄을 **본래 뇌의** 노트 frontmatter 에 넣고 사본을 다시 뜬다. 그 뒤로는 앞에 `ALLOW_NOTE_META_LOSS=1` 을 붙여 돌린다. 옛 표의 줄은 그대로 남아 있어서, 붙이지 않으면 계속 멈춘다. 필요 없는 값이면 넣지 않고 바로 붙인다.
   - `... may cite a note or may just use the word`: `<파일>` 의 줄마다 맨 앞의 `?` 를 고친다. 노트를 가리키면 `note`, 그냥 낱말이면 `literal` 이다. 문맥을 읽어야 정해지는 일이라 에이전트에게 맡기기 좋다.
4. **사본을 확인한다.** 아래 "확인" 을 `<저장소>/build/llmemory` 로 돌리고, 출력에 `<- CHECK` 가 있으면 왜 줄었는지 본다. 늘 묻던 것 몇 개를 `query search` 로 물어본다.
5. **본래 뇌를 옮긴다.** 3 과 같은 명령을 `<뇌>` 에 돌린다. 정해 둔 `<파일>` 을 그대로 쓰므로 다시 묻지 않는다. 그 사이 노트가 바뀌었으면 새로 생긴 자리만 묻는다. 끝나면 다시 확인한다.
6. **바이너리를 바꾼다.** `build/llmemory` 를 옛 바이너리 자리에 놓는다. 옮긴 뇌에 옛 바이너리를 부르면 버전이 다르다며 거절하지만, `init` 만은 `cortex/.innate/` 에 파일을 남기므로 부르지 않는다. 남았으면 그 폴더를 지운다.
7. **에이전트의 글을 맞춘다.** 뇌 밖의 글(`CLAUDE.md`, 부팅 글, 스킬, 워크플로)에 적힌 옛 명령과 옛 id 는 스크립트가 고치지 않는다.
   - 뇌의 `README.md` 를 읽으라는 말은 `llmemory --help` 로 바꾼다. 부팅과 배선은 [INTEGRATION.md](INTEGRATION.md) 에 있다.
   - 옛 id 의 새 이름은 `sqlite3 <뇌>/data/memory.legacy-<ts>.db "SELECT old_id, new_id FROM id_map"` 이 말한다.
   - 없어진 명령은 이렇게 바꾼다.

   | 옛 것 | 새 것 |
   |------|------|
   | `query axes` | `query tree` |
   | `--axis`, `--exclude-axes` (`search`, `list`) | `--tag`, `--exclude-tags` |
   | `query stats --axis`, `query structure --axis` | `--prefix` |
   | `query meta`, op `set_note_meta`, `delete_note_meta` | frontmatter 필드. op `set_frontmatter` 로 쓰고 `query list --field` 로 찾는다 |
   | `create_note` 의 `axis` 와 짧은 `id` | 자리까지 적은 `id` (`journal.2026.12.standup`) |
   | op `rename_axis`, `set_axis_description`, `mark_used` | 없음 |
   | `index vector`, `consolidate prune`, `consolidate homeostasis` | 없음. 정리는 `consolidate integrate` 하나다 |
   | `ruleset`, `--ruleset` | 없음 |
   | `init --bare` | `init --no-seed` |

8. **치운다.** 한동안 써 보고 괜찮으면 `<뇌>/data/` 의 `memory.legacy-<ts>.db*` 와 `pre-migrate-<ts>/` 를 지운다. 지우면 되돌릴 수 없다.

되돌리려면 `<저장소>/tool/migrate-legacy.sh --undo <뇌>/data/pre-migrate-<ts>` 를 돌리고 1 에서 복사해 둔 옛 바이너리를 제자리에 놓는다. 옮긴 뒤에 적은 것은 사라진다.

## 실행

```
tool/migrate-legacy.sh <bundle> [path-to-llmemory]
```

스크립트가 하는 일 (순서대로이며, 0단계는 위의 사전 검사):

1. **백업**: 바뀌는 것 전부(DB, `cortex/`, `README.md`)를 `data/pre-migrate-<ts>/` 에 둔다. 중간에 실패하거나 신호로 끊기면 그 사본으로 되돌리고 끝난다. 구 DB 는 `data/memory.legacy-<ts>.db` 로도 남아 `id_map` 을 들고 있다.
2. **재주소화**: 모든 노트에 새 id 를 주고 파일을 그 자리로 옮긴다. 규칙은 기존 정보에서 결정적으로 유도된다:

   ```
   날짜 꼬리 없음:  <axis>.<id>                 tech + di-container        → tech.di-container
   날짜 꼬리 있음:  <axis>.<YYYY>.<MM>.<stem>   journal + standup-260508    → journal.2026.05.standup
   ```

   frontmatter 의 `id:`·`axis:` 줄은 **지워진다**(주소는 이제 파일 위치가 전부다). 그리고 **코퍼스 전체의 인용이 새 id 로 다시 쓰인다**. alias 가 없으므로 여기서 안 고친 참조는 그냥 끊긴다. `query get <id>…` 처럼 명령에 적힌 id 도 같이 바뀐다. 사전 검사에서 `literal` 로 정한 자리는 그대로 둔다. 꼬리를 떼면 같은 달의 두 노트가 같은 주소로 겹치는 경우가 있는데, 그런 노트만 꼬리를 유지하고 그 사실을 찍는다(카운터를 붙여 갈라놓지 않는다. 둘을 구별하던 건 꼬리다). 매핑은 구 DB 에 `id_map` 으로 남아 4단계가 조인한다.

3. **재투영**: `llmemory init` 이 정본 스키마의 새 DB 를 만들고 cortex markdown 에서 notes/tags/entities/FTS/ref markers 를 재구성한다.
4. **의미층 이식**: markdown 에 없는 상태를 구 DB 에서 옮긴다. **note_id 는 `id_map` 을 조인해 새 id 로 바뀐다**. 이력이 자기 노트를 따라가야 하기 때문이다: `note_usage`, `note_source`(drift 관측), `note_events`, `note_links`(사실 링크와 `assoc`. `cooccur` 는 옮기지 않고 활동 기록에서 다시 배운다), `note_retrieval_terms`, `ripple_flags`, dismissal 2종, 조회 기록(`activity_windows`, `retrievals`, `retrieval_notes`. `tool/carry-record.py` 가 옛 이벤트와 hit 을 합쳐 만든다), `genome`(+events), tag aliases, meta KV(폐기 스탬프 제외). `note_extra` 는 옮기지 않는다. frontmatter 파생이라 재투영이 만든다. 조회 기록만 예외로 사라진 노트의 것도 남긴다. 그 노트는 끝난 것으로 적힌다.
5. **옛 안내서 정리**: 옛 버전이 뇌 안에 둔 `README.md` 는 옛 버전을 설명하므로 뺀다. 안내는 `llmemory --help` 다.
6. **재파생**: `llmemory update --force` 로 기본 지식 재적용 + shape 게이트 통과 확인, 이어서 `llmemory consolidate integrate` 로 활동 기록에서 링크를 배운다. `--force` 는 **여기서만** 맞다: 넘어온 기본 지식 파일은 `seed: true` 표식이 생기기 전 것이라 `update` 눈에는 "그 자리를 차지한 저작 노트"로 보인다. 실제로는 아니고, 옛 세계는 그것들을 `.innate/` 예약 구역에 뒀으므로 출처가 자리로 보장돼 있었다. 그 사실이 살아있는 마지막 순간이 여기다. (3단계의 `init` 은 `--no-seed` 로 돈다. 재투영이 할 일은 심는 게 아니고, 심는 건 이 단계다.)

## 확인

끝나면 이 정도를 훑으면 된다:

```
llmemory index verify integrity --level 3 --home <root>   # OK 여야 정상
llmemory query lint --home <root> | grep '^error'          # 비어야 정상 (특히 dangling-note-ref)
llmemory query tree --home <root>                          # 옛 축이 그대로 최상위 접두사인가
llmemory query stats --home <root>                         # 노트/링크/텀 수가 이전과 같은가
sqlite3 <root>/data/memory.db "SELECT name FROM sqlite_master WHERE name IN ('ruleset','rule','note_meta','axes')"   # 비어야 정상
```

이름을 `brain.llmemory` 로 바꾸려면 옮긴 뒤 폴더째 옮긴다. 번들 안의 어느 것도 자기 자리를 적지 않아서 그대로 답한다.

문제가 있으면 `tool/migrate-legacy.sh --undo <bundle>/data/pre-migrate-<ts>` 로 되돌리고 이전 binary 로 복귀한다. DB 만 되돌리면 안 된다. 노트 파일도 새 자리로 옮겨지고 고쳐졌다. 옮긴 뒤에 적은 것은 되돌리면 사라진다.
