import 'package:flutter/material.dart';

/// Something from the internet: on its way, here, or failed with a way to ask
/// again.
class OnlineView<T> extends StatefulWidget {
  const OnlineView({super.key, required this.load, required this.builder});
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T value) builder;

  @override
  State<OnlineView<T>> createState() => _OnlineViewState<T>();
}

class _OnlineViewState<T> extends State<OnlineView<T>> {
  late var _asked = widget.load();

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: _asked,
    builder: (context, answer) {
      if (answer.connectionState != ConnectionState.done) {
        return const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: CircularProgressIndicator(),
          ),
        );
      }
      if (answer.data case final value?) return widget.builder(context, value);
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              const Text('محتاج نت، وما قدرتش أوصل.'),
              FilledButton.tonal(
                onPressed: () => setState(() {
                  _asked = widget.load();
                }),
                child: const Text('جرّب تاني'),
              ),
            ],
          ),
        ),
      );
    },
  );
}
