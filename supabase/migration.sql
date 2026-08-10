-- ============================================================
--  X2YZL PORTFOLIO — Migración Supabase (PostgreSQL)
--  Proyecto: nhbecexixvujqvfprvax
--  Aplicar tras reactivar el proyecto (supabase.com/dashboard)
-- ============================================================

-- ------------------------------------------------------------
-- 1) TABLAS
-- ------------------------------------------------------------

-- Contenido del sitio: una fila por sección (payload JSONB = espejo de DEFAULT_SITE)
create table if not exists public.site_content (
  section    text primary key,
  payload    jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

-- Mensajes del formulario de contacto
create table if not exists public.messages (
  id         uuid primary key default gen_random_uuid(),
  name       text not null default '',
  email      text not null default '',
  body       text not null default '',
  read       boolean not null default false,
  created_at timestamptz not null default now()
);

-- Analítica de visitas (una fila por visita de sesión)
create table if not exists public.page_views (
  id        bigint generated always as identity primary key,
  path      text not null default '/',
  viewed_at timestamptz not null default now()
);

-- Administradores autorizados (email)
create table if not exists public.site_admins (
  email text primary key
);

-- ------------------------------------------------------------
-- 2) TRIGGER updated_at en site_content
-- ------------------------------------------------------------
create or replace function public.touch_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end $$;

drop trigger if exists trg_site_content_touch on public.site_content;
create trigger trg_site_content_touch
  before insert or update on public.site_content
  for each row execute function public.touch_updated_at();

-- ------------------------------------------------------------
-- 3) FUNCIÓN is_admin() — SECURITY DEFINER (evita recursión RLS)
-- ------------------------------------------------------------
create or replace function public.is_admin()
returns boolean
language sql
security definer
set search_path = public
as $$
  select exists (select 1 from public.site_admins where email = auth.jwt() ->> 'email');
$$;

-- ------------------------------------------------------------
-- 4) RLS
-- ------------------------------------------------------------
alter table public.site_content enable row level security;
alter table public.messages    enable row level security;
alter table public.page_views  enable row level security;
alter table public.site_admins enable row level security;

-- site_content: lectura pública, escritura solo admin
drop policy if exists "site_content_select_public" on public.site_content;
create policy "site_content_select_public" on public.site_content
  for select using (true);

drop policy if exists "site_content_write_admin" on public.site_content;
create policy "site_content_write_admin" on public.site_content
  for all using (public.is_admin()) with check (public.is_admin());

-- messages: insert público (formulario), resto solo admin
drop policy if exists "messages_insert_public" on public.messages;
create policy "messages_insert_public" on public.messages
  for insert with check (true);

drop policy if exists "messages_admin" on public.messages;
create policy "messages_admin" on public.messages
  for all using (public.is_admin()) with check (public.is_admin());

-- page_views: insert público, lectura solo admin
drop policy if exists "page_views_insert_public" on public.page_views;
create policy "page_views_insert_public" on public.page_views
  for insert with check (true);

drop policy if exists "page_views_select_admin" on public.page_views;
create policy "page_views_select_admin" on public.page_views
  for select using (public.is_admin());

-- site_admins: solo admin (la función is_admin ya es security definer)
drop policy if exists "site_admins_admin" on public.site_admins;
create policy "site_admins_admin" on public.site_admins
  for all using (public.is_admin()) with check (public.is_admin());

-- ------------------------------------------------------------
-- 5) REALTIME — solo site_content (edición en vivo)
-- ------------------------------------------------------------
alter publication supabase_realtime add table public.site_content;

-- ------------------------------------------------------------
-- 6) SEED — contenido actual del portafolio
-- ------------------------------------------------------------
insert into public.site_content (section, payload) values
('hero', $${
  "tagline": "$ whoami",
  "name": "X<span class=\"num\">2</span><span class=\"grad\">YZL</span><br>Full Stack &<br>Web Developer",
  "lead": "Arquitecto digital que convierte ideas en productos web robustos y con estilo. Del diseño de la interfaz al despliegue en producción: frontend con criterio, backend con músculo, cero templates genéricos."
}$$::jsonb),

