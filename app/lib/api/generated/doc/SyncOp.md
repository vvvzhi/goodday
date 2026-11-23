# goodday_api.model.SyncOp

## Load the model package
```dart
import 'package:goodday_api/api.dart';
```

## Properties
Name | Type | Description | Notes
------------ | ------------- | ------------- | -------------
**clientOpId** | **String** | 客户端生成的幂等键，uuidv7；30 天内重放返回 duplicate | 
**entity** | [**EntityType**](EntityType.md) |  | 
**op** | [**SyncOpKind**](SyncOpKind.md) |  | 
**id** | **String** |  | 
**baseRev** | **int** | 客户端所知的该行当前 rev。新建时传 `null`（若 id 已存在则 conflict）。 与 `entity` 类型无关，针对具体 id。  | 
**clientUpdatedAt** | **int** | UTC epoch milliseconds | 
**data** | [**SyncOpData**](SyncOpData.md) |  | [optional] 

[[Back to Model list]](../README.md#documentation-for-models) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to README]](../README.md)


