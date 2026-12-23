-- =====================================================================
--  받는이: 없음 (memory-wall) · Supabase 스키마 v1
--
--  사용법
--    1) Supabase 대시보드 → 왼쪽 메뉴 "SQL Editor" → "New query"
--    2) 이 파일 전체를 붙여넣고 오른쪽 아래 "Run" 클릭
--    3) "Success. No rows returned" 가 나오면 끝
--
--  이 스크립트는 여러 번 다시 실행해도 안전합니다(idempotent).
-- =====================================================================

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------------
-- 1) 쪽지 테이블
-- ---------------------------------------------------------------------
create table if not exists public.notes (
  id            uuid primary key default gen_random_uuid(),
  hint          text     not null,              -- 둘만 아는 날짜·애칭 (1~20자)
  body          text     not null,              -- 하고 싶은 말 (1~160자)
  shade         smallint not null default 1,    -- 종이 색 1~5
  size          text     not null default 'md', -- sm | md | lg
  pin           boolean  not null default false,
  tape          boolean  not null default false,
  report_count  integer  not null default 0,
  is_hidden     boolean  not null default false,
  created_at    timestamptz not null default now()
);

-- 길이·값 범위 제약 (이미 테이블이 있으면 건너뛰기 위해 DO 블록 사용)
do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'notes_hint_len') then
    alter table public.notes add constraint notes_hint_len
      check (char_length(hint) between 1 and 20);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'notes_body_len') then
    alter table public.notes add constraint notes_body_len
      check (char_length(body) between 1 and 160);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'notes_shade_range') then
    alter table public.notes add constraint notes_shade_range
      check (shade between 1 and 5);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'notes_size_set') then
    alter table public.notes add constraint notes_size_set
      check (size in ('sm', 'md', 'lg'));
  end if;
  if not exists (select 1 from pg_constraint where conname = 'notes_report_count_nonneg') then
    alter table public.notes add constraint notes_report_count_nonneg
      check (report_count >= 0);
  end if;
end
$$;

create index if not exists notes_visible_created_idx
  on public.notes (created_at desc)
  where is_hidden = false;

-- ---------------------------------------------------------------------
-- 2) 신고 기록 테이블 (한 기기·한 쪽지당 1회)
-- ---------------------------------------------------------------------
create table if not exists public.note_reports (
  id              uuid primary key default gen_random_uuid(),
  note_id         uuid        not null references public.notes(id) on delete cascade,
  reporter_token  text        not null,
  created_at      timestamptz not null default now(),
  unique (note_id, reporter_token)
);

create index if not exists note_reports_note_idx on public.note_reports (note_id);

-- ---------------------------------------------------------------------
-- 3) 내용 검증 함수 (서버 최종 방어선)
--    전화번호 · 이메일 · SNS 아이디(@handle, 카톡 등) · 링크 · 심한 욕설 차단
-- ---------------------------------------------------------------------
create or replace function public.mw_block_reason(txt text)
returns text
language plpgsql
immutable
as $$
declare
  t text := coalesce(txt, '');
begin
  -- 휴대폰(010·011·016·017·018·019) / 서울(02) / 지역번호(031~099) 전화번호
  if t ~ '(^|[^0-9])(01[016789]|02|0[3-9][0-9])[-.\s]?[0-9]{3,4}[-.\s]?[0-9]{4}([^0-9]|$)' then
    return 'phone';
  end if;

  -- 이메일 주소
  if t ~* '[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}' then
    return 'email';
  end if;

  -- SNS 아이디 (@handle)
  if t ~* '(^|[^A-Z0-9_])@[A-Z0-9_.]{2,}' then
    return 'handle';
  end if;

  -- 카톡·인스타 등 연락 유도 표현
  if t ~* '(카톡|카카오톡|kakao|인스타|인스타그램|instagram|텔레그램|telegram|오픈채팅|위챗|wechat|틱톡|tiktok|트위터|twitter|페이스북|facebook|디스코드|discord)' then
    return 'handle';
  end if;

  -- 링크 주소
  if t ~* '(https?://|www\.|[A-Z0-9-]+\.(com|net|org|kr|co\.kr|ly|me|io|gg)([^A-Z0-9]|$))' then
    return 'url';
  end if;

  -- 심한 욕설
  if t ~* '(씨발|시발|씨팔|시팔|좆같|좋같|병신|개새끼|개년|개놈|씹새|씹년|지랄|닥쳐|꺼져|뒤져|엿먹|빡대가리|돌대가리|미친년|미친놈|일베|메갈|한남충|김치녀|틀딱)' then
    return 'profanity';
  end if;

  return '';
end;
$$;

-- ---------------------------------------------------------------------
-- 4) INSERT 트리거: 다듬기 + 검증 + 숨김/신고수 초기화 강제
-- ---------------------------------------------------------------------
create or replace function public.mw_validate_note()
returns trigger
language plpgsql
as $$
declare
  reason text;
