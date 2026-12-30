-- =====================================================================
--  UniQuiz Pro · Supabase 云端同步 · 一键建表脚本 (v1)
-- =====================================================================
--
--  用途：让 iPad 和电脑共用同一份题库 / 进度 / 错题 / 自定义课程章节。
--  模式：无需登录（单用户自用），所有设备共用一个「同步密钥」来保护数据。
--
--  ---------- 操作步骤 ----------
--
--  1) 注册 / 登录 https://supabase.com ，点「New project」新建一个项目
--     （区域选离你近的，例如 Singapore；数据库密码随便设，本项目用不到）。
--
--  2) 等 1~2 分钟项目初始化完成后，打开左侧「SQL Editor」，
--     把本文件「第 2 部分」的 SQL 整段粘贴进去，点「Run」执行。
--     —— 执行前请先把脚本里 4 处 REPLACE_WITH_YOUR_SYNC_SECRET
--        换成你自己想的一串随机字符（例如 uq-3f9a1c7e-我的专属密钥）。
--        这串字符要跟网页配置里的 syncKey 完全一致。
--
--  3) 左侧「Project Settings」→「API」，复制两个公开值备用：
--        · Project URL          （形如 https://xxxx.supabase.co）
--        · Project API keys → anon / publishable
--
--  4) 打开网页，点左下角那个显示「本地模式」的按钮（云端同步设置）：
--        · 同步码：填与上面 SQL 里一致的同步密钥（必填）
--        · 「高级设置」里可填 Project URL 与 anon Key
--          （默认已内置本项目的 URL/anon Key，通常无需改）
--     点「保存并同步」，按钮变为「已同步」即接通成功。
--     提示：同步码只保存在你本机，不会写进源码，因此推到公开仓库也安全。
--
--  5) 部署给 iPad 用（推荐）：把 uniquiz_pro.html 传到 GitHub Pages /
--     Netlify / Vercel 等静态托管，iPad 用浏览器打开该网址即可。
--     之后在任意设备上的改动都会自动同步到云端，另一台打开时自动拉取。
--
--  ---------- 安全说明（重要，请读） ----------
--  本方案是「无需登录」的自用模式：anon key 是公开信息（浏览器端可见），
--  真正的门槛是「同步密钥」，它只保存在各设备本地、不写进源码。
--  因此它更像「防止无关人员误访问」而不是真正的加密保护。
--  → 请务必：① 使用一个别人猜不到的同步密钥；② 不要把网页地址公开分享。
--  如果你以后想要真正的账号隔离与更高安全性，可以再加一层邮箱登录
--  （本项目已预留改造空间，届时告诉我即可）。
-- =====================================================================


-- =====================================================================
--  第 2 部分：表结构 + 行级安全（RLS）策略
-- =====================================================================
--  提示：下方策略里出现的 'REPLACE_WITH_YOUR_SYNC_SECRET' 有两处，
--        请务必替换成你自己的随机密钥（与网页 syncKey 保持一致）。

-- ---------- 表 1：题目 ----------
create table if not exists public.uq_questions (
  id          text primary key,
  subject     text,
  chapter     text,
  type        text,
  difficulty  int,
  tags        jsonb default '[]'::jsonb,
  question    text,
  options     jsonb default '[]'::jsonb,
  answer      jsonb,
  hint        text,
  explanation text,
  updated_at  timestamptz not null default now(),
  deleted     boolean not null default false
);

-- ---------- 表 2：进度 / 错题本 ----------
create table if not exists public.uq_progress (
  id               text primary key,
  attempts         int default 0,
  wrong_count      int default 0,
  last_wrong_at    timestamptz,
  last_user_answer jsonb,
  mastered         boolean default false,
  bookmarked       boolean default false,
  note             text default '',
  last_correct     boolean,
  updated_at       timestamptz not null default now(),
  deleted          boolean not null default false
);

-- ---------- 表 3：自定义结构（课程 / 章节 taxonomy） ----------
create table if not exists public.uq_meta (
  key        text primary key,
  value      jsonb,
  updated_at timestamptz not null default now(),
  deleted    boolean not null default false
);

-- ---------- 表 4：笔记本（Markdown 笔记，按课程分类） ----------
create table if not exists public.uq_notes (
  id          text primary key,
  subject     text,
  title       text,
  content     text,
  source      text,
  question_id text,
  created_at  timestamptz default now(),
  updated_at  timestamptz not null default now(),
  deleted     boolean not null default false
);

-- ---------- 开启行级安全 ----------
alter table public.uq_questions enable row level security;
alter table public.uq_progress  enable row level security;
alter table public.uq_meta      enable row level security;
alter table public.uq_notes     enable row level security;

-- ---------- 授权（Supabase 默认通常已授权，这里显式补一份以防万一） ----------
grant select, insert, update, delete on public.uq_questions to anon;
grant select, insert, update, delete on public.uq_progress  to anon;
grant select, insert, update, delete on public.uq_meta      to anon;
grant select, insert, update, delete on public.uq_notes     to anon;

-- ---------- 策略：请求头 x-sync-key 必须匹配才放行 ----------
-- （网页会通过 supabase-js 的 global.headers 自动带上这个头）
drop policy if exists "uq_questions_sync_guard" on public.uq_questions;
create policy "uq_questions_sync_guard" on public.uq_questions
  for all to anon
  using      ( coalesce(nullif(current_setting('request.headers', true), '')::json ->> 'x-sync-key', '') = 'REPLACE_WITH_YOUR_SYNC_SECRET' )
  with check ( coalesce(nullif(current_setting('request.headers', true), '')::json ->> 'x-sync-key', '') = 'REPLACE_WITH_YOUR_SYNC_SECRET' );

drop policy if exists "uq_progress_sync_guard" on public.uq_progress;
create policy "uq_progress_sync_guard" on public.uq_progress
  for all to anon
  using      ( coalesce(nullif(current_setting('request.headers', true), '')::json ->> 'x-sync-key', '') = 'REPLACE_WITH_YOUR_SYNC_SECRET' )
  with check ( coalesce(nullif(current_setting('request.headers', true), '')::json ->> 'x-sync-key', '') = 'REPLACE_WITH_YOUR_SYNC_SECRET' );

drop policy if exists "uq_meta_sync_guard" on public.uq_meta;
create policy "uq_meta_sync_guard" on public.uq_meta
  for all to anon
  using      ( coalesce(nullif(current_setting('request.headers', true), '')::json ->> 'x-sync-key', '') = 'REPLACE_WITH_YOUR_SYNC_SECRET' )
  with check ( coalesce(nullif(current_setting('request.headers', true), '')::json ->> 'x-sync-key', '') = 'REPLACE_WITH_YOUR_SYNC_SECRET' );

drop policy if exists "uq_notes_sync_guard" on public.uq_notes;
create policy "uq_notes_sync_guard" on public.uq_notes
  for all to anon
  using      ( coalesce(nullif(current_setting('request.headers', true), '')::json ->> 'x-sync-key', '') = 'REPLACE_WITH_YOUR_SYNC_SECRET' )
  with check ( coalesce(nullif(current_setting('request.headers', true), '')::json ->> 'x-sync-key', '') = 'REPLACE_WITH_YOUR_SYNC_SECRET' );

-- =====================================================================
--  完成。回到网页配置 CLOUD_CONFIG 填好 url / anonKey / syncKey 即可。
--  提示：脚本可重复执行（create table if not exists / drop policy if exists），
--        已建过旧版表的项目，重跑一次即可补上「笔记本」所需的 uq_notes 表。
-- =====================================================================
