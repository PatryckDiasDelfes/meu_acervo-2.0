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
    super.key,
  });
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
        const chunk = 128 * 1024;
        for (int i = 0; i < bytes.length; i += chunk) {
          if (!context.mounted) return;
          final part = Uint8List.sublistView(
            bytes,
            i,
            (i + chunk).clamp(0, bytes.length),
          );
          await controller.evaluateJavascript(
            source: "window.part('${base64Encode(part)}')",
          );
        }
        if (context.mounted) {
          await controller.evaluateJavascript(
            source: 'void window.start(${jsonEncode(location)})',
          );
        }
      } catch (_) {
        event('{"error":true}');
      }
    },
  );
}
