# TripFlow

Travel booking platform for a single travel company. Flutter traveler app (Android, iOS, Web), separate Flutter Web admin panel, Supabase backend.

```
TripFlow/
├── lib/ test/ assets/        traveler app (root Flutter project, pubspec.yaml)
├── android/ ios/ web/        platform folders: generate with `flutter create` (see docs/PLATFORM_SCAFFOLDING.md)
├── admin_web/                independent Flutter Web admin app
├── packages/tripflow_core/   shared models, repositories, providers
├── supabase/                 migrations, RLS, Edge Functions, seed, tests, config.toml
├── docs/                     setup, status, reorganization report
└── .github/workflows/        ci.yml, deploy.yml
```

Quick start: see `docs/SETUP.md`. Platform scaffolding must be generated first: `docs/PLATFORM_SCAFFOLDING.md`.
Build state and what was/was not tested: `docs/REORGANIZATION_REPORT.md` and `docs/STATUS.md`.
