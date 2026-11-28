import 'package:flutter/widgets.dart';
import 'package:siloak_mobile/core/session/session_controller.dart';
import 'package:siloak_mobile/features/auth/data/auth_api_client.dart';

class SessionScope extends InheritedNotifier<SessionController> {
  const SessionScope({
    super.key,
    required SessionController controller,
    required this.authClient,
    required super.child,
  }) : super(notifier: controller);

  final AuthApiClient authClient;

  static SessionController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<SessionScope>();
    assert(scope != null, 'SessionScope is missing above this widget.');
    return scope!.notifier!;
  }

  static AuthApiClient authOf(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<SessionScope>();
    assert(scope != null, 'SessionScope is missing above this widget.');
    return scope!.authClient;
  }
}
