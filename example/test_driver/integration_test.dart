// The driver half of the device gate. `flutter drive` runs this on the host
// while integration_test/ runs inside the browser:
//
//   flutter drive --driver test_driver/integration_test.dart \
//     --target integration_test/flow_device_test.dart -d chrome
import 'package:integration_test/integration_test_driver.dart';

Future<void> main() => integrationDriver();
