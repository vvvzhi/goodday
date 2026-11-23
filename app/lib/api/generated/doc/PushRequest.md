# goodday_api.model.PushRequest

## Load the model package
```dart
import 'package:goodday_api/api.dart';
```

## Properties
Name | Type | Description | Notes
------------ | ------------- | ------------- | -------------
**deviceId** | **String** |  | 
**ops** | [**List&lt;SyncOp&gt;**](SyncOp.md) |  | 
**atomic** | **bool** | `true` = 全有或全无。服务端先做一次冲突预检（按实体类型各 1 条查询，至多 4 条）， 任一 op 命中 conflict/rejected 就**一行都不写**，返回 `committed: false`。 用于\"此次及以后\"拆分这种必须跨行一致的场景。  | [optional] [default to false]

[[Back to Model list]](../README.md#documentation-for-models) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to README]](../README.md)


