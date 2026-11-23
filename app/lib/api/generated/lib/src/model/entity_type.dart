//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:json_annotation/json_annotation.dart';


enum EntityType {
      @JsonValue(r'calendar')
      calendar(r'calendar'),
      @JsonValue(r'event')
      event(r'event'),
      @JsonValue(r'event_override')
      eventOverride(r'event_override'),
      @JsonValue(r'tag')
      tag(r'tag');

  const EntityType(this.value);

  final String value;

  @override
  String toString() => value;
}
