# goodday_api.model.SyncOpResult

## Load the model package
```dart
import 'package:goodday_api/api.dart';
```

## Properties
Name | Type | Description | Notes
------------ | ------------- | ------------- | -------------
**clientOpId** | **String** |  | 
**status** | [**OpStatus**](OpStatus.md) |  | 
**rev** | **int** | 该行最后一次变更的版本号。按用户单调递增、用户内唯一、不保证连续。 由 `users.rev_counter` 分配；墓碑（删除）同样会拿到新 rev。  | [optional] 
**currentRev** | **int** | 该行最后一次变更的版本号。按用户单调递增、用户内唯一、不保证连续。 由 `users.rev_counter` 分配；墓碑（删除）同样会拿到新 rev。  | [optional] 
**serverDocument** | [**SyncOpData**](SyncOpData.md) |  | [optional] 
**reason** | **String** | rejected 时的人类可读原因，如 `calendar_not_found` | [optional] 

[[Back to Model list]](../README.md#documentation-for-models) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to README]](../README.md)


