# 받는이: 없음

> 전남친·전여친·전애인·짝사랑 — 이별 후 재회하고 싶거나 보내지 못한 사랑의 마음을
> 둘만 아는 날짜·애칭과 함께 조용히 붙여 두는 익명 편지 담벼락.

- 🌐 라이브 사이트: **https://ming9-m9.github.io/memory-wall/**
- 📦 저장소: **https://github.com/ming9-m9/memory-wall**
- 원본 시안: `mini-apps/memory-wall/index.html` (앱 안 미니앱 → 이 폴더가 실제 공개용 웹앱)

사진은 붙일 수 없고 **글자만** 올라가요. (초상권·개인정보 문제 방지)
한 쪽지는 `둘만 아는 날짜·애칭` 20자 + `하고 싶은 말` 160자.

---

## 지금 상태: 체험 모드 → 공용 DB로 바꾸는 3단계

지금 라이브 사이트는 **체험 모드**예요.
- 예시 쪽지 36장이 벽에 붙어 있고, 각 쪽지 아래에 `예시` 라고 표시돼요.
  (한 벽에 **30장**씩 — 1번 벽 30장 + 2번 벽 6장. 남은 장수가 적은 벽은 가운데로 모여 균형 있게 놓여요.)
- 방문자가 붙인 쪽지는 **그 사람 기기(브라우저)에만** 저장돼요. 다른 사람에게는 안 보여요.

누구나 붙인 쪽지가 **모든 사람에게 함께 보이게** 하려면 무료 Supabase를 연결하면 됩니다. (약 3분)

### 1단계 · Supabase 프로젝트 만들기 (무료)
1. https://supabase.com 접속 → 로그인 → **New project**
2. 이름 아무거나 (예: `memory-wall`), Database Password 정하기(어디 적어 두기), Region은 **Northeast Asia (Seoul)** 선택 → **Create new project** (1~2분 기다림)

### 2단계 · 표·보안·신고함수 설치 (SQL 붙여넣기 한 번)
1. 프로젝트 왼쪽 메뉴 → **SQL Editor** → **New query**
2. 이 저장소의 [`supabase/schema.sql`](supabase/schema.sql) 내용을 **전부 복사해서 붙여넣기**
3. 오른쪽 아래 **Run** → `Success. No rows returned` 나오면 끝

이 SQL이 만들어 주는 것:
- `notes` (쪽지), `note_reports` (신고 기록) 테이블
- 길이 검사, 전화번호·이메일·SNS 아이디(@)·카톡·링크·심한 욕설 차단(서버 쪽 검증까지)
- RLS 보안: 아무나 읽기·쓰기는 되지만, **숨김 여부·신고 수는 조작 불가**
- `report_note(note_id, reporter_token)` 함수: 신고 3회가 되면 **자동으로 숨김**(`is_hidden = true`)

### 3단계 · 두 값을 index.html에 붙여넣기
1. Supabase 왼쪽 메뉴 → **Project Settings → API**
2. 두 값을 복사:
   - **Project URL** → `https://xxxx.supabase.co`
   - **anon public** key → `eyJhbGciOiJIUzI1NiIs...` (긴 문자열)
3. `index.html` 맨 아래 `window.MEMORY_WALL_CONFIG` 블록의 따옴표 안에 붙여넣기:

```html
<script>
  window.MEMORY_WALL_CONFIG = {
    SUPABASE_URL: "https://xxxx.supabase.co",
    SUPABASE_ANON_KEY: "eyJhbGciOiJIUzI1NiIs..."
  };
</script>
```

4. GitHub에서 `index.html`을 편집해 커밋하거나, 아래처럼 push:

```bash
git add index.html
git commit -m "Supabase 연결"
git push
```

1~2분 뒤 사이트를 새로고침하면 상단 표시가
`체험 모드 · 예시 36장` → **`익명 담벼락 · 실제 쪽지 0장`** 으로 바뀝니다. 그게 연동 성공 신호예요.
(휴대폰과 PC 두 기기에서 같은 쪽지가 보이면 완벽!)

> `anon public` 키는 공개되어도 되는 키라서 HTML에 들어가도 괜찮아요.
> 절대 넣으면 안 되는 것은 **`service_role` 키**입니다.

