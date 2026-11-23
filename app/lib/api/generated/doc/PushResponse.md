# goodday_api.model.PushResponse

## Load the model package
```dart
import 'package:goodday_api/api.dart';
```

## Properties
Name | Type | Description | Notes
------------ | ------------- | ------------- | -------------
**cursor** | **int** | 处理完后该用户的 rev 水位（客户端可据此判断是否还有别处写入） | 
**serverTime** | **int** | UTC epoch milliseconds | 
**committed** | **bool** | 是否落盘。只有 `atomic: true` 且存在未应用的 op 时才会是 `false`， 此时**没有任何行被写入**（rev 区间可能已被烧掉，属正常）。非原子请求恒为 `true`。  | 
**results** | [**List&lt;SyncOpResult&gt;**](SyncOpResult.md) |  | 

[[Back to Model list]](../README.md#documentation-for-models) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to README]](../README.md)


