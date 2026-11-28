import 'package:flutter/foundation.dart';
import 'package:siloak_mobile/core/models/user_role.dart';
import 'package:siloak_mobile/features/auth/domain/session_user.dart';

class SessionController extends ChangeNotifier {
  SessionUser? _user;

  SessionUser? get user => _user;

  UserRole? get role => _user?.role;

  bool get isSignedIn => _user != null;

  void signIn(SessionUser user) {
    _user = user;
    notifyListeners();
  }

  void signOut() {
    _user = null;
    notifyListeners();
  }
}
