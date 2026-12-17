-- Jagaku: daftar & masuk dengan nama pengguna; nomor WhatsApp tidak wajib.
alter table public.pr_accounts alter column wa drop not null;
alter table public.pr_accounts add column if not exists username text;
do $c$ begin
  if not exists (select 1 from pg_constraint where conname = 'pr_accounts_username_fmt') then
    alter table public.pr_accounts add constraint pr_accounts_username_fmt check (username is null or username ~ '^[a-z][a-z0-9._]{2,19}$');
  end if;
end $c$;
create unique index if not exists pr_accounts_username_uq on public.pr_accounts(username) where username is not null;

-- Cari akun dari nama pengguna (diawali huruf, boleh pakai @) atau nomor WA
create or replace function public.pr_find_account(p text) returns public.pr_accounts
language plpgsql stable security definer set search_path to 'public' as $$
declare v text := trim(coalesce(p,'')); a public.pr_accounts;
begin
  if v ~ '^@?[A-Za-z]' then
    select * into a from public.pr_accounts where username = lower(ltrim(v,'@'));
  elsif v <> '' then
    select * into a from public.pr_accounts where wa = public.pr_norm_wa(v);
  end if;
  return a;
end $$;
revoke all on function public.pr_find_account(text) from public, anon, authenticated;

create or replace function public.pr_acc_json(a public.pr_accounts) returns jsonb language sql stable set search_path to 'public' as $$
  select jsonb_build_object('id',a.id,'wa',a.wa,'username',a.username,'name',a.name,'plan',a.plan,'plan_until',a.plan_until,
    'is_pro', (a.plan in ('pro','lifetime')) or (a.plan = 'trial' and a.plan_until > now()),
    'max_devices',a.max_devices,'has_pass', a.pass_hash is not null, 'user_type', a.user_type)
$$;

drop function if exists public.pr_register(text,text,text,text,text,text,text);
create or replace function public.pr_register(p_wa text default '', p_name text default '', p_pass text default '', p_key text default '',
  p_dev text default '', p_platform text default '', p_type text default '', p_username text default '')
returns jsonb language plpgsql security definer set search_path to 'public', 'extensions' as $$
declare a public.pr_accounts; w text; wraw text := trim(coalesce(p_wa,''));
  u text := lower(ltrim(trim(coalesce(p_username,'')),'@'));
  t text := case when p_type in ('wali','pelajar','pekerja') then p_type end;
begin
  if p_key is null or length(p_key) < 32 then raise exception 'Kunci akses tidak valid'; end if;
  -- Aplikasi lama mengirim nama pengguna lewat kolom p_wa
  if u = '' and wraw ~ '^@?[A-Za-z]' then u := lower(ltrim(wraw,'@')); wraw := ''; end if;
  if u = '' and wraw = '' then return jsonb_build_object('ok',false,'error','Isi nama pengguna.'); end if;
  if u <> '' then
    if u !~ '^[a-z][a-z0-9._]{2,19}$' then
      return jsonb_build_object('ok',false,'error','Nama pengguna 3–20 karakter: huruf kecil, angka, titik atau garis bawah, diawali huruf.'); end if;
    if exists (select 1 from public.pr_accounts where username = u) then
      return jsonb_build_object('ok',false,'error','Nama pengguna ini sudah dipakai. Coba yang lain.'); end if;
  else u := null; end if;
  if wraw <> '' then
    w := public.pr_norm_wa(wraw);
    if w !~ '^62[0-9]{8,13}$' then return jsonb_build_object('ok',false,'error','Nomor WhatsApp tidak valid. Contoh: 0812xxxxxxxx.'); end if;
    if exists (select 1 from public.pr_accounts where wa = w) then
      return jsonb_build_object('ok',false,'error','Nomor ini sudah terdaftar. Silakan masuk dengan kata sandimu.'); end if;
  end if;
  if length(coalesce(p_pass,'')) < 6 then return jsonb_build_object('ok',false,'error','Kata sandi minimal 6 karakter.'); end if;
  if (select count(*) from public.pr_accounts where created_at > now() - interval '1 hour') >= 60 then
    return jsonb_build_object('ok',false,'error','Pendaftaran sedang ramai. Coba lagi sebentar lagi.'); end if;
  insert into public.pr_accounts(wa, username, name, pass_hash, user_type)
    values (w, u, left(trim(coalesce(p_name,'')),40), crypt(p_pass, gen_salt('bf', 10)), t) returning * into a;
  perform public.pr_open_session(a.id, p_key, p_dev, p_platform);
  return jsonb_build_object('ok',true,'account',public.pr_acc_json(a));
