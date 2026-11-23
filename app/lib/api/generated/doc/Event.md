# goodday_api.model.Event

## Load the model package
```dart
import 'package:goodday_api/api.dart';
```

## Properties
Name | Type | Description | Notes
------------ | ------------- | ------------- | -------------
**id** | **String** |  | 
**calendarId** | **String** |  | 
**title** | **String** |  | 
**startUtc** | **int** | UTC epoch milliseconds | 
**endUtc** | **int** | UTC epoch milliseconds | 
**timezone** | **String** | IANA timezone name, e.g. `Europe/Berlin` | 
**isAllDay** | **bool** |  | 
**tagIds** | **List&lt;String&gt;** |  | 
**reminders** | [**List&lt;Reminder&gt;**](Reminder.md) |  | 
**status** | [**EventStatus**](EventStatus.md) |  | 
**createdAt** | **int** | UTC epoch milliseconds | 
**updatedAt** | **int** | UTC epoch milliseconds | 
**description** | **String** |  | [optional] 
**location** | **String** |  | [optional] 
**allDayStartDate** | **String** | Calendar date, `YYYY-MM-DD` | [optional] 
**allDayEndDate** | **String** | Calendar date, `YYYY-MM-DD` | [optional] 
**rrule** | **String** | RFC5545 RRULE only — no `DTSTART:`, no `EXDATE`, no line folding. 例：`FREQ=WEEKLY;BYDAY=MO,WE;UNTIL=20261231T235959Z`。 服务端只做白名单/长度校验，不解析语义、不展开。 拒绝：`FREQ=SECONDLY`、`FREQ=MINUTELY`、`COUNT` > 5000。  | [optional] 
**deletedAt** | **int** | UTC epoch milliseconds | [optional] 

[[Back to Model list]](../README.md#documentation-for-models) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to README]](../README.md)


