import 'package:material_ui/material_ui.dart';

import '../../theme.dart';

/// Henüz taşınmamış ekranlar için geçici sayfa.
class PlaceholderPage extends StatelessWidget {
  const PlaceholderPage({super.key, required this.title});
  final String title;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(40, 36, 40, 36),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: t(44, w: 750, ls: -1.3, h: 1.1)),
          const SizedBox(height: 12),
          Text('Bu ekran bir sonraki adımda yeni tasarıma taşınacak.', style: t(16, color: C.muted)),
        ]),
      );
}
