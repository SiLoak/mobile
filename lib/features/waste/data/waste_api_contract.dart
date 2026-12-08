abstract final class WasteApiContract {
  // Paths are documented relative to kBaseUri. Their deployed prefixes and
  // response schemas have not been verified. Draft request keys currently
  // follow SubmissionDraft.toJson(); confirm them with the backend before use.
  static const wasteTypesPath = '/waste/types/';
  static const submissionsPath = '/waste/submissions/';
  static const submissionHistoryPath = '/waste/submissions/history/';

  // Provisional adapter path: the location feature/reference API contract was
  // not present in this workspace. Consolidate this with its client after merge.
  static const collectionPointsPath = '/location/api/points/';
}
