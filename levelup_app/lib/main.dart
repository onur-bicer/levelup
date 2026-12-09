import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:local_notifier/local_notifier.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'data/store.dart';
import 'services/app_services.dart';
import 'i18n.dart';
import 'theme.dart';
import 'ui/shell.dart';

void _registerLicenses() {
  LicenseRegistry.addLicense(() async* {
    final notice = await rootBundle.loadString('NOTICE');
    final license = await rootBundle.loadString('LICENSE');
    yield LicenseEntryWithLineBreaks(['LevelUp'], '$notice\n\n$license');
  });
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _registerLicenses();
  await initializeDateFormatting('tr');
  await initializeDateFormatting('en');
  await localNotifier.setup(appName: 'LevelUp', shortcutPolicy: ShortcutPolicy.requireCreate);

  final store = await Store.open();
  Intl.defaultLocale = lang;
  await AppServices.init(store);

  runApp(LevelUpApp(store: store));
}

class LevelUpApp extends StatelessWidget {
  const LevelUpApp({super.key, required this.store});
  final Store store;

  @override
  // Dil değişince MaterialApp yeniden kurulur; Shell'in anahtarı dile bağlı olduğundan bütün metinler yenilenir.
  Widget build(BuildContext context) => StoreScope(
        store: store,
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) => MaterialApp(
          title: 'LevelUp',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          locale: Locale(lang),
          supportedLocales: const [Locale('tr'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          // Ayarlarda "Animasyonlar her zaman açık" seçiliyse Windows'un hareket azaltma isteği yok sayılır.
          builder: (context, child) {
            if (!StoreScope.of(context).flag(Keys.motionAlways, def: false)) return child!;
            return MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: false), child: child!);
          },
          home: Shell(key: ValueKey(lang)),
        ),
        ),
      );
}
