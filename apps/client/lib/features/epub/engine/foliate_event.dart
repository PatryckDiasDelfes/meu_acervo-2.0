import 'dart:convert';

import 'foliate_position.dart';

sealed class FoliateEvent {
  const FoliateEvent();

  static FoliateEvent? parse(String raw) {
    if (raw.length > 8192) return null;
    try {
      final data = jsonDecode(raw);
      if (data is! Map<String, dynamic> || data.isEmpty) return null;
      if (data.length == 2) {
        if (data['lookup'] case final String text
            when data['translate'] is bool &&
                text.length <= 1500 &&
                text.trim().isNotEmpty) {
          return LookupEvent(text, data['translate'] as bool);
        }
        final location = parsePosition(data);
        return location == null ? null : PositionEvent(location);
      }
      if (data case {'chapter': final String chapter} when data.length == 3) {
        final location = parsePosition(data);
        if (location != null && chapter.length <= 250) {
          return PositionEvent(location, chapter: chapter);
        }
      }
      if (data.length != 1) return null;
      final key = data.keys.single;
      final value = data[key];
      if (value == true) {
        for (final action in ReaderAction.values) {
          if (action.name == key) return ActionEvent(action);
        }
      }
      switch (key) {
        case 'brightness':
          if (value is num && value >= .05 && value <= 1) {
            return BrightnessEvent(value.toDouble());
          }
        case 'visible':
          if (value
              case {'section': int section, 'start': int start, 'end': int end}
              when section >= 0 &&
                  start >= 0 &&
                  end > start &&
                  end <= 0x7fffffff) {
            return VisibilityEvent((section: section, start: start, end: end));
          }
          // Invalid visibility must also disarm the previous dwell timer.
          return const VisibilityEvent(null);
        case 'speak':
          if (value is String && value.isNotEmpty && value.length <= 3500) {
            return SpeechEvent(value);
          }
        case 'bookmark':
        case 'remove':
          if (_cfi(value)) return EditEvent(data);
        case 'prefs':
          if (value is Map && value['size'] is int && value['dark'] is bool) {
            return EditEvent(data);
          }
        case 'mark':
          if (value is Map &&
              _cfi(value['value']) &&
              value['note'] is String &&
              value['text'] is String &&
              value['index'] is int) {
            return EditEvent(data);
          }
      }
    } on FormatException {
      return null;
    }
    return null;
  }

  static bool _cfi(Object? v) =>
      v is String &&
      v.length <= 4096 &&
      v.startsWith('epubcfi(') &&
      v.endsWith(')');
}

enum ReaderAction { ready, error, exit, stop, meter, export }

final class ActionEvent extends FoliateEvent {
  const ActionEvent(this.action);
  final ReaderAction action;
}

final class PositionEvent extends FoliateEvent {
  const PositionEvent(this.location, {this.chapter});
  final ReaderPosition location;
  final String? chapter;
}

final class VisibilityEvent extends FoliateEvent {
  const VisibilityEvent(this.span);
  final ({int section, int start, int end})? span;
}

final class BrightnessEvent extends FoliateEvent {
  const BrightnessEvent(this.value);
  final double value;
}

final class SpeechEvent extends FoliateEvent {
  const SpeechEvent(this.text);
  final String text;
}

final class LookupEvent extends FoliateEvent {
  const LookupEvent(this.text, this.translate);
  final String text;
  final bool translate;
}

final class EditEvent extends FoliateEvent {
  const EditEvent(this.data);
  final Map<String, dynamic> data;
}
