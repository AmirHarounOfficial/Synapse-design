# SchooKeep Jordan — Flutter app

One app for the three roles. After sign-in the router keeps each user inside their own area:

| Role | Area | Home |
|---|---|---|
| Nurse | `/nurse/...` (health, gate, and `/nurse/school/...` for running the school) | `/nurse/dashboard` |
| Parent | `/parent/app/...`; joining by invitation code at `/parent/onboarding/code` | `/parent/app/home` |
| Bus driver | `/bus/...` | `/bus/route` |

## Run

Start the API first ([../backend/README.md](../backend/README.md)), then:

```bash
flutter pub get
flutter run                                   # talks to http://127.0.0.1:8000/api
flutter run --dart-define=API_BASE_URL=https://<jordan-server>/api   # any other server
flutter analyze && flutter test
```

Release builds must pass `API_BASE_URL`; the default is a local development server, never the Saudi
production API. Demo accounts are listed in the backend README.

## Layout

- `lib/core/auth/session.dart` — the signed-in user; `lib/core/router/app_router.dart` — role guard.
- `lib/core/constants/jo_tokens.dart` — Jordan values (911, +962, governorates, authorities).
- `lib/core/utils/validators.dart` — Jordanian phone and national number checks.
- `lib/data/models`, `lib/data/repositories` — one repository per API area, registered in
  `lib/core/di/service_locator.dart`. No mock data: screens show loading, empty and error states.
- `lib/features/<role>/` — `<role>_routes.dart`, tabs, `view/`, `cubit/`.

Texts are written inline in English and Arabic: `context.tr(en: '…', ar: '…')`.
The AI assistant goes through the server (`POST /api/chatbot/ask`); the app holds no AI key.
