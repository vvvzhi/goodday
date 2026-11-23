//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:json_annotation/json_annotation.dart';


enum EventStatus {
      @JsonValue(r'confirmed')
      confirmed(r'confirmed'),
      @JsonValue(r'tentative')
      tentative(r'tentative'),
      @JsonValue(r'cancelled')
      cancelled(r'cancelled');

  const EventStatus(this.value);

  final String value;

  @override
  String toString() => value;
}
