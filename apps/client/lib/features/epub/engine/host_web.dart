import '../data/range_source.dart';

import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

class FoliateHost extends StatefulWidget {
  const FoliateHost(
    this.html,
    this.bytes,
    this.location,
    this.event, {
    this.source,
    super.key,
  });
  final RangeSource? source;
  final String html;
  final Uint8List bytes;
  final String? location;
  final ValueChanged<String> event;
  @override
  State<FoliateHost> createState() => _Host();
}

class _Host extends State<FoliateHost> {
  web.HTMLIFrameElement? frame;
  late final listener = ((web.MessageEvent e) {
    if (e.origin == web.window.location.origin &&
        frame?.contentWindow != null &&
        e.source == frame!.contentWindow &&
        e.data.isA<JSString>()) {
      widget.event((e.data as JSString).toDart);
    }
  }).toJS;
  @override
  void initState() {
    super.initState();
    web.window.addEventListener('message', listener);
  }

  @override
  void dispose() {
    web.window.removeEventListener('message', listener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => HtmlElementView.fromTagName(
    tagName: 'iframe',
    onElementCreated: (element) {
      final iframe = element as web.HTMLIFrameElement;
      frame = iframe;
      iframe.setAttribute('sandbox', 'allow-scripts allow-same-origin');
      iframe.style.border = '0';
      iframe.onload = ((web.Event e) {
        if (mounted) {
          iframe.contentWindow?.postMessage(
            ({'bytes': widget.bytes.toJS, 'cfi': widget.location}).jsify(),
            web.window.location.origin.toJS,
          );
        }
      }).toJS;
      iframe.srcdoc = widget.html.toJS;
    },
  );
}
