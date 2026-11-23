/// 解析服务端 JSON 的容错小工具。
///
/// 服务端（见 `backend/src/schemas.ts`）使用严格 schema，但客户端仍要防御：
/// 旧版本服务端缺少可选字段、或者字段类型被网关改写时，应给出可定位的错误，
/// 而不是把错误埋在某个随机的 `as` 转换里。
library;

Object? _read(
  Map<String, Object?> json,
  String field, {
  bool optional = false,
}) {
  final Object? value = json[field];
  if (value == null && !optional) {
    throw FormatException('missing required field "$field"');
  }
  return value;
}

String readString(Map<String, Object?> json, String field) {
  final Object? value = _read(json, field);
  if (value is! String) {
    throw FormatException(
      'field "$field" must be a string, got ${value.runtimeType}',
    );
  }
  return value;
}

String? readStringOrNull(Map<String, Object?> json, String field) {
  final Object? value = _read(json, field, optional: true);
  if (value == null) return null;
  if (value is! String) {
    throw FormatException('field "$field" must be a string or null');
  }
  return value;
}

int readInt(Map<String, Object?> json, String field) {
  final Object? value = _read(json, field);
  if (value is int) return value;
  if (value is num) return value.toInt();
  throw FormatException(
    'field "$field" must be an integer, got ${value.runtimeType}',
  );
}

int? readIntOrNull(Map<String, Object?> json, String field) {
  final Object? value = _read(json, field, optional: true);
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  throw FormatException('field "$field" must be an integer or null');
}

bool readBool(Map<String, Object?> json, String field) {
  final Object? value = _read(json, field);
  if (value is bool) return value;
  throw FormatException(
    'field "$field" must be a boolean, got ${value.runtimeType}',
  );
}

List<String> readStringList(Map<String, Object?> json, String field) {
  final Object? value = _read(json, field);
  if (value is! List) {
    throw FormatException('field "$field" must be a list');
  }
  return value
      .map((Object? item) {
        if (item is! String) {
          throw FormatException('field "$field" must contain strings only');
        }
        return item;
      })
      .toList(growable: false);
}

List<Map<String, Object?>> readObjectList(
  Map<String, Object?> json,
  String field,
) {
  final Object? value = _read(json, field, optional: true);
  if (value == null) return const <Map<String, Object?>>[];
  if (value is! List) {
    throw FormatException('field "$field" must be a list');
  }
  return value
      .map((Object? item) {
        if (item is! Map) {
          throw FormatException('field "$field" must contain objects only');
        }
        return item.cast<String, Object?>();
      })
      .toList(growable: false);
}

/// 把生成的 DTO / 手写 Map 统一成 `Map<String, Object?>`。
Map<String, Object?> asJsonObject(Object? value, String what) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) return value.cast<String, Object?>();
  throw FormatException(
    '$what must be a JSON object, got ${value.runtimeType}',
  );
}
