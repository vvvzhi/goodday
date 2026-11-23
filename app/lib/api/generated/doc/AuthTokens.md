# goodday_api.model.AuthTokens

## Load the model package
```dart
import 'package:goodday_api/api.dart';
```

## Properties
Name | Type | Description | Notes
------------ | ------------- | ------------- | -------------
**accessToken** | **String** | JWT HS256，15 分钟；过期返回 `token_expired`，伪造/篡改返回 `token_invalid` | 
**refreshToken** | **String** | 32 字节随机串（base64url），**不是 JWT**。D1 只存 `SHA-256(token)`， 永不存明文；轮换后旧 token 的哈希进 KV 黑名单，重放返回 `token_revoked`。  | 
**accessExpiresAt** | **int** | UTC epoch milliseconds | 
**refreshExpiresAt** | **int** | UTC epoch milliseconds | 
**user** | [**User**](User.md) |  | 
**device** | [**Device**](Device.md) |  | 

[[Back to Model list]](../README.md#documentation-for-models) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to README]](../README.md)


