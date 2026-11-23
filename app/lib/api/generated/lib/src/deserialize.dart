import 'package:goodday_api/src/model/auth_tokens.dart';
import 'package:goodday_api/src/model/calendar.dart';
import 'package:goodday_api/src/model/calendar_change.dart';
import 'package:goodday_api/src/model/change.dart';
import 'package:goodday_api/src/model/cursor_too_old_error.dart';
import 'package:goodday_api/src/model/device.dart';
import 'package:goodday_api/src/model/device_registration.dart';
import 'package:goodday_api/src/model/error.dart';
import 'package:goodday_api/src/model/event.dart';
import 'package:goodday_api/src/model/event_change.dart';
import 'package:goodday_api/src/model/event_override.dart';
import 'package:goodday_api/src/model/event_override_change.dart';
import 'package:goodday_api/src/model/get_event200_response.dart';
import 'package:goodday_api/src/model/get_health200_response.dart';
import 'package:goodday_api/src/model/list_devices200_response.dart';
import 'package:goodday_api/src/model/list_events200_response.dart';
import 'package:goodday_api/src/model/login_request.dart';
import 'package:goodday_api/src/model/logout_request.dart';
import 'package:goodday_api/src/model/patch_me_request.dart';
import 'package:goodday_api/src/model/pull_response.dart';
import 'package:goodday_api/src/model/push_request.dart';
import 'package:goodday_api/src/model/push_response.dart';
import 'package:goodday_api/src/model/refresh_request.dart';
import 'package:goodday_api/src/model/register_request.dart';
import 'package:goodday_api/src/model/reminder.dart';
import 'package:goodday_api/src/model/sync_op.dart';
import 'package:goodday_api/src/model/sync_op_data.dart';
import 'package:goodday_api/src/model/sync_op_result.dart';
import 'package:goodday_api/src/model/tag.dart';
import 'package:goodday_api/src/model/tag_change.dart';
import 'package:goodday_api/src/model/user.dart';

final _regList = RegExp(r'^List<(.*)>$');
final _regSet = RegExp(r'^Set<(.*)>$');
final _regMap = RegExp(r'^Map<String,(.*)>$');

  ReturnType deserialize<ReturnType, BaseType>(dynamic value, String targetType, {bool growable= true}) {
      switch (targetType) {
        case 'String':
          return '$value' as ReturnType;
        case 'int':
          return (value is int ? value : int.parse('$value')) as ReturnType;
        case 'bool':
          if (value is bool) {
            return value as ReturnType;
          }
          final valueString = '$value'.toLowerCase();
          return (valueString == 'true' || valueString == '1') as ReturnType;
        case 'double':
          return (value is double ? value : double.parse('$value')) as ReturnType;
        case 'AuthTokens':
          return AuthTokens.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'Calendar':
          return Calendar.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'CalendarChange':
          return CalendarChange.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'Change':
          return Change.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'CursorTooOldError':
          return CursorTooOldError.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'Device':
          return Device.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'DevicePlatform':
          
          
        case 'DeviceRegistration':
          return DeviceRegistration.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'EntityType':
          
          
        case 'Error':
          return Error.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'Event':
          return Event.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'EventChange':
          return EventChange.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'EventOverride':
          return EventOverride.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'EventOverrideChange':
          return EventOverrideChange.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'EventStatus':
          
          
        case 'GetEvent200Response':
          return GetEvent200Response.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'GetHealth200Response':
          return GetHealth200Response.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'ListDevices200Response':
          return ListDevices200Response.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'ListEvents200Response':
          return ListEvents200Response.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'LoginRequest':
          return LoginRequest.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'LogoutRequest':
          return LogoutRequest.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'OpStatus':
          
          
        case 'OverrideKind':
          
          
        case 'PatchMeRequest':
          return PatchMeRequest.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'PullResponse':
          return PullResponse.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'PushRequest':
          return PushRequest.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'PushResponse':
          return PushResponse.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'RefreshRequest':
          return RefreshRequest.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'RegisterRequest':
          return RegisterRequest.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'Reminder':
          return Reminder.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'SyncOp':
          return SyncOp.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'SyncOpData':
          return SyncOpData.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'SyncOpKind':
          
          
        case 'SyncOpResult':
          return SyncOpResult.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'Tag':
          return Tag.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'TagChange':
          return TagChange.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'User':
          return User.fromJson(value as Map<String, dynamic>) as ReturnType;
        default:
          RegExpMatch? match;

          if (value is List && (match = _regList.firstMatch(targetType)) != null) {
            targetType = match![1]!; // ignore: parameter_assignments
            return value
              .map<BaseType>((dynamic v) => deserialize<BaseType, BaseType>(v, targetType, growable: growable))
              .toList(growable: growable) as ReturnType;
          }
          if (value is Set && (match = _regSet.firstMatch(targetType)) != null) {
            targetType = match![1]!; // ignore: parameter_assignments
            return value
              .map<BaseType>((dynamic v) => deserialize<BaseType, BaseType>(v, targetType, growable: growable))
              .toSet() as ReturnType;
          }
          if (value is Map && (match = _regMap.firstMatch(targetType)) != null) {
            targetType = match![1]!.trim(); // ignore: parameter_assignments
            return Map<String, BaseType>.fromIterables(
              value.keys as Iterable<String>,
              value.values.map((dynamic v) => deserialize<BaseType, BaseType>(v, targetType, growable: growable)),
            ) as ReturnType;
          }
          break;
    }
    throw Exception('Cannot deserialize');
  }