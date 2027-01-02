-- =====================================================================
--  UniQuiz Pro · Supabase 云端同步 · 一键建表脚本 (v3 · 多用户 + 同步码哈希)
-- =====================================================================
--
--  用途：每个人用自己的「同步码」作为一个独立空间，彼此的数据互相隔离。
--  模式：无需登录；一个 Supabase 项目可以服务很多人，各自的同步码 = 各自的房间。
--
--  ---------- 操作步骤 ----------
--
--  1) 注册 / 登录 https://supabase.com ，点「New project」新建一个项目
--     （区域选离你近的，例如 Singapore；数据库密码随便设，本项目用不到）。
--
--  2) 等 1~2 分钟项目初始化完成后，打开左侧「SQL Editor」，
--     把本文件「第 2 部分 + 第 3 部分」的 SQL 整段粘贴进去，点「Run」执行。
--     —— 执行前请先把脚本里所有 REPLACE_WITH_YOUR_SYNC_SECRET（共 4 处，
--        都在第 3 部分）换成你自己要用的同步码。
--        若你是从旧版升级，请把它换回你原来的同步码，这样已有数据不会丢。
--
--  3) 左侧「Project Settings」→「API」，复制两个公开值备用：
--        · Project URL          （形如 https://xxxx.supabase.co）
--        · Project API keys → anon / publishable
--     然后把这台服务器「内置」进网页源码：
--        uniquiz_pro.html 里的 DEFAULT_SUPABASE_URL / DEFAULT_SUPABASE_ANON_KEY
--     这样普通用户打开网页后，不需要填任何地址或 Key。
--
--  4) 打开网页：会先看到全屏的「同步码登录门禁」。
--        · 输入一个别人猜不到的同步码（或点「随机生成」），点「进入学习空间」；
--        · 若该同步码在云端还没有数据，会二次确认「是否创建新学习空间」；
--        · 只有你自己需要换服务器时，才展开门禁里的「使用自建服务器？」。
--
--  5) 想把网页分享给别人用：别人打开网页后，输入他们自己的同步码即可，
--     每个人自动拥有一个独立空间（题、进度、错题、笔记互不可见），
--     不需要再建 Supabase 项目，也不需要填 URL / Key。
--
--  ---------- 安全说明（重要，请读） ----------
--  本方案是「无需登录」模式：anon key 是公开信息（浏览器端可见），
--  真正的门槛是「同步码」。谁的同步码相同，谁就看到同一份数据。
--  → 网页会把同步码做 SHA-256 之后才发给云端，数据库里存的 owner 是哈希值，
--    网络请求与数据库里都不会出现明文同步码。
--  → 明文同步码只存在各自设备的 localStorage，不写进源码，所以推到公开仓库也安全。
--  → 请让每个人都用「别人猜不到」的同步码（网页会对过短的同步码给出提醒）。
--  → 如需更强的账号隔离，可再加一层邮箱登录（届时告诉我即可）。
-- =====================================================================


-- =====================================================================
--  第 2 部分：表结构 + 行级安全（RLS）策略
-- =====================================================================
--  多用户设计要点：
--    · 每张表都有一列 owner = 数据拥有者的同步码。
--    · 主键改为 (owner, 原主键)：这样不同用户即使题目 id 相同也不会互相覆盖。
--    · RLS 策略：只能读写 owner = 请求头 x-sync-key 的行。
--      （网页通过 supabase-js 的 global.headers 自动带上 x-sync-key）
--    · 共 5 张表：题库 / 进度 / 课程结构 / 笔记本 / 导入错题（uq_mistakes）。

-- ---------- 表 1：题目 ----------
create table if not exists public.uq_questions (
  owner       text not null,
  id          text not null,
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
  deleted     boolean not null default false,
  primary key (owner, id)
);

-- ---------- 表 2：进度 / 错题本 ----------
create table if not exists public.uq_progress (
  owner            text not null,
  id               text not null,
  attempts         int default 0,
  wrong_count      int default 0,
  last_wrong_at    timestamptz,
  last_user_answer jsonb,
  mastered         boolean default false,
  bookmarked       boolean default false,
  note             text default '',
  last_correct     boolean,
  updated_at       timestamptz not null default now(),
  deleted          boolean not null default false,
  primary key (owner, id)
);

-- ---------- 表 3：自定义结构（课程 / 章节 taxonomy） ----------
create table if not exists public.uq_meta (
  owner      text not null,
  key        text not null,
  value      jsonb,
  updated_at timestamptz not null default now(),
  deleted    boolean not null default false,
  primary key (owner, key)
);

