import 'local_image_picker.dart' as platform_picker;

export 'local_image_picker.dart' show PickedLocalImage;

/// Injectable abstraction around the browser local image picker so ViewModels
/// stay testable without invoking DOM APIs directly.
class LocalImagePickerService {
  const LocalImagePickerService();

  Future<platform_picker.PickedLocalImage?> pickLocalLogoImage({
    required int maxBytes,
  }) {
    return platform_picker.pickLocalLogoImage(maxBytes: maxBytes);
  }
}
