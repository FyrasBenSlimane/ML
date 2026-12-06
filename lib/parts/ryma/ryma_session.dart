import 'package:flutter/material.dart';

import 'package:neuroscan/session.dart' as fulla;

/// RYMA'S PART — how Ryma's part leaves. Inside Fulla: the team's own session switch (back to the login screen).
/// In the sandbox preview (main_ryma.dart sets [sandbox]): back to the landing.
class RymaHost {
  RymaHost._();

  static bool sandbox = false;

  static void logout(BuildContext context) =>
      sandbox ? Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst) : fulla.switchSession(context);
}
