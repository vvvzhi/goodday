//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:goodday_api/src/model/user.dart';
import 'package:goodday_api/src/model/device.dart';
import 'package:copy_with_extension/copy_with_extension.dart';
import 'package:json_annotation/json_annotation.dart';

part 'auth_tokens.g.dart';


@CopyWith()
@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class AuthTokens {
  /// Returns a new [AuthTokens] instance.
  AuthTokens({

    required  this.accessToken,

    required  this.refreshToken,

    required  this.accessExpiresAt,

    required  this.refreshExpiresAt,

    required  this.user,

    required  this.device,
  });

      /// JWT HS256，15 分钟；过期返回 `token_expired`，伪造/篡改返回 `token_invalid`
  @JsonKey(
    
    name: r'accessToken',
    required: true,
    includeIfNull: false,
  )


  final String accessToken;



      /// 32 字节随机串（base64url），**不是 JWT**。D1 只存 `SHA-256(token)`， 永不存明文；轮换后旧 token 的哈希进 KV 黑名单，重放返回 `token_revoked`。 
  @JsonKey(
    
    name: r'refreshToken',
    required: true,
    includeIfNull: false,
  )


  final String refreshToken;



      /// UTC epoch milliseconds
          // minimum: 0
  @JsonKey(
    
    name: r'accessExpiresAt',
    required: true,
    includeIfNull: false,
  )


  final int accessExpiresAt;



      /// UTC epoch milliseconds
          // minimum: 0
  @JsonKey(
    
    name: r'refreshExpiresAt',
    required: true,
    includeIfNull: false,
  )


  final int refreshExpiresAt;



  @JsonKey(
    
    name: r'user',
    required: true,
    includeIfNull: false,
  )


  final User user;



  @JsonKey(
    
    name: r'device',
    required: true,
    includeIfNull: false,
  )


  final Device device;





    @override
    bool operator ==(Object other) => identical(this, other) || other is AuthTokens &&
      other.accessToken == accessToken &&
      other.refreshToken == refreshToken &&
      other.accessExpiresAt == accessExpiresAt &&
      other.refreshExpiresAt == refreshExpiresAt &&
      other.user == user &&
      other.device == device;

    @override
    int get hashCode =>
        accessToken.hashCode +
        refreshToken.hashCode +
        accessExpiresAt.hashCode +
        refreshExpiresAt.hashCode +
        user.hashCode +
        device.hashCode;

  factory AuthTokens.fromJson(Map<String, dynamic> json) => _$AuthTokensFromJson(json);

  Map<String, dynamic> toJson() => _$AuthTokensToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

