abstract final class AppRoutes {
  static const login = '/login';
  static const terms = '/terms';
  static const privacy = '/privacy';

  static const home = '/home';
  static const waste = '/waste';
  static const pickup = '/pickup';
  static const wallet = '/wallet';
  static const profile = '/profile';
  static const location = '/location';
  static const history = '/history';

  static const wasteNew = '/waste/new';
  static const wasteHistory = '/waste/history';
  static const profileEdit = '/profile/edit';
  static const walletWithdraw = '/wallet/withdraw';
  static const walletDonate = '/wallet/donate';
  static const pickupNew = '/pickup/new';

  static const collector = '/collector';
  static const collectorTasks = '/collector/tasks';
  static const collectorHistory = '/collector/history';
  static const collectorProfile = '/collector/profile';
  static const collectorProfileEdit = '/collector/profile/edit';

  static String pickupDetail(String pickupId) => '/pickup/$pickupId';
  static String collectorPickupDetail(String pickupId) => '/collector/pickup/$pickupId';
}