-- ---------- 表 4：笔记本（Markdown 笔记，按课程分类） ----------
create table if not exists public.uq_notes (
  owner       text not null,
  id          text not null,
  subject     text,
  title       text,
  content     text,
  source      text,
  question_id text,
  created_at  timestamptz default now(),
  updated_at  timestamptz not null default now(),
  deleted     boolean not null default false,
  primary key (owner, id)
);

-- ---------- 表 5：导入错题（从外部 .json 导入的错题，独立于做题自动收录的智能错题本） ----------
create table if not exists public.uq_mistakes (
  owner            text not null,
  id               text not null,
  date             text,
  subject          text,
  chapter          text,
  type             text,
  difficulty       int,
  tags             jsonb default '[]'::jsonb,
  question         text,
  options          jsonb default '[]'::jsonb,
  answer           jsonb,
  hint             text,
  explanation      text,
  note             text,
  attempts         int default 0,
  wrong_count      int default 0,
  last_wrong_at    timestamptz,
  last_user_answer jsonb,
  last_correct     boolean,
  mastered         boolean default false,
  updated_at       timestamptz not null default now(),
  deleted          boolean not null default false,
  primary key (owner, id)
);

-- ---------- 旧表补列（含多用户新增的 owner 列） ----------
-- create table if not exists 不会给已经存在的表加新列。
-- 笔记本若是早期建的，会缺 question_id / source / deleted，推送会失败，
-- 网页却可能仍显示「正常、云端 0 条」。下面的语句可重复执行。
alter table public.uq_questions add column if not exists owner text;
alter table public.uq_questions add column if not exists updated_at timestamptz not null default now();
alter table public.uq_questions add column if not exists deleted boolean not null default false;

alter table public.uq_progress add column if not exists owner text;
alter table public.uq_progress add column if not exists updated_at timestamptz not null default now();
alter table public.uq_progress add column if not exists deleted boolean not null default false;

alter table public.uq_meta add column if not exists owner text;
alter table public.uq_meta add column if not exists updated_at timestamptz not null default now();
alter table public.uq_meta add column if not exists deleted boolean not null default false;

alter table public.uq_notes add column if not exists owner text;
alter table public.uq_notes add column if not exists subject text;
alter table public.uq_notes add column if not exists title text;
alter table public.uq_notes add column if not exists content text;
alter table public.uq_notes add column if not exists source text;
alter table public.uq_notes add column if not exists question_id text;
alter table public.uq_notes add column if not exists created_at timestamptz default now();
alter table public.uq_notes add column if not exists updated_at timestamptz not null default now();
alter table public.uq_notes add column if not exists deleted boolean not null default false;

-- ---------- 开启行级安全 ----------
alter table public.uq_questions enable row level security;
alter table public.uq_progress  enable row level security;
alter table public.uq_meta      enable row level security;
alter table public.uq_notes     enable row level security;
alter table public.uq_mistakes  enable row level security;

-- ---------- 授权（Supabase 默认通常已授权，这里显式补一份以防万一） ----------
grant select, insert, update, delete on public.uq_questions to anon;
grant select, insert, update, delete on public.uq_progress  to anon;
grant select, insert, update, delete on public.uq_meta      to anon;
grant select, insert, update, delete on public.uq_notes     to anon;
grant select, insert, update, delete on public.uq_mistakes  to anon;

-- ---------- 策略：只能读写 owner = 请求头 x-sync-key 的行 ----------
-- （网页会通过 supabase-js 的 global.headers 自动带上这个头）
drop policy if exists "uq_questions_sync_guard" on public.uq_questions;
create policy "uq_questions_sync_guard" on public.uq_questions
  for all to anon
  using      ( owner = coalesce(nullif(current_setting('request.headers', true), '')::json ->> 'x-sync-key', '') )
  with check ( owner = coalesce(nullif(current_setting('request.headers', true), '')::json ->> 'x-sync-key', '') );

drop policy if exists "uq_progress_sync_guard" on public.uq_progress;
create policy "uq_progress_sync_guard" on public.uq_progress
  for all to anon
  using      ( owner = coalesce(nullif(current_setting('request.headers', true), '')::json ->> 'x-sync-key', '') )
  with check ( owner = coalesce(nullif(current_setting('request.headers', true), '')::json ->> 'x-sync-key', '') );

drop policy if exists "uq_meta_sync_guard" on public.uq_meta;
create policy "uq_meta_sync_guard" on public.uq_meta
  for all to anon
  using      ( owner = coalesce(nullif(current_setting('request.headers', true), '')::json ->> 'x-sync-key', '') )
  with check ( owner = coalesce(nullif(current_setting('request.headers', true), '')::json ->> 'x-sync-key', '') );

