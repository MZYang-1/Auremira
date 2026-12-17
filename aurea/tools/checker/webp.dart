import 'dart:io';
import 'dart:typed_data';

/// WebP 尺寸解析（R17 用）。
///
/// 只读文件头，不解码像素，因此很快。
class WebpInfo {
  const WebpInfo({required this.width, required this.height});

  final int width;
  final int height;
}

/// 解析 WebP 画布尺寸；非 WebP 或头部异常返回 null。
WebpInfo? readWebpInfo(File file) {
  final Uint8List bytes;
  try {
    final raf = file.openSync();
    final head = raf.readSync(64);
    raf.closeSync();
    bytes = head;
  } catch (_) {
    return null;
  }
  if (bytes.length < 30) return null;
  if (String.fromCharCodes(bytes.sublist(0, 4)) != 'RIFF') return null;
  if (String.fromCharCodes(bytes.sublist(8, 12)) != 'WEBP') return null;

  final chunk = String.fromCharCodes(bytes.sublist(12, 16));
  switch (chunk) {
    case 'VP8 ':
      // 有损：payload 从 20 开始，帧头 3 字节 + 同步码 3 字节，之后是宽高
      final width = (bytes[26] | (bytes[27] << 8)) & 0x3FFF;
      final height = (bytes[28] | (bytes[29] << 8)) & 0x3FFF;
      return WebpInfo(width: width, height: height);

    case 'VP8L':
      // 无损：payload[0] = 0x2F 签名，随后 4 字节位流
      if (bytes[20] != 0x2F) return null;
      final bits =
          bytes[21] | (bytes[22] << 8) | (bytes[23] << 16) | (bytes[24] << 24);
      return WebpInfo(
        width: (bits & 0x3FFF) + 1,
        height: ((bits >> 14) & 0x3FFF) + 1,
      );

    case 'VP8X':
      // 扩展：flags 1 字节 + 保留 3 字节，之后是 24 位宽高（各减 1）
      final width = 1 + (bytes[24] | (bytes[25] << 8) | (bytes[26] << 16));
      final height = 1 + (bytes[27] | (bytes[28] << 8) | (bytes[29] << 16));
      return WebpInfo(width: width, height: height);

    default:
      return null;
  }
}
