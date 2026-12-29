import 'package:flutter/material.dart';

/// Opens a sheet that saves something. It looks and closes like any other, but while its save is on
/// its way it stays: Flutter lets a pull on the handle close a sheet whatever its [PopScope] says.
Future<T?> showSavingSheet<T>(BuildContext context, WidgetBuilder sheet) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      // Below the status bar or the notch when it grows tall (keyboard, big letters).
      useSafeArea: true,
      showDragHandle: false,
      builder: (context) => SavingSheet(child: sheet(context)),
    );

/// The sheet with its own handle, so that one place decides whether it may be pulled down.
class SavingSheet extends StatefulWidget {
  final Widget child;

  const SavingSheet({super.key, required this.child});

  /// Keeps the sheet around [context] where it is while [saving]; nothing happens outside one.
  static void hold(BuildContext context, bool saving) =>
      context.findAncestorStateOfType<_SavingSheetState>()?._hold(saving);

  @override
  State<SavingSheet> createState() => _SavingSheetState();
}

class _SavingSheetState extends State<SavingSheet> {
  bool _held = false;

  void _hold(bool saving) => setState(() => _held = saving);

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        // Taken here, a pull never reaches the sheet that would close on it.
        onVerticalDragStart: _held ? (_) {} : null,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Handle(),
          Flexible(child: widget.child),
        ]),
      );
}

class _Handle extends StatelessWidget {
  const _Handle();

  @override
  Widget build(BuildContext context) => Semantics(
        label: MaterialLocalizations.of(context).modalBarrierDismissLabel,
        container: true,
        button: true,
        onTap: () => Navigator.of(context).maybePop(),
        child: SizedBox(
          height: kMinInteractiveDimension,
          child: Center(
            child: Container(
              width: 32,
              height: 4,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      );
}