drop policy if exists "uq_notes_sync_guard" on public.uq_notes;
create policy "uq_notes_sync_guard" on public.uq_notes
  for all to anon
  using      ( owner = coalesce(nullif(current_setting('request.headers', true), '')::json ->> 'x-sync-key', '') )
  with check ( owner = coalesce(nullif(current_setting('request.headers', true), '')::json ->> 'x-sync-key', '') );

drop policy if exists "uq_mistakes_sync_guard" on public.uq_mistakes;
create policy "uq_mistakes_sync_guard" on public.uq_mistakes
  for all to anon
  using      ( owner = coalesce(nullif(current_setting('request.headers', true), '')::json ->> 'x-sync-key', '') )
  with check ( owner = coalesce(nullif(current_setting('request.headers', true), '')::json ->> 'x-sync-key', '') );


-- =====================================================================
--  第 3 部分：把「旧版单用户表」升级为多用户 + 同步码哈希结构（已是最新则无副作用）
-- =====================================================================
--  执行前请把下面的 REPLACE_WITH_YOUR_SYNC_SECRET（共 4 处）换成
--  你原来在网页里输入的那串同步码 —— 这样你已有的题库 / 进度 / 笔记会归到你名下，不会丢。
--  脚本会自动把它 SHA-256 成 owner（明文同步码不会进数据库）。
--  全新（空）项目执行本段不会产生任何影响。

-- 3.1 先给老数据打上归属（owner 为空的行归到你名下）
update public.uq_questions set owner = 'REPLACE_WITH_YOUR_SYNC_SECRET' where owner is null;
update public.uq_progress  set owner = 'REPLACE_WITH_YOUR_SYNC_SECRET' where owner is null;
update public.uq_meta      set owner = 'REPLACE_WITH_YOUR_SYNC_SECRET' where owner is null;
update public.uq_notes     set owner = 'REPLACE_WITH_YOUR_SYNC_SECRET' where owner is null;

-- 3.2 owner 不可为空
alter table public.uq_questions alter column owner set not null;
alter table public.uq_progress  alter column owner set not null;
alter table public.uq_meta      alter column owner set not null;
alter table public.uq_notes     alter column owner set not null;

-- 3.3 主键升级为 (owner, 原主键)
alter table public.uq_questions drop constraint if exists uq_questions_pkey;
alter table public.uq_questions add  primary key (owner, id);
alter table public.uq_progress  drop constraint if exists uq_progress_pkey;
alter table public.uq_progress  add  primary key (owner, id);
alter table public.uq_meta      drop constraint if exists uq_meta_pkey;
alter table public.uq_meta      add  primary key (owner, key);
alter table public.uq_notes     drop constraint if exists uq_notes_pkey;
alter table public.uq_notes     add  primary key (owner, id);

-- 3.4 同步码哈希化（重要）
--     新版网页把「同步码」先做 SHA-256 再当 owner / x-sync-key 发过来，
--     所以数据库里存的必须是哈希值。这里把历史上存过明文同步码的行统一换成哈希，
--     已经是 64 位十六进制（sha256 结果）的行会自动跳过，重复执行也安全。
create extension if not exists pgcrypto with schema extensions;
update public.uq_questions set owner = encode(extensions.digest(owner, 'sha256'), 'hex') where owner !~ '^[0-9a-f]{64}$';
update public.uq_progress  set owner = encode(extensions.digest(owner, 'sha256'), 'hex') where owner !~ '^[0-9a-f]{64}$';
update public.uq_meta      set owner = encode(extensions.digest(owner, 'sha256'), 'hex') where owner !~ '^[0-9a-f]{64}$';
update public.uq_notes     set owner = encode(extensions.digest(owner, 'sha256'), 'hex') where owner !~ '^[0-9a-f]{64}$';
update public.uq_mistakes  set owner = encode(extensions.digest(owner, 'sha256'), 'hex') where owner !~ '^[0-9a-f]{64}$';

-- 让 PostgREST 立刻认识新结构（否则可能仍报 schema cache 错误）
notify pgrst, 'reload schema';

-- =====================================================================
--  完成。打开网页后，在「同步码登录门禁」里输入你的同步码即可进入学习空间
--  （项目地址 / 匿名 Key 已内置在网页里，普通用户无需填写）。
--  提示：脚本可重复执行（create table if not exists / add column if not exists /
--        drop policy if exists / 3.4 的哈希迁移都是幂等的），
--        已建过旧版表的项目重跑一次即可升级。
-- =====================================================================