begin
  new.hint := btrim(coalesce(new.hint, ''));
  new.body := btrim(coalesce(new.body, ''));
  new.shade := least(greatest(coalesce(new.shade, 1), 1), 5);
  if new.size is null or new.size not in ('sm', 'md', 'lg') then
    new.size := 'md';
  end if;
  new.pin := coalesce(new.pin, false);
  new.tape := coalesce(new.tape, false);
  new.report_count := 0;
  new.is_hidden := false;
  new.created_at := now();

  if char_length(new.hint) < 1 or char_length(new.hint) > 20 then
    raise exception 'mw_length:hint';
  end if;
  if char_length(new.body) < 1 or char_length(new.body) > 160 then
    raise exception 'mw_length:body';
  end if;

  reason := public.mw_block_reason(new.hint || E'\n' || new.body);
  if reason <> '' then
    raise exception 'mw_block:%', reason;
  end if;

  return new;
end;
$$;

drop trigger if exists trg_mw_validate_note on public.notes;
create trigger trg_mw_validate_note
  before insert on public.notes
  for each row
  execute function public.mw_validate_note();

-- ---------------------------------------------------------------------
-- 5) Row Level Security
--    - 누구나(anon) 숨겨지지 않은 쪽지 읽기 가능
--    - 누구나(anon) 내용 컬럼만 INSERT 가능 (is_hidden·report_count는 조작 불가)
--    - note_reports 는 직접 접근 불가 (아래 SECURITY DEFINER 함수로만 기록)
-- ---------------------------------------------------------------------
alter table public.notes enable row level security;
alter table public.note_reports enable row level security;

drop policy if exists "notes_public_read" on public.notes;
create policy "notes_public_read"
  on public.notes for select
  to anon, authenticated
  using (is_hidden = false);

drop policy if exists "notes_public_insert" on public.notes;
create policy "notes_public_insert"
  on public.notes for insert
  to anon, authenticated
  with check (is_hidden = false and report_count = 0);

-- 테이블 권한: 읽기는 전체, 쓰기는 내용 컬럼만
revoke all on table public.notes from anon, authenticated;
grant select on table public.notes to anon, authenticated;
grant insert (hint, body, shade, size, pin, tape) on table public.notes to anon, authenticated;

-- 신고 기록 테이블은 직접 접근 금지
revoke all on table public.note_reports from anon, authenticated;

-- ---------------------------------------------------------------------
-- 6) 신고 RPC: report_note(note_id uuid, reporter_token text)
--    - 같은 reporter_token 으로 같은 쪽지를 두 번 신고해도 1회만 카운트
--    - report_count 가 3 이상이 되면 자동으로 is_hidden = true
--    - 반환: { ok, report_count, is_hidden, already_reported }
-- ---------------------------------------------------------------------
create or replace function public.report_note(note_id uuid, reporter_token text default null)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_count     integer;
  v_hidden    boolean;
  v_reporter  text;
  v_rows      integer := 0;
begin
  select n.report_count, n.is_hidden
    into v_count, v_hidden
    from public.notes n
   where n.id = report_note.note_id;

  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;

  if v_hidden then
    return jsonb_build_object('ok', true, 'report_count', v_count, 'is_hidden', true, 'already_reported', false);
  end if;

  v_reporter := coalesce(nullif(btrim(reporter_token), ''), 'anon:' || gen_random_uuid()::text);

  insert into public.note_reports (note_id, reporter_token)
  values (report_note.note_id, v_reporter)
  on conflict (note_id, reporter_token) do nothing;

  get diagnostics v_rows = row_count;

  if v_rows > 0 then
    update public.notes n
       set report_count = n.report_count + 1,
           is_hidden = (n.report_count + 1 >= 3)
     where n.id = report_note.note_id
    returning n.report_count, n.is_hidden
      into v_count, v_hidden;

    return jsonb_build_object('ok', true, 'report_count', v_count, 'is_hidden', v_hidden, 'already_reported', false);
  end if;

  -- 이미 이 기기에서 신고한 쪽지
  return jsonb_build_object('ok', true, 'report_count', v_count, 'is_hidden', v_hidden, 'already_reported', true);
end;
$$;

revoke all on function public.report_note(uuid, text) from public;
grant execute on function public.report_note(uuid, text) to anon, authenticated;

-- ---------------------------------------------------------------------
-- 7) (운영용) 자주 쓰는 관리 쿼리 메모
--
--   · 숨겨진 글 전체 보기
--       select id, hint, body, report_count, is_hidden, created_at
--         from public.notes where is_hidden = true order by created_at desc;
--
--   · 실수로 숨겨진 글 되살리기 + 신고 기록 초기화
--       update public.notes set is_hidden = false, report_count = 0
--        where id = '여기에-uuid';
--       delete from public.note_reports where note_id = '여기에-uuid';
--
--   · 쪽지 하나 강제 삭제
--       delete from public.notes where id = '여기에-uuid';
--
--   · 전체 신고 기록/카운트 초기화
--       delete from public.note_reports;
--       update public.notes set report_count = 0, is_hidden = false;
-- ---------------------------------------------------------------------
