abstract final class WasteApiContract {
  // Paths are documented relative to kBaseUri. Their deployed prefixes and
  // response schemas (including optional total incentive/weight fields) have
  // not been verified. Draft keys follow SubmissionDraft.toJson(); confirm
  // mappings with the backend before use.
  static const wasteTypesPath = '/waste/types/';
  static const submissionsPath = '/waste/submissions/';
  static const submissionHistoryPath = '/waste/submissions/history/';

  // GET response verified on the deployed service as a paginated
  // count/next/previous/results envelope with id, name, address, coordinates,
  // and operating_hours on each point.
  static const collectionPointsPath = '/location/api/points/';
}
