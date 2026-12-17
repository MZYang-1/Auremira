import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/providers.dart';
import 'data/db/database_factory.dart';
import 'data/repositories/sqlite_ritual_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final database = await openAppDatabase();

  runApp(
    ProviderScope(
      overrides: [
        ritualRepositoryProvider.overrideWithValue(
          SqliteRitualRepository(database),
        ),
      ],
      child: const AureaApp(),
    ),
  );
}
