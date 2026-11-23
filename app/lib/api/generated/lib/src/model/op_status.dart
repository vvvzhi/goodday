//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:json_annotation/json_annotation.dart';


enum OpStatus {
      @JsonValue(r'applied')
      applied(r'applied'),
      @JsonValue(r'duplicate')
      duplicate(r'duplicate'),
      @JsonValue(r'conflict')
      conflict(r'conflict'),
      @JsonValue(r'rejected')
      rejected(r'rejected');

  const OpStatus(this.value);

  final String value;

  @override
  String toString() => value;
}
