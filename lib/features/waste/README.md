# Waste module

The feature is split into `domain/`, `data/`, and `presentation/`. Its routes are
`/waste`, `/waste/new`, `/waste/history`, `/waste/:submissionId`, and
`/waste/:submissionId/edit`. `WasteApiClient` uses the shared `AuthSessionStore`
and sends the session token as a Bearer token.

## Backend contract status

The contract is implemented and verified against the web backend:

- `WasteApiClient` sends the session token as a Bearer token to
  `/api/v1/waste/types/`, `/api/v1/waste/submissions/`,
  `/api/v1/waste/submissions/{id}/`, and
  `/api/v1/waste/submissions/history/`.
- Field names follow the Django models: `rate_per_kg`,
  `incentive_allocation`, `estimated_weight`, `actual_weight`,
  `estimated_reward`, `actual_reward`, and per-item
  `estimated_subtotal` / `actual_subtotal`. The parsers keep tolerant
  fallbacks for the older provisional names.
- Submissions are returned as a bare JSON list; list endpoints accept an
  optional `page` query parameter.
- Collection points are read from `/location/api/points/` and support
  pagination through the `page` query parameter in the `next` URL.

## Local configuration and tests

`SILOAK_BASE_URL` defaults to `http://10.0.2.2:8000` for an Android emulator
connecting to a backend on the host. Override it with
`--dart-define=SILOAK_BASE_URL=<backend-origin>` only when that backend origin
and its API routes are available. UI tests use mocked responses as test
fixtures; the app has no production catalog or submission fallback.

Run the Waste tests with:

```powershell
flutter test test/waste_domain_test.dart test/waste_api_client_test.dart test/waste_submission_widgets_test.dart test/waste_submission_detail_widgets_test.dart test/waste_edit_submission_widgets_test.dart test/waste_history_widgets_test.dart
```
