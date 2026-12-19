-- =============================================================
-- Mapa de dificultades · Base de datos en Supabase
-- Pegar todo en Supabase > SQL Editor > New query > Run
-- Se puede ejecutar más de una vez sin romper nada.
-- =============================================================

-- 1) Dificultades identificadas (una fila por medidor)
create table if not exists public.dificultades (
  id               text primary key,            -- 'M' + número de medidor
  medidor          text,
  tipo             text not null,               -- interno | reja | tapiado | directo | otro
  sub              text,                        -- pinza | amoladora
  descripcion      text,                        -- último resultado informado
  codigo           text,
  fecha            timestamptz,                 -- fecha del último resultado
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
  geo              text,                        -- gps | georef | osm | archivo | manual
  estado           text not null default 'pendiente',   -- pendiente | cambiado
  cambiado         timestamptz,
  hist             jsonb not null default '[]'::jsonb,  -- historial de resultados
  obs              text,
  alta             timestamptz not null default now(),
  actualizado      timestamptz not null default now(),
  actualizado_por  text
);
create index if not exists dificultades_medidor_idx on public.dificultades (medidor);
create index if not exists dificultades_partido_idx on public.dificultades (partido);
create index if not exists dificultades_tipo_estado_idx on public.dificultades (tipo, estado);

-- 2) Direcciones ya ubicadas (para no volver a buscarlas)
create table if not exists public.geocache (
  k     text primary key,
  lat   double precision,
  lng   double precision,
  how   text,
  fail  integer not null default 0
);

-- 3) Registro de cargas al histórico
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

-- 4) Comparaciones: solo el resultado, nunca el archivo completo
create table if not exists public.comparaciones (
  id             bigint generated always as identity primary key,
  archivo        text,
  recibidas      integer,
  coincidencias  integer,
  por_medidor    integer,
  por_direccion  integer,
  items          jsonb not null default '[]'::jsonb,   -- las tareas que coincidieron
  usuario        text,
  creado         timestamptz not null default now()
);
create index if not exists comparaciones_creado_idx on public.comparaciones (creado desc);

-- 5) Seguridad: solo usuarios con sesión iniciada (los supervisores que des de alta)
alter table public.dificultades  enable row level security;
alter table public.geocache      enable row level security;
alter table public.cargas        enable row level security;
alter table public.comparaciones enable row level security;

drop policy if exists "supervisores" on public.dificultades;
drop policy if exists "supervisores" on public.geocache;
drop policy if exists "supervisores" on public.cargas;
drop policy if exists "supervisores" on public.comparaciones;

create policy "supervisores" on public.dificultades  for all to authenticated using (true) with check (true);
create policy "supervisores" on public.geocache      for all to authenticated using (true) with check (true);
create policy "supervisores" on public.cargas        for all to authenticated using (true) with check (true);
create policy "supervisores" on public.comparaciones for all to authenticated using (true) with check (true);

-- Los usuarios sin sesión (anon) no tienen ninguna política: no ven ni escriben nada.
