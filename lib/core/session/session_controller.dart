import 'package:flutter/foundation.dart';
import 'package:siloak_mobile/core/models/user_role.dart';

class SessionController extends ChangeNotifier {
  UserRole? _role;

  UserRole? get role => _role;

  bool get isSignedIn => _role != null;

  void signIn(UserRole role) {
    _role = role;
    notifyListeners();
  }

  void signOut() {
    _role = null;
    notifyListeners();
  }
}
