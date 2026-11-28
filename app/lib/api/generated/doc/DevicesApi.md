# goodday_api.api.DevicesApi

## Load the API package
```dart
import 'package:goodday_api/api.dart';
```

All URIs are relative to *https://api.gooddayai.eu.org*

Method | HTTP request | Description
------------- | ------------- | -------------
[**listDevices**](DevicesApi.md#listdevices) | **GET** /v1/devices | 设备列表（最多 3 台）
[**revokeDevice**](DevicesApi.md#revokedevice) | **DELETE** /v1/devices/{deviceId} | 踢掉某台设备（其 refreshToken 立即失效）


# **listDevices**
> ListDevices200Response listDevices()

设备列表（最多 3 台）

### Example
```dart
import 'package:goodday_api/api.dart';

final api = GooddayApi().getDevicesApi();

try {
    final response = api.listDevices();
    print(response);
} catch on DioException (e) {
    print('Exception when calling DevicesApi->listDevices: $e\n');
}
```

### Parameters
This endpoint does not need any parameter.

### Return type

[**ListDevices200Response**](ListDevices200Response.md)

### Authorization

[bearerAuth](../README.md#bearerAuth)

### HTTP request headers

 - **Content-Type**: Not defined
 - **Accept**: application/json

[[Back to top]](#) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to Model list]](../README.md#documentation-for-models) [[Back to README]](../README.md)

# **revokeDevice**
> revokeDevice(deviceId)

踢掉某台设备（其 refreshToken 立即失效）

### Example
```dart
import 'package:goodday_api/api.dart';

final api = GooddayApi().getDevicesApi();
final String deviceId = deviceId_example; // String | 

try {
    api.revokeDevice(deviceId);
} catch on DioException (e) {
    print('Exception when calling DevicesApi->revokeDevice: $e\n');
}
```

### Parameters

Name | Type | Description  | Notes
------------- | ------------- | ------------- | -------------
 **deviceId** | **String**|  | 

### Return type

void (empty response body)

### Authorization

[bearerAuth](../README.md#bearerAuth)

### HTTP request headers

 - **Content-Type**: Not defined
 - **Accept**: application/json

[[Back to top]](#) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to Model list]](../README.md#documentation-for-models) [[Back to README]](../README.md)

