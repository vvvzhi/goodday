# goodday_api.api.MeApi

## Load the API package
```dart
import 'package:goodday_api/api.dart';
```

All URIs are relative to *https://api.gooddayai.eu.org*

Method | HTTP request | Description
------------- | ------------- | -------------
[**getMe**](MeApi.md#getme) | **GET** /v1/me | 当前账号信息
[**patchMe**](MeApi.md#patchme) | **PATCH** /v1/me | 修改账号资料（不进入同步流，仅本机缓存）


# **getMe**
> User getMe()

当前账号信息

### Example
```dart
import 'package:goodday_api/api.dart';

final api = GooddayApi().getMeApi();

try {
    final response = api.getMe();
    print(response);
} catch on DioException (e) {
    print('Exception when calling MeApi->getMe: $e\n');
}
```

### Parameters
This endpoint does not need any parameter.

### Return type

[**User**](User.md)

### Authorization

[bearerAuth](../README.md#bearerAuth)

### HTTP request headers

 - **Content-Type**: Not defined
 - **Accept**: application/json

[[Back to top]](#) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to Model list]](../README.md#documentation-for-models) [[Back to README]](../README.md)

# **patchMe**
> User patchMe(patchMeRequest)

修改账号资料（不进入同步流，仅本机缓存）

### Example
```dart
import 'package:goodday_api/api.dart';

final api = GooddayApi().getMeApi();
final PatchMeRequest patchMeRequest = ; // PatchMeRequest | 

try {
    final response = api.patchMe(patchMeRequest);
    print(response);
} catch on DioException (e) {
    print('Exception when calling MeApi->patchMe: $e\n');
}
```

### Parameters

Name | Type | Description  | Notes
------------- | ------------- | ------------- | -------------
 **patchMeRequest** | [**PatchMeRequest**](PatchMeRequest.md)|  | 

### Return type

[**User**](User.md)

### Authorization

[bearerAuth](../README.md#bearerAuth)

### HTTP request headers

 - **Content-Type**: application/json
 - **Accept**: application/json

[[Back to top]](#) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to Model list]](../README.md#documentation-for-models) [[Back to README]](../README.md)

