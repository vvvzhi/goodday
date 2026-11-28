# goodday_api.api.EventsApi

## Load the API package
```dart
import 'package:goodday_api/api.dart';
```

All URIs are relative to *https://api.gooddayai.eu.org*

Method | HTTP request | Description
------------- | ------------- | -------------
[**getEvent**](EventsApi.md#getevent) | **GET** /v1/events/{eventId} | 只读单条事件（含 overrides）
[**listEvents**](EventsApi.md#listevents) | **GET** /v1/events | 只读列事件（含重复主事件，**不展开**）


# **getEvent**
> GetEvent200Response getEvent(eventId)

只读单条事件（含 overrides）

### Example
```dart
import 'package:goodday_api/api.dart';

final api = GooddayApi().getEventsApi();
final String eventId = eventId_example; // String | 

try {
    final response = api.getEvent(eventId);
    print(response);
} catch on DioException (e) {
    print('Exception when calling EventsApi->getEvent: $e\n');
}
```

### Parameters

Name | Type | Description  | Notes
------------- | ------------- | ------------- | -------------
 **eventId** | **String**|  | 

### Return type

[**GetEvent200Response**](GetEvent200Response.md)

### Authorization

[bearerAuth](../README.md#bearerAuth)

### HTTP request headers

 - **Content-Type**: Not defined
 - **Accept**: application/json

[[Back to top]](#) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to Model list]](../README.md#documentation-for-models) [[Back to README]](../README.md)

# **listEvents**
> ListEvents200Response listEvents(from, to, calendarId, includeDeleted, limit)

只读列事件（含重复主事件，**不展开**）

仅供排障与冷恢复使用。客户端正常路径是 `GET /v1/sync`； 提醒调度必须基于本地库 + 本地展开，不得依赖本接口。 

### Example
```dart
import 'package:goodday_api/api.dart';

final api = GooddayApi().getEventsApi();
final int from = 789; // int | 起始 UTC 毫秒（含）
final int to = 789; // int | 结束 UTC 毫秒（含）
final String calendarId = calendarId_example; // String | 
final bool includeDeleted = true; // bool | 
final int limit = 56; // int | 

try {
    final response = api.listEvents(from, to, calendarId, includeDeleted, limit);
    print(response);
} catch on DioException (e) {
    print('Exception when calling EventsApi->listEvents: $e\n');
}
```

### Parameters

Name | Type | Description  | Notes
------------- | ------------- | ------------- | -------------
 **from** | **int**| 起始 UTC 毫秒（含） | [optional] 
 **to** | **int**| 结束 UTC 毫秒（含） | [optional] 
 **calendarId** | **String**|  | [optional] 
 **includeDeleted** | **bool**|  | [optional] [default to false]
 **limit** | **int**|  | [optional] [default to 100]

### Return type

[**ListEvents200Response**](ListEvents200Response.md)

### Authorization

[bearerAuth](../README.md#bearerAuth)

### HTTP request headers

 - **Content-Type**: Not defined
 - **Accept**: application/json

[[Back to top]](#) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to Model list]](../README.md#documentation-for-models) [[Back to README]](../README.md)

