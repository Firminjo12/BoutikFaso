import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:boutik_faso/modules/shared/bindings/app_data_binding.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('les bindings partagés ne se récursent pas', () {
    FlutterSecureStorage.setMockInitialValues({});
    Get.testMode = true;
    Get.reset();

    // Une récursion entre AppDataBinding et une sous-classe provoquerait un
    // StackOverflow ici, avant même l’affichage du moindre écran.
    expect(() => AppDataBinding().dependencies(), returnsNormally);
    expect(() => AppDataBinding().dependencies(), returnsNormally);
  });
}
