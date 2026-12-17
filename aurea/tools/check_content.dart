// 内容校验 CLI（前端详细设计 §8.4.2）。
//
// 用法：
//   dart run tools/check_content.dart                # 全量
//   dart run tools/check_content.dart --only=R10     # 单规则调试
//   dart run tools/check_content.dart --format=json  # 机器可读，供 CI 注释
//   dart run tools/check_content.dart --strict       # 警告也阻断（发版 tag 用）
//   dart run tools/check_content.dart --skip-assets  # 跳过牌面资源检查（开发期）
//
// 退出码：
//   0 通过（可含警告）  1 存在阻断级失败  2 仅存在警告  3 校验器自身出错
import 'dart:convert';
import 'dart:io';

import 'checker/content_checker.dart';

const String _usage = '''
check_content — Aurea 内容资产校验

  --only=Rxx      只输出某条规则的发现
  --format=json   输出 JSON
  --strict        警告也视为失败（退出码 1）
  --skip-assets   跳过牌面资源检查（开发期，牌面尚未生成时使用）
  --root=<path>   项目根目录，默认当前目录
''';

void main(List<String> args) {
  var strict = false;
  var skipAssets = false;
  var asJson = false;
  String? only;
  var root = '.';

  for (final arg in args) {
    if (arg == '--strict') {
      strict = true;
    } else if (arg == '--skip-assets') {
      skipAssets = true;
    } else if (arg == '--format=json') {
      asJson = true;
    } else if (arg.startsWith('--only=')) {
      only = arg.substring('--only='.length).toUpperCase();
    } else if (arg.startsWith('--root=')) {
      root = arg.substring('--root='.length);
    } else if (arg == '--help' || arg == '-h') {
      stdout.write(_usage);
      exit(0);
    } else {
      stderr.writeln('未知参数：$arg\n');
      stderr.write(_usage);
      exit(3);
    }
  }

  final ContentChecker checker;
  try {
    checker = ContentChecker(root: Directory(root));
  } catch (e) {
    stderr.writeln('校验器初始化失败：$e');
    exit(3);
  }

  final CheckReport report;
  try {
    report = checker.run(skipAssets: skipAssets, only: only);
  } catch (e, stack) {
    stderr.writeln('校验器运行出错：$e\n$stack');
    exit(3);
  }

  if (asJson) {
    stdout.writeln(
      const JsonEncoder.withIndent('  ').convert(report.toJson()),
    );
  } else {
    stdout.write(report.format());
  }

  exit(report.exitCode(strict: strict));
}
