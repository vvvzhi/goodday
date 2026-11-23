# goodday_api.model.PullResponse

## Load the model package
```dart
import 'package:goodday_api/api.dart';
```

## Properties
Name | Type | Description | Notes
------------ | ------------- | ------------- | -------------
**nextCursor** | **int** | 下一页的 `since`。等于本页最后一条变更的 `rev`； `changes` 为空时等于请求传入的 `since`（客户端据此判定\"没有新数据\"）。  | 
**hasMore** | **bool** |  | 
**oldestAvailableRev** | **int** |  | 
**serverTime** | **int** | UTC epoch milliseconds | 
**changes** | [**List&lt;Change&gt;**](Change.md) |  | 

[[Back to Model list]](../README.md#documentation-for-models) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to README]](../README.md)


