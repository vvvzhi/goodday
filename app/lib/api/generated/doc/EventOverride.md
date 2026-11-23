# goodday_api.model.EventOverride

## Load the model package
```dart
import 'package:goodday_api/api.dart';
```

## Properties
Name | Type | Description | Notes
------------ | ------------- | ------------- | -------------
**id** | **String** |  | 
**eventId** | **String** | master event id | 
**occurrenceStartUtc** | **int** | UTC epoch milliseconds | 
**kind** | [**OverrideKind**](OverrideKind.md) |  | 
**isAllDay** | **bool** |  | 
**createdAt** | **int** | UTC epoch milliseconds | 
**updatedAt** | **int** | UTC epoch milliseconds | 
**title** | **String** |  | [optional] 
**description** | **String** |  | [optional] 
**location** | **String** |  | [optional] 
**startUtc** | **int** | UTC epoch milliseconds | [optional] 
**endUtc** | **int** | UTC epoch milliseconds | [optional] 
**timezone** | **String** | IANA timezone name, e.g. `Europe/Berlin` | [optional] 
**allDayStartDate** | **String** | Calendar date, `YYYY-MM-DD` | [optional] 
**allDayEndDate** | **String** | Calendar date, `YYYY-MM-DD` | [optional] 
**reminders** | [**List&lt;Reminder&gt;**](Reminder.md) |  | [optional] 
**deletedAt** | **int** | UTC epoch milliseconds | [optional] 

[[Back to Model list]](../README.md#documentation-for-models) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to README]](../README.md)