('about', $${
  "title": "Diseño con alma.<br><span class=\"grad\">Código con precisión.</span>",
  "paragraphs": [
    "Soy <strong>X2YZL</strong>, desarrollador full stack con enfoque en interfaces que se sienten vivas y backends que aguantan tráfico real. No creo en sitios genéricos: cada proyecto tiene su propia identidad visual, su propio criterio.",
    "Mi zona de confort abarca desde <strong>prototipos en Figma</strong> hasta <strong>arquitecturas en la nube</strong>. Me gusta el stack completo - elijo el color, escribo el componente, diseño la API y lo despliego yo mismo.",
    "Filosofía de trabajo: <strong>menos plantillas, más intención</strong>. Performance, accesibilidad y detalle visual no son opcionales, son el estándar."
  ],
  "chips": ["Remote-first","Open Source","UI/UX","DevOps","Inglés / Español"],
  "bars": [
    {"label":"Frontend Engineering","pct":95},
    {"label":"Backend & APIs","pct":90},
    {"label":"UI / UX Design","pct":88},
    {"label":"Cloud & DevOps","pct":82},
    {"label":"Bases de Datos","pct":86}
  ]
}$$::jsonb),

('skills', $$[
  {"name":"Frontend","icon":"<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><rect x=\"2\" y=\"3\" width=\"20\" height=\"14\" rx=\"2\"/><path d=\"M8 21h8m-4-4v4\"/></svg>","chips":["React","Next.js","TypeScript","Tailwind CSS","Vue","Redux / Zustand","Framer Motion","HTML5 / CSS3","Shadcn/ui"]},
  {"name":"Backend","icon":"<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"m16 18 6-6-6-6M8 6l-6 6 6 6\"/></svg>","chips":["Node.js","Express / Fastify","Python","FastAPI","GraphQL","REST","WebSockets","Microservicios","JWT / Auth"]},
  {"name":"Datos & Nube","icon":"<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><ellipse cx=\"12\" cy=\"5\" rx=\"9\" ry=\"3\"/><path d=\"M3 5v14a9 3 0 0 0 18 0V5M3 12a9 3 0 0 0 18 0\"/></svg>","chips":["PostgreSQL","MongoDB","Redis","Prisma","Supabase","Docker","AWS","Vercel","CI/CD"]},
  {"name":"Design","icon":"<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><circle cx=\"13.5\" cy=\"6.5\" r=\".5\"/><circle cx=\"17.5\" cy=\"10.5\" r=\".5\"/><circle cx=\"8.5\" cy=\"7.5\" r=\".5\"/><circle cx=\"6.5\" cy=\"12.5\" r=\".5\"/><path d=\"M12 2C6.5 2 2 6.5 2 12s4.5 10 10 10c.93 0 1.83-.13 2.67-.37A7.5 7.5 0 0 0 22 14.67C22 7.68 17.52 2 12 2z\"/></svg>","chips":["Figma","Design Systems","Motion","Accesibilidad WCAG","Prototipado","Branding"]}
]$$::jsonb),