### 연결하면 자동으로 켜지는 것들
- 붙인 쪽지가 **모든 방문자에게 공개** (Supabase `anon` 공개 INSERT + SELECT)
- 45초마다 자동 새로고침 + 상단 `↻` 버튼으로 수동 새로고침
- 신고 3회 누적 → DB에서 자동 숨김 (같은 기기에서는 중복 신고 1회만 인정)
- 실제 쪽지가 쌓이면 예시는 **마지막 벽을 꽉 채울 만큼만** 남고 점점 줄어요 (실제 25장 → 예시 5장, 실제 30장 → 예시 0장, 실제 31장 → 새 2벽째에 예시 29장)

---

## 파일 구조

```
memory-wall-web/  (= GitHub 저장소 memory-wall)
├── index.html            앱 전체 (HTML + CSS + JS 한 파일, 빌드 필요 없음)
├── wall-bg.jpg           햇살 드는 회벽 배경 사진
├── paper-1.png ~ paper-5.png   쪽지 종이 5색 (300×300 실제 PNG, 종이 결·사선 햇살 명암 포함)
├── favicon.svg           탭 아이콘
├── config.example.js     Supabase 두 값 예시 (index.html에 붙여넣는 형식 참고용)
├── supabase/
│   └── schema.sql        Supabase용 테이블·보안·신고함수 SQL
├── vercel.json           Vercel로 옮길 때 쓰는 정적 헤더 설정
├── .nojekyll             GitHub Pages가 그대로 파일을 서빙하게 함
└── README.md             이 문서
```

## 운영 메모 (신고·숨김)

- 신고 3회 → `notes.is_hidden = true` → 모든 방문자에게서 사라짐.
- 숨겨진 글 보기: SQL Editor에서
  `select id, hint, body, report_count, is_hidden, created_at from public.notes where is_hidden = true order by created_at desc;`
- 실수로 숨겨진 글 되살리기:
  `update public.notes set is_hidden = false, report_count = 0 where id = '...';`
  `delete from public.note_reports where note_id = '...';`
- 강제 삭제: `delete from public.notes where id = '...';`

## 수정하고 싶을 때

- **문구·예시 쪽지**: `index.html`의 `SAMPLE_NOTES` 배열(36장)과 `<title>`, `<meta>` 부분.
- **검색·신고 차단 규칙**: `index.html`의 `BLOCK_RULES`와 `supabase/schema.sql`의 `mw_block_reason()` 둘 다 수정해야 똑같이 동작해요. (클라이언트는 친절한 안내용, DB가 최종 방어선)
- **쪽지 개수·쪽 나누기**: `PAGE_SIZE` = **30** (한 벽에 30장). 쪽지가 30장을 넘으면 다음 벽이 자동으로 생기고 하단 `‹ 1 / N 벽 ›` 로 넘겨 볼 수 있어요. 배치는 `GRID_COLS / GRID_ROWS / COL_STEP / ROW_STEP`(5열×6행)과 `pageSlots()` 함수.
- **종이 색·질감**: `paper-1.png`(아이보리) ~ `paper-5.png`(화이트) 파일 자체를 바꾸면 돼요. 쪽지·상세창 배경은 투명이고 `<img class="note-paper-img">` / `<img class="sheet-paper-img">`로 그 위에 깔려요. (안드로이드 강제 다크 모드가 CSS 배경색·그라디언트는 뒤집지만, 실제 사진 `<img>`는 건드리지 않아서 종이색이 그대로 유지돼요.)
- **예시 쪽지 수**: `SAMPLE_NOTES` 배열. 지금은 36장이라 1벽 30장 + 2벽 6장이에요. 30장으로 딱 맞추고 싶으면 배열 끝에서 6개를 지우면 1벽으로 깔끔하게 끝나요.

## 다른 곳에 배포하기 (Vercel)

GitHub Pages는 `main` 브랜치에 push 하는 즉시 자동 배포돼요. Vercel로 옮기고 싶으면:
1. https://vercel.com → **Add New → Project → Import Git Repository** → `ming9-m9/memory-wall`
2. Framework Preset: **Other**, Build Command: 비움, Output Directory: `./`
3. **Deploy** → `https://memory-wall-xxxx.vercel.app` 주소가 생겨요. (`vercel.json` 헤더 설정 적용됨)

## 무료 한도

Supabase Free: DB 500 MB · 대역폭 5 GB/월 — 글자만 쌓이는 담벼락에는 충분해요.
(쪽지 1장 ≈ 1 KB → 수십만 장 수준)
