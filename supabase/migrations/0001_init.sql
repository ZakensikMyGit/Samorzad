-- ============================================================================
-- Jawny Samorząd – schemat startowy (PostgreSQL / Supabase)
-- Odpowiada 1:1 plikowi assets/data/swinoujscie.json
-- Na razie tylko do wglądu – użyjemy go w kroku "migracja na Supabase".
-- ============================================================================

-- ---------- Słowniki (enumy) ----------
create type jurisdiction_level as enum ('municipality', 'county', 'voivodeship', 'national');
create type body_type          as enum ('city_council', 'regional_assembly', 'sejm', 'senate');
create type vote_decision      as enum ('for', 'against', 'abstain', 'absent');
create type voting_result      as enum ('adopted', 'rejected');

-- ---------- Struktura władzy ----------
create table jurisdictions (
  id          uuid primary key default gen_random_uuid(),
  name        text not null,
  level       jurisdiction_level not null,
  teryt       text,                                   -- kod GUS, przyda się przy imporcie
  parent_id   uuid references jurisdictions(id),      -- np. gmina -> województwo
  is_active   boolean not null default false          -- włączamy miasto, gdy ma dane
);

create table bodies (                                 -- organ: rada miasta, sejmik, Sejm...
  id              uuid primary key default gen_random_uuid(),
  jurisdiction_id uuid not null references jurisdictions(id),
  name            text not null,
  body_type       body_type not null,
  seats           int,
  bip_url         text,
  esesja_url      text
);

create table terms (                                  -- kadencja
  id          uuid primary key default gen_random_uuid(),
  body_id     uuid not null references bodies(id),
  name        text not null,
  start_date  date not null,
  end_date    date
);

create table parties (                                -- klub / partia / komitet
  id          uuid primary key default gen_random_uuid(),
  name        text not null,
  short_name  text,
  color_hex   text
);

-- ---------- Ludzie i mandaty ----------
create table persons (
  id          uuid primary key default gen_random_uuid(),
  first_name  text not null,
  last_name   text not null,
  photo_url   text,
  bio         text,
  email       text,
  phone       text
);

create table mandates (
  id                  uuid primary key default gen_random_uuid(),
  person_id           uuid not null references persons(id),
  term_id             uuid not null references terms(id),
  party_id            uuid references parties(id),
  electoral_district  text,
  start_date          date not null,
  end_date            date,
  role                text not null default 'councillor'
);
create index on mandates (term_id);
create index on mandates (person_id);

create table committees (
  id        uuid primary key default gen_random_uuid(),
  body_id   uuid not null references bodies(id),
  term_id   uuid references terms(id),
  name      text not null
);

create table committee_memberships (
  mandate_id    uuid not null references mandates(id) on delete cascade,
  committee_id  uuid not null references committees(id) on delete cascade,
  role          text not null default 'member',
  primary key (mandate_id, committee_id)
);

create table asset_declarations (
  id          uuid primary key default gen_random_uuid(),
  mandate_id  uuid not null references mandates(id) on delete cascade,
  year        int not null,
  kind        text not null,                          -- initial / annual / final
  url         text not null
);

-- ---------- Sesje, uchwały, głosowania ----------
create table sessions (
  id          uuid primary key default gen_random_uuid(),
  term_id     uuid not null references terms(id),
  number      text,
  date        date not null,
  source_url  text
);

create table resolutions (
  id          uuid primary key default gen_random_uuid(),
  body_id     uuid not null references bodies(id),
  number      text,                                   -- null dla odrzuconych projektów
  title       text not null,
  summary     text,
  source_url  text
);

create table votings (
  id             uuid primary key default gen_random_uuid(),
  session_id     uuid not null references sessions(id),
  resolution_id  uuid references resolutions(id),
  subject        text not null,
  voted_at       timestamptz not null,
  votes_for      int not null default 0,
  votes_against  int not null default 0,
  votes_abstain  int not null default 0,
  votes_absent   int not null default 0,
  result         voting_result,
  source_url     text,
  external_id    text unique                          -- ID z eSesji – deduplikacja przy scrapingu
);
create index on votings (voted_at);

create table votes (
  voting_id   uuid not null references votings(id) on delete cascade,
  mandate_id  uuid not null references mandates(id),
  decision    vote_decision not null,
  primary key (voting_id, mandate_id)
);
create index on votes (mandate_id);

-- ---------- Freemium: plany i uprawnienia ----------
create table plans (
  id                  text primary key,              -- 'free', 'pro'
  name                text not null,
  max_jurisdictions   int,                            -- null = bez limitu
  allowed_levels      jurisdiction_level[] not null   -- jakie szczeble widzi plan
);

insert into plans values
  ('free', 'Darmowy', 1,    array['municipality']::jurisdiction_level[]),
  ('pro',  'Pro',     null, array['municipality','county','voivodeship','national']::jurisdiction_level[]);

create table subscriptions (
  user_id     uuid primary key references auth.users(id) on delete cascade,
  plan_id     text not null references plans(id) default 'free',
  valid_until timestamptz,                            -- null = bezterminowo (free)
  provider    text,                                   -- 'google_play' / 'app_store' / 'revenuecat'
  provider_ref text
);

-- Miasta, które użytkownik "odblokował" (w planie free – dokładnie jedno)
create table user_jurisdictions (
  user_id         uuid not null references auth.users(id) on delete cascade,
  jurisdiction_id uuid not null references jurisdictions(id),
  created_at      timestamptz not null default now(),
  primary key (user_id, jurisdiction_id)
);

-- RLS dla tabel z danymi publicznymi dodamy w kroku migracji (dane publiczne
-- czytelne dla wszystkich, a limit planu egzekwowany na user_jurisdictions
-- triggerem + w aplikacji).
