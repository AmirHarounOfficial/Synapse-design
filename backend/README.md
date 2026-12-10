# SchooKeep Jordan — API (Laravel 12)

REST API for the Jordan version of SchooKeep. Three roles only: **nurse**, **parent** and **bus driver**.
Token auth with Laravel Sanctum, role guard (`role:` middleware) plus per-record scoping, SQLite for
local development. Why the roles are split this way: [../Jordan_Version_Role_Design.md](../Jordan_Version_Role_Design.md).

This is a separate copy of the Saudi version. The Saudi version keeps its twelve roles and is not
changed by this code.

## Run with Docker

Requires Docker Desktop running.

```bash
cd backend
docker compose up --build        # API → http://localhost:8000  (MySQL on host port 3307)
```

The `app` container waits for MySQL, runs migrations and seeders, then serves the API on :8000.

## Run locally (without Docker)

```bash
cd backend
composer install                 # if vendor/ is missing
cp .env.example .env && php artisan key:generate   # first time only
php artisan migrate:fresh --seed # schema + Jordan demo data (SQLite by default)
php artisan serve                # http://127.0.0.1:8000
php artisan test                 # feature tests (in-memory SQLite)
```

Time zone: `APP_TIMEZONE` (default `Asia/Amman`). The AI assistant needs `OPENROUTER_API_KEY` in
`.env`; the key lives only on the server, never in the app.

## Demo data

School **Amman Model School** (`JO-AMN-001`). Password for every account: **`password`**.

| Role | Email | Notes |
|---|---|---|
| Nurse | `nurse@schookeep.jo` | runs the school in the app |
| Nurse | `nurse2@schookeep.jo` | second nurse |
| Parent | `parent@schookeep.jo` | Omar; children Yousef and Lina |
| Parent | `parent2@schookeep.jo` | Sara; child Kareem |
| Bus driver | `bus@schookeep.jo` | Khaled, route JO-12 |
| Bus driver | `bus2@schookeep.jo` | Ahmad, route JO-17 |

Parent invitation code for a new parent: `MAYA2026`. Demo QR tokens start with `SKJ-DEMO-`.

## Who may do what

The server enforces every rule below; the app's screens follow it.

- **Nurse** sees the whole school. Health (medications, doses, clinic visits, emergency consents,
  documents, allergies, activity restrictions, early dismissals), the school gate (QR scan, manual
  release, deny), and running the school: students (import, promotion), parent accounts and
  invitation codes, staff accounts (nurses and drivers), bus routes and riders, messages, parents'
  questions, concern reports, advisories, analytics, audit log, equipment, school details.
- **Parent** sees only their own children (`student_guardian`). Approves medications and attaches
  the prescription, pauses or resumes a school dose, reports doses given at home, answers emergency
  consents, acknowledges activity restrictions and early dismissals, manages authorised pickup
  persons and their QR codes, uploads documents, writes to the nurses, reports concerns.
- **Bus driver** sees only the riders of their own routes (`bus_route_student`), without health
  details. Starts and finishes a route, records boarding, hands children over at the stop by QR
  code, records no-shows, acknowledges early dismissals, writes to the nurses, reports concerns.

A record outside the caller's scope returns **404**. A wrong role returns **403**. An inactive account
returns 403. There is no admin role that passes every check.

### Medication hand-off

1. The nurse or the parent adds a medication → status `pending`.
2. The **parent** approves it and attaches the doctor's prescription (`POST medications/{id}/authorize`).
3. The **nurse** checks the prescription and approves (`POST medications/{id}/approve`). Only now can
   doses be logged. Changing the treatment later sends it back to step 2.
4. Either side can pause (`suspend`, with a reason). A pause made by the parent can be lifted only
   by a parent.

### Pickup hand-off

Authorised persons get a QR token (`SKJ-…`) visible only to the parent. The nurse scans it at the
gate; the driver scans it at the bus stop (`POST pickups/scan` with `bus_route_id`, `stop_name`).
Release records the hand-over (and the deboarding on the bus). Parents are notified.

## Auth and accounts

```
POST  /api/auth/login                  {email, password}         -> {token, user}
GET   /api/auth/me                                               -> {user (+ children for parents)}
PATCH /api/auth/me                     {name, phone, locale}
POST  /api/auth/password               {current_password, password, password_confirmation}
POST  /api/auth/logout
POST  /api/auth/invitations/verify     {code}                     (public, throttled)
POST  /api/auth/invitations/accept     {code, name, email, password, phone?, locale?}  (public, throttled)
```

The nurse creates staff accounts (`POST staff`, returns a one-time `temporary_password`), resets
staff and parent passwords (`staff/{id}/reset-password`, `parents/{id}/reset-password`) and gives
parents invitation codes (`POST parent-invitations`, 8 characters, valid 14 days).

All routes and the role of each group: [`routes/clusters/jordan.php`](routes/clusters/jordan.php)
(`php artisan route:list --path=api`).

## Structure

- `app/Enums/Role.php` — the three roles. `app/Http/Middleware/EnsureUserRole.php` — `role:` guard.
- `app/Support/Access.php` — what each role may see. `app/Support/Notify.php` — in-app
  notifications in each user's language. `app/Support/Audit.php` — audit log entries.
- `app/Models/*`, `app/Http/Controllers/Api/*`, `app/Http/Resources/*` — one per entity.
- `database/migrations/` — schema; `2026_12_10_000001_jordan_three_role_workflows.php` adds the
  Jordan hand-offs. `database/seeders/DatabaseSeeder.php` — Jordan demo data.
- `tests/Feature/JordanRolesTest.php` — the role and scoping rules above.

## Still to check before launch

Names of Jordanian laws, regulators and services used in texts (Personal Data Protection Law No. 24
of 2023, Ministry of Health, Jordan Nursing Council, JFDA, Jordan Meteorological Department) are the
best current understanding and should be confirmed by someone who knows the Jordanian rules.
