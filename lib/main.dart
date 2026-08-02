import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://bhmyhwoivxuirnacxafe.supabase.co',
    publishableKey: 'sb_publishable_KeXNcZmaVEvO6KEnIh3nbg_DAjYNBBa',
  );

  runApp(const LoungeOsApp());
}
