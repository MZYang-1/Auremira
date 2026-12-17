import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'app_database.dart';

/// 打开应用数据库。
///
/// 位置：**应用文档目录**（`Documents/`），可被 iCloud / Finder 备份。
/// 绝不能放 Caches，否则换机会丢光抽牌记录与权益缓存。
Future<AppDatabase> openAppDatabase() async {
  final dir = await getApplicationDocumentsDirectory();
  return AppDatabase.open(p.join(dir.path, 'aurea.sqlite'));
}
