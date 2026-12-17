/// FNV-1a 64 位哈希。
///
/// 用于把「生日 + 日期」这类字符串确定性地映射成整数种子。
///
/// ⚠️ 只在原生（iOS/Android）运行：Web 上 Dart int 是 double，
/// 64 位乘法会丢精度。本产品 P0 只有原生端。
int fnv1a64(String input) {
  const int offsetBasis = 0xcbf29ce484222325;
  const int prime = 0x100000001b3;
  const int mask = 0xFFFFFFFFFFFFFFFF;

  var hash = offsetBasis;
  for (final unit in input.codeUnits) {
    hash ^= unit;
    hash = (hash * prime) & mask;
  }
  return hash;
}
