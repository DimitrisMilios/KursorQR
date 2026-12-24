import 'dart:typed_data';

import 'file_downloader.dart' as platform_downloader;

/// Injectable abstraction around browser file downloads so ViewModels stay
/// testable without invoking DOM APIs directly.
class FileDownloadService {
  const FileDownloadService();

  void downloadBytes({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
  }) {
    platform_downloader.downloadBytes(
      bytes: bytes,
      fileName: fileName,
      mimeType: mimeType,
    );
  }
}