end $$;
grant execute on function public.pr_register(text,text,text,text,text,text,text,text) to anon, authenticated;

create or replace function public.pr_login_pass(p_wa text, p_pass text, p_key text, p_dev text default '', p_platform text default '')
returns jsonb language plpgsql security definer set search_path to 'public', 'extensions' as $$
declare a public.pr_accounts; f public.pr_accounts;
begin
  if p_key is null or length(p_key) < 32 then raise exception 'Kunci akses tidak valid'; end if;
  f := public.pr_find_account(p_wa);
  if f.id is not null then select * into a from public.pr_accounts where id = f.id for update; end if;
  if a.id is null then perform pg_sleep(0.6); return jsonb_build_object('ok',false,'error','Nama pengguna/nomor atau kata sandi salah.'); end if;
  if a.status <> 'active' then return jsonb_build_object('ok',false,'error','Akun dinonaktifkan. Hubungi JAGA.'); end if;
  if a.locked_until is not null and a.locked_until > now() then
    return jsonb_build_object('ok',false,'error','Terlalu banyak percobaan salah. Coba lagi dalam ' || ceil(extract(epoch from a.locked_until - now())/60) || ' menit.'); end if;
  if a.pass_hash is null then
    return jsonb_build_object('ok',false,'error','Akun ini belum punya kata sandi. Buka aplikasi di perangkat yang sudah masuk, lalu buat kata sandi di menu Akun.'); end if;
  if crypt(coalesce(p_pass,''), a.pass_hash) <> a.pass_hash then
    update public.pr_accounts set fails = a.fails + 1, locked_until = case when a.fails + 1 >= 5 then now() + interval '30 minutes' else null end where id = a.id;
    perform pg_sleep(0.6);
    return jsonb_build_object('ok',false,'error','Nama pengguna/nomor atau kata sandi salah.');
  end if;
  update public.pr_accounts set fails = 0, locked_until = null where id = a.id;
  perform public.pr_open_session(a.id, p_key, p_dev, p_platform);
  return jsonb_build_object('ok',true,'account',public.pr_acc_json(a));
end $$;

create or replace function public.pr_set_username(p_key text, p_username text) returns jsonb
language plpgsql security definer set search_path to 'public', 'extensions' as $$
declare a public.pr_accounts; u text := lower(ltrim(trim(coalesce(p_username,'')),'@'));
begin
  a := public.pr_session(p_key);
  if u !~ '^[a-z][a-z0-9._]{2,19}$' then
    return jsonb_build_object('ok',false,'error','Nama pengguna 3–20 karakter: huruf kecil, angka, titik atau garis bawah, diawali huruf.'); end if;
  if exists (select 1 from public.pr_accounts where username = u and id <> a.id) then
    return jsonb_build_object('ok',false,'error','Nama pengguna ini sudah dipakai. Coba yang lain.'); end if;
  update public.pr_accounts set username = u where id = a.id returning * into a;
  return jsonb_build_object('ok',true,'account',public.pr_acc_json(a));
end $$;
grant execute on function public.pr_set_username(text,text) to anon, authenticated;

