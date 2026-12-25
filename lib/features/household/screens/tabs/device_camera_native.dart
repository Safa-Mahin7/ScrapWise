import 'package:image_picker/image_picker.dart';

Future<XFile?> captureDevicePhoto() => ImagePicker().pickImage(
      source: ImageSource.camera,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 90,
    );
