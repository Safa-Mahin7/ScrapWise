import 'dart:convert';
import 'dart:js_interop';
import 'package:image_picker/image_picker.dart';

@JS('scrapwiseCapturePhoto')
external JSPromise<JSString?> _capturePhoto();

Future<XFile?> captureDevicePhoto() async {
  final encoded = (await _capturePhoto().toDart)?.toDart;
  if (encoded == null) return null;
  return XFile.fromData(base64Decode(encoded),
      mimeType: 'image/jpeg', name: 'device-camera.jpg');
}
