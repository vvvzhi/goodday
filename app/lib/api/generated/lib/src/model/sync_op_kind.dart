//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:json_annotation/json_annotation.dart';


enum SyncOpKind {
      @JsonValue(r'upsert')
      upsert(r'upsert'),
      @JsonValue(r'delete')
      delete(r'delete');

  const SyncOpKind(this.value);

  final String value;

  @override
  String toString() => value;
}
