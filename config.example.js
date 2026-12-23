/*
 * 받는이: 없음 (memory-wall) · Supabase 연결 설정 예시
 * =====================================================
 *
 * Supabase 대시보드 → Project Settings → API 에서 아래 두 값을 복사합니다.
 *
 *   1) SUPABASE_URL       : "Project URL"          예) https://abcdefghijklmn.supabase.co
 *   2) SUPABASE_ANON_KEY  : "anon public" API key  예) eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
 *
 * 실제로 붙여넣는 곳은 이 파일이 아니라 index.html 안의 아래 블록입니다.
 *
 *   <script>
 *     window.MEMORY_WALL_CONFIG = {
 *       SUPABASE_URL: "",       // ← 여기에 Project URL
 *       SUPABASE_ANON_KEY: ""   // ← 여기에 anon public key
 *     };
 *   </script>
 *
 * 두 값을 비워 두면 이 기기에만 저장되는 "체험 모드"로 동작합니다.
 * anon key 는 공개되어도 안전하도록 RLS(행 단위 보안)가 schema.sql 에 설정되어 있습니다.
 */

window.MEMORY_WALL_CONFIG = {
  SUPABASE_URL: "https://abcdefghijklmn.supabase.co",
  SUPABASE_ANON_KEY: "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.example-anon-key-replace-me"
};