create or replace function public.pr_partner_request(p_key text, p_wa text) returns jsonb
language plpgsql security definer set search_path to 'public', 'extensions' as $$
declare me public.pr_accounts; them public.pr_accounts; l public.pr_share_links;
begin
  me := public.pr_session(p_key);
  them := public.pr_find_account(p_wa);
  if them.id is null then return jsonb_build_object('ok',false,'error','Nama pengguna atau nomor ini belum terdaftar di Jagaku. Ajak dia daftar dulu di jagapatner.my.id/pengingat.'); end if;
  if them.id = me.id then return jsonb_build_object('ok',false,'error','Itu akunmu sendiri.'); end if;
  select * into l from public.pr_share_links k where (k.a = me.id and k.b = them.id) or (k.a = them.id and k.b = me.id);
  if found then
    if l.status = 'ok' then return jsonb_build_object('ok',true,'status','ok','msg','Kalian sudah terhubung.'); end if;
    if l.a = them.id then update public.pr_share_links set status = 'ok' where id = l.id; return jsonb_build_object('ok',true,'status','ok','msg','Terhubung! Dia juga sudah mengajakmu.'); end if;
    return jsonb_build_object('ok',true,'status','pending','msg','Ajakan sudah terkirim. Tunggu dia menerima.');
  end if;
  if (select count(*) from public.pr_share_links k where k.a = me.id and k.created_at > now() - interval '1 day') >= 30 then
    return jsonb_build_object('ok',false,'error','Terlalu banyak ajakan hari ini. Coba lagi besok.'); end if;
  insert into public.pr_share_links(a, b) values (me.id, them.id);
  return jsonb_build_object('ok',true,'status','pending','msg','Ajakan terkirim. Setelah dia menerima, kalian bisa berbagi jadwal & to-do.');
end $$;

-- Ubah fungsi lain secara presisi: setiap penggantian wajib ditemukan
do $p$
declare
  fixes text[][] := array[
    array['public.pr_partners(text)', $$'wa', '••••' || right(o.wa, 4)$$, $$'wa', case when o.wa is null then '@' || coalesce(o.username,'') else '••••' || right(o.wa, 4) end$$],
    array['public.pr_links_mine(text)', $$'wa', left(m.wa,4) || '****' || right(m.wa,3)$$, $$'wa', case when m.wa is null then '@' || coalesce(m.username,'') else left(m.wa,4) || '****' || right(m.wa,3) end$$],
    array['public.pr_owner_accounts(text,text)', $$'wa',a.wa,'name'$$, $$'wa',a.wa,'username',a.username,'name'$$],
    array['public.pr_owner_accounts(text,text)', $$where lower(a.wa) like q$$, $$where lower(coalesce(a.wa,'')) like q or lower(coalesce(a.username,'')) like q$$],
    array['public.pr_owner_account_detail(text,uuid)', $$'wa', a.wa, 'name'$$, $$'wa', a.wa, 'username', a.username, 'name'$$],
    array['public.pr_owner_insights(text)', $$'wa', a.wa, 'name'$$, $$'wa', a.wa, 'username', a.username, 'name'$$],
    array['public.pr_owner_payments(text,text)', $$jsonb_build_object('wa',a.wa,'name'$$, $$jsonb_build_object('wa',a.wa,'username',a.username,'name'$$],
    array['public.pr_wa_due(text)', $$continue when lines is null and later is null;$$, $$continue when coalesce(nullif(r.sd->>'waNumber',''), r.acc_wa) is null;
    continue when lines is null and later is null;$$]
  ];
  i int; d text; d2 text;
begin
  for i in 1..array_length(fixes,1) loop
    d := pg_get_functiondef(fixes[i][1]::regprocedure);
    d2 := replace(d, fixes[i][2], fixes[i][3]);
    if d2 = d then raise exception 'Teks tidak ditemukan di %: %', fixes[i][1], fixes[i][2]; end if;
    execute d2;
  end loop;
end $p$;