('projects', $$[
  {"name":"NovaDash","desc":"Panel SaaS para analytics en tiempo real. Dashboards customizables, gráficos vivos y modo oscuro nativo.","tags":["Next.js","TypeScript","Recharts","Tailwind"],"pv":"pv-1","icon":"<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.6\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M3 3v18h18\"/><path d=\"m7 15 4-6 4 3 5-8\"/></svg>"},
  {"name":"PulsePay","desc":"Plataforma fintech de pagos con checkout en un clic, webhooks y panel antifraude.","tags":["React","Node.js","Stripe","PostgreSQL"],"pv":"pv-2","icon":"<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.6\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><rect x=\"2\" y=\"5\" width=\"20\" height=\"14\" rx=\"2\"/><path d=\"M2 10h20\"/><path d=\"M6 15h4\"/></svg>"},
  {"name":"Vela Studio","desc":"Portafolio interactivo para estudio creativo. Animaciones scroll-based y experiencia inmersiva.","tags":["Vue","GSAP","WebGL","SCSS"],"pv":"pv-3","icon":"<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.6\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M12 2v4m0 12v4M2 12h4m12 0h4\"/><circle cx=\"12\" cy=\"12\" r=\"4\"/></svg>"},
  {"name":"Círculo","desc":"Red social para comunidades locales. Feeds, chats en tiempo real y notificaciones push.","tags":["Next.js","Socket.io","MongoDB","Redis"],"pv":"pv-4","icon":"<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.6\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><circle cx=\"12\" cy=\"12\" r=\"9\"/><circle cx=\"12\" cy=\"12\" r=\"4\"/><circle cx=\"12\" cy=\"12\" r=\"1\"/></svg>"},
  {"name":"Kawa Commerce","desc":"E-commerce headless con búsqueda instantánea, recomendaciones y pasarela de pagos.","tags":["React","GraphQL","Elasticsearch","AWS"],"pv":"pv-5","icon":"<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.6\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><circle cx=\"8\" cy=\"21\" r=\"1\"/><circle cx=\"19\" cy=\"21\" r=\"1\"/><path d=\"M2.05 2.05h2l2.66 12.42a2 2 0 0 0 2 1.58h9.78a2 2 0 0 0 1.95-1.57l1.65-7.43H5.12\"/></svg>"},
  {"name":"Flux Admin","desc":"Sistema admin open source: auth, roles, auditoría y generación de CRUDs en segundos.","tags":["TypeScript","Prisma","Tailwind","Supabase"],"pv":"pv-6","icon":"<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.6\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M12 2v4m0 12v4M2 12h4m12 0h4\"/><rect x=\"7\" y=\"7\" width=\"10\" height=\"10\" rx=\"2\"/></svg>"}
]$$::jsonb),

('experience', $$[
  {"when":"2024 - Actualidad","company":"Nexora Labs","role":"Senior Full Stack Developer","desc":"Lidero el desarrollo de plataformas SaaS multi-tenant. Arquitectura, review de código y despliegue continuo.","points":["Rediseñé el core product - +38% de retención","Lancé un sistema de diseño interno usado por 3 equipos","Migración a microservicios: p99 de latencia -62%"]},
  {"when":"2021 - 2024","company":"Studio Ko","role":"Full Stack Developer","desc":"Construí sitios y apps para marcas y startups. Del Figma a producción, siempre full ownership.","points":["30+ proyectos web entregados a tiempo","Desarrollé el stack interno: Next.js + Supabase","Auditorías de performance en clientes legacy"]},
  {"when":"2019 - 2021","company":"Freelance","role":"Web Developer","desc":"Primeros años: sitios corporativos, tiendas y landing pages para clientes en LATAM y EU.","points":["40+ proyectos freelance completados","Especialización en e-commerce y SEO técnico"]}
]$$::jsonb),

('contact', $${
  "email": "x2yzldev@gmail.com",
  "discordUser": "@x2yzl",
  "discordUrl": "https://discord.com/users/924489773521981520",
  "githubUser": "github.com/x2yzl",
  "githubUrl": "https://github.com/x2yzl"
}$$::jsonb)

on conflict (section) do update set payload = excluded.payload;

-- ------------------------------------------------------------
-- 7) ADMIN — usuario de Supabase Auth
--    email: x2yzldev@gmail.com
--    password: <DEFINIDA EN EL DASHBOARD> (Authentication > Users > Add user)
--    NOTA: la contraseña no se versiona. Si este script se ejecuta
--    en un proyecto nuevo, crea el usuario desde el dashboard y
--    registra su email en site_admins (abajo).
-- ------------------------------------------------------------
do $$
declare
  admin_email text := 'x2yzldev@gmail.com';
  admin_pw    text := null; -- sin credenciales en el repo
  admin_id    uuid;
begin
  if not exists (
    select 1 from auth.users
    where email = admin_email and is_sso_user = false and deleted_at is null
  ) then
    raise notice 'Usuario admin % no existe: crearlo en Authentication > Users', admin_email;
  end if;
end $$;

-- Registrar el email admin en site_admins
insert into public.site_admins (email)
values ('x2yzldev@gmail.com')
on conflict (email) do nothing;