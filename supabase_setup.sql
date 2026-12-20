-- =============================================================
-- Mapa de dificultades · Base de datos en Supabase (versión 3)
-- Pegar TODO en Supabase > SQL Editor > New query > Run.
-- Se puede ejecutar sobre la versión anterior: no borra datos.
-- =============================================================

-- 1) Dificultades identificadas (una fila por medidor)
create table if not exists public.dificultades (
  id               text primary key,            -- 'M' + número de medidor
  medidor          text,
  tipo             text not null,               -- interno | reja | tapiado | directo | otro
  sub              text,                        -- pinza | amoladora
  descripcion      text,                        -- último resultado informado
  codigo           text,
  fecha            timestamptz,
  operario         text,
  origen           text,                        -- Comunicados | Relevamiento | Planilla
  calle            text,
  numero           text,
  direccion        text,
  entre            text,
  localidad        text,
  partido          text,
  lat              double precision,
  lng              double precision,
  geo              text,
  estado           text not null default 'pendiente',   -- pendiente | cambiado
  cambiado         timestamptz,
  hist             jsonb not null default '[]'::jsonb,
  obs              text,
  alta             timestamptz not null default now(),
  actualizado      timestamptz not null default now(),
  actualizado_por  text
);
-- clave de dirección normalizada (calle|número|partido) para cruzar por dirección
alter table public.dificultades add column if not exists addr_key text;
create index if not exists dificultades_medidor_idx on public.dificultades (medidor);
create index if not exists dificultades_addr_idx    on public.dificultades (addr_key);
create index if not exists dificultades_tipo_estado_idx on public.dificultades (tipo, estado);

-- 2) Registro de cargas
create table if not exists public.cargas (
  id            bigint generated always as identity primary key,
  archivo       text,
  tipo          text,
  nuevos        integer,
  actualizados  integer,
  cambiados     integer,
  usuario       text,
  creado        timestamptz not null default now()
);

-- 3) Comparaciones: solo el resultado, nunca el archivo completo
create table if not exists public.comparaciones (
  id             bigint generated always as identity primary key,
  archivo        text,
  recibidas      integer,
  coincidencias  integer,
  por_medidor    integer,
  por_direccion  integer,
  items          jsonb not null default '[]'::jsonb,
  usuario        text,
  creado         timestamptz not null default now()
);
create index if not exists comparaciones_creado_idx on public.comparaciones (creado desc);

-- (tabla de la versión anterior, ya no se usa; se deja por si tiene datos)
create table if not exists public.geocache (k text primary key, lat double precision, lng double precision, how text, fail integer not null default 0);

-- 4) Cruce dentro de la base: devuelve solo los medidores/direcciones pedidos
create or replace function public.buscar_dificultades(meds text[], claves text[] default null, solo_dif boolean default true)
returns setof public.dificultades
language sql stable
as $$
  select d.*
  from public.dificultades d
  where (d.medidor = any(meds) or (claves is not null and d.addr_key = any(claves)))
    and (not solo_dif or d.tipo in ('interno','reja','tapiado'))
  order by d.id
$$;

-- 5) Totales de la base por tipo y estado
create or replace function public.resumen_base()
returns table(tipo text, estado text, cantidad bigint)
language sql stable
as $$
  select tipo, estado, count(*) from public.dificultades group by tipo, estado
$$;

-- 6) Permisos: SOLO para usuarios con sesión iniciada (los supervisores)
grant usage on schema public to authenticated;
grant select, insert, update, delete on public.dificultades, public.cargas, public.comparaciones, public.geocache to authenticated;
grant usage, select on all sequences in schema public to authenticated;
grant execute on function public.buscar_dificultades(text[], text[], boolean) to authenticated;
grant execute on function public.resumen_base() to authenticated;
revoke all on public.dificultades, public.cargas, public.comparaciones, public.geocache from anon;
revoke execute on function public.buscar_dificultades(text[], text[], boolean) from public, anon;
revoke execute on function public.resumen_base() from public, anon;

-- 7) Seguridad por filas
alter table public.dificultades  enable row level security;
alter table public.cargas        enable row level security;
alter table public.comparaciones enable row level security;
alter table public.geocache      enable row level security;
drop policy if exists "supervisores" on public.dificultades;
drop policy if exists "supervisores" on public.cargas;
drop policy if exists "supervisores" on public.comparaciones;
drop policy if exists "supervisores" on public.geocache;
create policy "supervisores" on public.dificultades  for all to authenticated using (true) with check (true);
create policy "supervisores" on public.cargas        for all to authenticated using (true) with check (true);
create policy "supervisores" on public.comparaciones for all to authenticated using (true) with check (true);
create policy "supervisores" on public.geocache      for all to authenticated using (true) with check (true);
