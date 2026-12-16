import '../data/range_source.dart';

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter/widgets.dart';

class FoliateHost extends StatelessWidget {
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
  Widget build(BuildContext context) => InAppWebView(
    initialData: InAppWebViewInitialData(
      data: html,
      baseUrl: WebUri('https://reader.invalid/'),
    ),
    initialSettings: InAppWebViewSettings(
      allowFileAccess: false,
      allowContentAccess: false,
      blockNetworkLoads: true,
      javaScriptHandlersForMainFrameOnly: true,
    ),
    onWebViewCreated: (controller) {
      controller.addJavaScriptHandler(
        handlerName: 'range',
        callback: (JavaScriptHandlerFunctionData data) async {
          if (data.args case [int offset, int length]) {
            if (offset >= 0 &&
                length > 0 &&
                length <= 128 * 1024 &&
                offset + length <= (source?.size ?? bytes.length)) {
              return base64Encode(
                source != null
                    ? await source!.read(offset, length)
                    : Uint8List.sublistView(bytes, offset, offset + length),
              );
            }
          }
          return null;
        },
      );
      controller.addJavaScriptHandler(
        handlerName: 'reading',
        callback: (JavaScriptHandlerFunctionData data) {
          if (data.args.length == 1 && data.args.first is String) {
            event(data.args.first as String);
          }
        },
      );
    },
    onLoadStop: (controller, url) async {
      try {
        if (context.mounted) {
          await controller.evaluateJavascript(
            source:
                'void window.start(${jsonEncode(location)},${(source?.size ?? bytes.length)})',
          );
        }
      } catch (_) {
        event('{"error":true}');
      }
    },
  );
}
