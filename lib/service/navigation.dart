import 'package:flutter/material.dart';

/// Dipakai ApiService untuk mengarahkan ke halaman login
/// saat token kedaluwarsa (tanpa perlu BuildContext).
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
