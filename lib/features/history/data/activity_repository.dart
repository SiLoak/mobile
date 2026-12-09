import 'package:siloak_mobile/features/history/domain/activity_history.dart';
import 'package:siloak_mobile/features/pickup/data/pickup_api_client.dart';
import 'package:siloak_mobile/features/waste/data/waste_api_client.dart';

class ActivityRepository {
  ActivityRepository({
    WasteApiClient? wasteApiClient,
    PickupApiClient? pickupApiClient,
  }) : _ownsWaste = wasteApiClient == null,
       _ownsPickup = pickupApiClient == null,
       _waste = wasteApiClient ?? WasteApiClient(),
       _pickup = pickupApiClient ?? PickupApiClient();

  final WasteApiClient _waste;
  final PickupApiClient _pickup;
  final bool _ownsWaste;
  final bool _ownsPickup;

  Future<ActivityHistory> load() async {
    final page = await _waste.getSubmissions();
    final pickups = await _pickup.getGiverPickups();
    return buildActivityHistory(
      submissions: page.results,
      pickups: pickups,
    );
  }

  void close() {
    if (_ownsWaste) _waste.close();
    if (_ownsPickup) _pickup.close();
  }
}
