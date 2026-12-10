import 'dart:io';
import 'package:image_picker/image_picker.dart';

Future<File?> pickPlatePhoto(ImageSource source) async {
  final image = await ImagePicker().pickImage(
      source: source,
      maxHeight: 900,
      maxWidth: 900,
      imageQuality: 85,
      requestFullMetadata: false);
  return image == null ? null : File(image.path);
}
