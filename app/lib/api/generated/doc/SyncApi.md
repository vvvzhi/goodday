# goodday_api.api.SyncApi

## Load the API package
```dart
import 'package:goodday_api/api.dart';
```

All URIs are relative to *https://api.gooddayai.eu.org*

Method | HTTP request | Description
------------- | ------------- | -------------
[**pullChanges**](SyncApi.md#pullchanges) | **GET** /v1/sync | 增量拉取（rev &gt; since 的全部变更，按 rev 升序）
[**pushChanges**](SyncApi.md#pushchanges) | **POST** /v1/sync | 批量推送变更（逐条幂等 + baseRev 乐观并发）


# **pullChanges**
> PullResponse pullChanges(since, limit)

增量拉取（rev > since 的全部变更，按 rev 升序）

数据源是服务端的 `change_log`（追加式变更流），`since` 是游标语义： 返回 `rev > since` 的变更，按 `rev` 升序。  * 返回空页时 `nextCursor` 与请求的 `since` **相同**，`hasMore=false`。 * `op='delete'` 的变更表现为 `deleted: true` + `data: null`。 * 同一实体在一个窗口内被多次修改会出现多条变更，客户端按 `rev` 升序回放。 * 游标推进规则：客户端必须在本地事务提交后才把 `nextCursor` 写入本地。  若 `since < oldestAvailableRev`（`change_log` 已过 180 天保留期）返回 `409 cursor_too_old`，客户端应清空本地库并以 `since=0` 全量重拉。 

### Example
```dart
import 'package:goodday_api/api.dart';

final api = GooddayApi().getSyncApi();
final int since = 789; // int | 已应用的最大 rev；省略等价于 0（全量）
final int limit = 56; // int | 

try {
    final response = api.pullChanges(since, limit);
    print(response);
} catch on DioException (e) {
    print('Exception when calling SyncApi->pullChanges: $e\n');
}
```

### Parameters

Name | Type | Description  | Notes
------------- | ------------- | ------------- | -------------
 **since** | **int**| 已应用的最大 rev；省略等价于 0（全量） | [optional] [default to 0]
 **limit** | **int**|  | [optional] [default to 200]

### Return type

[**PullResponse**](PullResponse.md)

### Authorization

[bearerAuth](../README.md#bearerAuth)

### HTTP request headers

 - **Content-Type**: Not defined
 - **Accept**: application/json

[[Back to top]](#) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to Model list]](../README.md#documentation-for-models) [[Back to README]](../README.md)

# **pushChanges**
> PushResponse pushChanges(pushRequest)

批量推送变更（逐条幂等 + baseRev 乐观并发）

* 单次 ≤ 200 条 ops，请求体 ≤ 256KB。 * 按数组顺序应用；每条成功的 op 分配一个独立 rev。 * 单条失败不影响其他 op（逐条结果）。 * 相同 `clientOpId` 在 30 天内重放返回 `duplicate` 与原始结果，**不再写任何行**。 * `atomic: true` 时改为全有或全无（用于\"此次及以后\"拆分）：先预检全部 `baseRev`，   任一 op 不通过则 `committed: false` 且不写任何行。 

### Example
```dart
import 'package:goodday_api/api.dart';

final api = GooddayApi().getSyncApi();
final PushRequest pushRequest = ; // PushRequest | 

try {
    final response = api.pushChanges(pushRequest);
    print(response);
} catch on DioException (e) {
    print('Exception when calling SyncApi->pushChanges: $e\n');
}
```

### Parameters

Name | Type | Description  | Notes
------------- | ------------- | ------------- | -------------
 **pushRequest** | [**PushRequest**](PushRequest.md)|  | 

### Return type

[**PushResponse**](PushResponse.md)

### Authorization

[bearerAuth](../README.md#bearerAuth)

### HTTP request headers

 - **Content-Type**: application/json
 - **Accept**: application/json

[[Back to top]](#) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to Model list]](../README.md#documentation-for-models) [[Back to README]](../README.md)

