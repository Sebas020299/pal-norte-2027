-- Ejecutar una vez en el SQL Editor de un proyecto Supabase dedicado.
-- Los datos privados solo se acceden por la función RPC, usando un token de integrante.
create schema if not exists squad_private;
revoke all on schema squad_private from public, anon, authenticated;
create table if not exists squad_private.rooms (
 code text primary key check(code ~ '^[A-F0-9]{12}$'),
 name text not null check(char_length(name) between 1 and 50),
 created_at timestamptz not null default now()
);
create table if not exists squad_private.members (
 id uuid primary key default gen_random_uuid(),
 room text not null references squad_private.rooms(code) on delete cascade,
 token uuid not null unique,
 name text not null check(char_length(name) between 1 and 30),
 created_at timestamptz not null default now()
);
create unique index if not exists squad_member_name on squad_private.members(room,lower(name));
create table if not exists squad_private.votes (
 person uuid not null references squad_private.members(id) on delete cascade,
 artist text not null, value smallint not null check(value between 0 and 3),
 primary key(person,artist)
);
create table if not exists squad_private.schedule (
 room text not null references squad_private.rooms(code) on delete cascade,
 artist text not null, start_time text not null, end_time text not null,
 stage text not null default '', primary key(room,artist)
);
alter table squad_private.rooms enable row level security;
alter table squad_private.members enable row level security;
alter table squad_private.votes enable row level security;
alter table squad_private.schedule enable row level security;
revoke all on all tables in schema squad_private from public, anon, authenticated;

create or replace function public.squad_planner(action text, payload jsonb)
returns jsonb language plpgsql security definer set search_path = pg_catalog, squad_private as $$
declare
 c text := upper(coalesce(payload->>'code',''));
 t uuid;
 p uuid;
 nm text := btrim(coalesce(payload->>'name',''));
 g text := btrim(coalesce(payload->>'group',''));
 a text := coalesce(payload->>'artist','');
 v integer;
 st text := coalesce(payload->>'start','');
 en text := coalesce(payload->>'end','');
 stage_name text := coalesce(payload->>'stage','');
 d integer; i integer; result jsonb;
begin
 if c !~ '^[A-F0-9]{12}$' then raise exception 'Código de sala inválido'; end if;
 begin t := (payload->>'token')::uuid; exception when others then raise exception 'Token inválido'; end;
 if t is null then raise exception 'Token requerido'; end if;
 if action in ('create','join') then
   if char_length(nm) not between 1 and 30 then raise exception 'Nombre inválido'; end if;
   if action='create' then
     if char_length(g) not between 1 and 50 then raise exception 'Nombre de grupo inválido'; end if;
     insert into squad_private.rooms(code,name) values(c,g);
   else
     perform 1 from squad_private.rooms r where r.code=c for update;
     if not found then raise exception 'No se encontró la sala'; end if;
     if (select count(*) from squad_private.members m where m.room=c)>=30 then raise exception 'Sala llena (30 integrantes)'; end if;
   end if;
   if exists(select 1 from squad_private.members m where m.room=c and lower(m.name)=lower(nm)) then raise exception 'Ese nombre ya está en la sala'; end if;
   insert into squad_private.members(room,token,name) values(c,t,nm) returning id into p;
 else
   select m.id into p from squad_private.members m where m.room=c and m.token=t;
   if p is null then raise exception 'No tienes acceso a esta sala'; end if;
   if action in ('vote','schedule') then
     if a !~ '^[0-2]-[0-9]{1,2}$' then raise exception 'Artista inválido'; end if;
     d:=split_part(a,'-',1)::int; i:=split_part(a,'-',2)::int;
     if i<0 or (d=0 and i>=36) or (d=1 and i>=38) or (d=2 and i>=32) or a<>(d::text||'-'||i::text) then raise exception 'Artista inválido'; end if;
   end if;
   if action='vote' then
     if payload->'value' is null or payload->'value'='null'::jsonb then
       delete from squad_private.votes x where x.person=p and x.artist=a;
     else
       if (payload->>'value') !~ '^[0-3]$' then raise exception 'Voto inválido'; end if;
       v:=(payload->>'value')::integer;
       insert into squad_private.votes(person,artist,value) values(p,a,v)
       on conflict(person,artist) do update set value=excluded.value;
     end if;
   elsif action='schedule' then
     if coalesce(payload->>'remove','false')='true' then
       delete from squad_private.schedule s where s.room=c and s.artist=a;
     else
       if st !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$' or en !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$' or st=en or char_length(stage_name)>50 then raise exception 'Horario inválido'; end if;
       if mod((split_part(en,':',1)::int*60+split_part(en,':',2)::int)-(split_part(st,':',1)::int*60+split_part(st,':',2)::int)+1440,1440)>720 then raise exception 'Duración superior a 12 horas'; end if;
       insert into squad_private.schedule(room,artist,start_time,end_time,stage) values(c,a,st,en,stage_name)
       on conflict(room,artist) do update set start_time=excluded.start_time,end_time=excluded.end_time,stage=excluded.stage;
     end if;
   elsif action<>'snapshot' then raise exception 'Acción inválida';
   end if;
 end if;
 select jsonb_build_object('person',p,'data',jsonb_build_object(
  'name',r.name,
  'members',coalesce((select jsonb_agg(jsonb_build_object('id',m.id,'name',m.name) order by m.created_at,m.id) from squad_private.members m where m.room=c),'[]'::jsonb),
  'votes',coalesce((select jsonb_agg(jsonb_build_object('person',x.person,'artist',x.artist,'value',x.value) order by x.person,x.artist) from squad_private.votes x join squad_private.members m on x.person=m.id where m.room=c),'[]'::jsonb),
  'schedule',coalesce((select jsonb_agg(jsonb_build_object('artist',s.artist,'start',s.start_time,'end',s.end_time,'stage',s.stage) order by s.artist) from squad_private.schedule s where s.room=c),'[]'::jsonb)
 )) into result from squad_private.rooms r where r.code=c;
 return result;
end $$;
revoke all on function public.squad_planner(text,jsonb) from public, authenticated;
grant execute on function public.squad_planner(text,jsonb) to anon;
notify pgrst, 'reload schema';
