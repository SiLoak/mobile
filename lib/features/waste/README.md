# Waste module

The feature is split into `domain/`, `data/`, and `presentation/`. Its routes are
`/waste`, `/waste/new`, `/waste/history`, `/waste/:submissionId`, and
`/waste/:submissionId/edit`. `WasteApiClient` uses the shared `AuthSessionStore`
and sends the session token as a Bearer token.

## Backend contract status

The deployed site was reachable during the Phase 7 audit, but its Waste JSON API
contract could not be verified. Anonymous GET requests to `/waste/types/`,
`/api/waste/types/`, `/waste/submissions/history/`, and
`/waste/submissions/1/` returned 404. `/waste/submissions/` redirected to an
HTML sign-in page, not a JSON response. No authenticated Waste requests or
mutating requests were made. These results do not prove how the endpoints
behave for an authenticated session.

Waste paths and JSON field mappings in `data/waste_api_contract.dart`,
`data/waste_api_client.dart`, and the domain `fromJson`/`toJson` methods remain
provisional. In particular, verify the API prefix, pagination envelope, create
and update payload keys, status values, and optional weighing/incentive fields
with the backend before treating live Waste integration as confirmed. History
pagination currently follows a numeric `page` query parameter in the response's
`next` URL.

The collection-point GET path `/location/api/points/` was verified on the
deployed service. It returned a paginated JSON envelope with `count`, `next`,
`previous`, and `results`; point records included `id`, `name`, `address`,
`latitude`, `longitude`, and `operating_hours`. The mobile adapter maps those
fields. This verifies the read path and observed response shape only.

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
