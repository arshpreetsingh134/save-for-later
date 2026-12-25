import 'package:material_ui/material_ui.dart';

import 'models.dart';
import 'motion.dart';
import 'screens/card_screen.dart';
import 'screens/waiting_screen.dart';

/// Open a card. With [from] (the context of the row or card that was
/// tapped) the page grows out of that thing and shrinks back into it.
Future<void> openCard(
  BuildContext context, {
  Item? item,
  String? itemId,
  bool fromToday = false,
  String origin = 'library',
  BuildContext? from,
  double radius = 0,
}) {
  Widget page(BuildContext _) =>
      item != null && !item.isReady && item.card == null
          ? WaitingScreen(item: item)
          : CardScreen(
              item: item, itemId: itemId, fromToday: fromToday, origin: origin);
  final nav = Navigator.of(context);
  return nav.push(from == null
      ? MaterialPageRoute<void>(builder: page)
      : ExpandRoute<void>(builder: page, source: from, radius: radius));
}
