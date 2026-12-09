# SiLoak Mobile Architecture

Flutter skeleton for the SiLoak mobile app. The app mirrors the web modules while keeping
each feature in its own folder.

## Running

```bash
flutter pub get
flutter run
```

## Structure

```text
lib/
├── app/
│   ├── app.dart                 # Root widget, theme, session scope, router
│   ├── navigation/              # App shell, drawer, destination config
│   ├── router/                  # GoRouter setup, route constants, role guard
│   └── theme/                   # Colors, spacing, Material theme
├── core/
│   ├── models/                  # Shared models such as UserRole
│   ├── session/                 # Session controller and inherited scope
│   └── widgets/                 # Shared cards, headers, empty states
└── features/
    ├── auth/
    ├── dashboard/
    ├── waste/
    ├── pickup/
    ├── wallet/
    ├── location/
    ├── history/
    ├── profile/
    └── legal/
```

Every feature uses the same three layers:

```text
features/<feature>/
├── data/          # API clients, repositories, DTO mapping
├── domain/        # Entities, use cases, repository contracts
└── presentation/  # Pages and feature widgets
```

Features are being implemented incrementally. The Waste module now includes domain models,
validation, an authenticated API client, and presentation flows; see
`lib/features/waste/README.md` for its API verification status and local testing notes.
Other feature modules may still be in transition.

## Navigation

Public routes: `/login`, `/terms`, `/privacy`.

Giver shell, bottom tabs:

| Tab | Route | Purpose |
| --- | --- | --- |
| Beranda | `/home` | Dashboard, quick actions, recent activity |
| Setor | `/waste` | Entry point for waste submissions |
| Pickup | `/pickup` | Pickup overview and request entry |
| Dompet | `/wallet` | Balance, withdrawal, donation |
| Profil | `/profile` | Account menu and settings |

Giver detail routes: `/waste/new`, `/waste/:id`, `/waste/:id/edit`, `/pickup/new`,
`/pickup/:id`, `/location`, `/location/:id`, `/history`, `/profile/edit`,
`/wallet/withdraw`, `/wallet/donate`, `/wallet/transactions/:id`.

Collector shell, bottom tabs:

| Tab | Route | Purpose |
| --- | --- | --- |
| Beranda | `/collector` | Pickup queue and new requests |
| Tugas Saya | `/collector/tasks` | Assigned pickups |
| Riwayat | `/collector/history` | Completed and failed jobs |
| Profil | `/collector/profile` | Account menu |

Collector detail routes: `/collector/pickup/:id`, `/collector/profile/edit`.

`AppRouter` redirects by role. A signed-out user can only open public routes. A collector
cannot open giver routes, and a giver cannot open collector routes.

## Design

The theme follows the web design system: Siloak Navy `#142653`, Siloak Blue `#2457D6`,
page background `#F8F9FF`, white cards, 12px card radius, 8px control radius, and Outfit
as the single typeface. Reusable styles live in `lib/app/theme/`.

Shared layout pieces live in `lib/core/widgets/`. Screens should reuse `PageBody`,
`AppCard`, `EmptyState`, and `FeaturePlaceholder` instead of rebuilding the same layout.

## Next steps

1. Add authentication and session restoration in `features/auth/`.
2. Model the entities from the web modules in each feature's `domain/`.
3. Add repositories and API clients in each feature's `data/`.
4. Replace `FeaturePlaceholder` content screen by screen.
5. Add state management at the feature boundary instead of in page widgets.
6. Add the OpenStreetMap view in `features/location/`.
7. Wire push notifications for pickup status updates.
