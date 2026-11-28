# goodday_api.api.MetaApi

## Load the API package
```dart
import 'package:goodday_api/api.dart';
```

All URIs are relative to *https://api.gooddayai.eu.org*

Method | HTTP request | Description
------------- | ------------- | -------------
[**getHealth**](MetaApi.md#gethealth) | **GET** /v1/health | 健康检查（无需鉴权）


# **getHealth**
> GetHealth200Response getHealth()

健康检查（无需鉴权）

### Example
```dart
import 'package:goodday_api/api.dart';

final api = GooddayApi().getMetaApi();

try {
    final response = api.getHealth();
    print(response);
} catch on DioException (e) {
    print('Exception when calling MetaApi->getHealth: $e\n');
}
```

### Parameters
This endpoint does not need any parameter.

### Return type

[**GetHealth200Response**](GetHealth200Response.md)

### Authorization

No authorization required

### HTTP request headers

 - **Content-Type**: Not defined
 - **Accept**: application/json

[[Back to top]](#) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to Model list]](../README.md#documentation-for-models) [[Back to README]](../README.md)

