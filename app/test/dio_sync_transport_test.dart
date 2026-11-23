import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:goodday/api/dio_sync_transport.dart';
import 'package:goodday/core/sync/sync_transport.dart';
import 'package:goodday/domain/entity_types.dart';
import 'package:test/test.dart';

void main() {
  group('DioSyncTransport.pull', () {
    test('解析变更页（含 calendar / event 两种 data 形状）', () async {
      final Dio dio = _dioWith((RequestOptions options) async {
        expect(options.path, '/v1/sync');
        expect(options.queryParameters['since'], 41);
        return _json(200, <String, Object?>{
          'nextCursor': 43,
          'hasMore': false,
          'oldestAvailableRev': 1,
          'serverTime': 1700000000000,
          'changes': <Object?>[
            <String, Object?>{
              'entity': 'calendar',
              'id': 'cal-1',
              'rev': 42,
              'deleted': false,
              'data': <String, Object?>{'id': 'cal-1', 'name': '工作'},
            },
            <String, Object?>{
              'entity': 'event_override',
              'id': 'ovr-1',
              'rev': 43,
              'deleted': true,
              'data': null,
            },
          ],
        });
      });

      final DioSyncTransport transport = DioSyncTransport(
        dio: dio,
        accessToken: () async => 'access-token',
      );
      final RemotePullPage page = await transport.pull(since: 41);

      expect(page.nextCursor, 43);
      expect(page.hasMore, isFalse);
      expect(page.serverTime, 1700000000000);
      expect(page.changes, hasLength(2));
      expect(page.changes.first.entity, EntityType.calendar);
      expect(page.changes.first.data?['name'], '工作');
      expect(page.changes.last.entity, EntityType.eventOverride);
      expect(page.changes.last.deleted, isTrue);
      expect(page.changes.last.data, isNull);
    });

    test('409 cursor_too_old 映射成 SyncHttpException', () async {
      final Dio dio = _dioWith(
        (RequestOptions options) async => _json(409, <String, Object?>{
          'code': 'cursor_too_old',
          'message': 'change_log 已过期',
        }),
      );

      final DioSyncTransport transport = DioSyncTransport(
        dio: dio,
        accessToken: () async => 'access-token',
      );

      await expectLater(
        transport.pull(since: 1),
        throwsA(
          isA<SyncHttpException>()
              .having((SyncHttpException e) => e.statusCode, 'statusCode', 409)
              .having(
                (SyncHttpException e) => e.isCursorTooOld,
                'isCursorTooOld',
                isTrue,
              ),
        ),
      );
    });

    test('网络错误映射成 SyncNetworkException', () async {
      final Dio dio = _dioWith(
        (RequestOptions options) async => throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
          message: 'connection refused',
        ),
      );

      final DioSyncTransport transport = DioSyncTransport(
        dio: dio,
        accessToken: () async => 'access-token',
      );

      await expectLater(
        transport.pull(since: 0),
        throwsA(isA<SyncNetworkException>()),
      );
    });

    test('401 时刷新 token 并重试一次', () async {
      int calls = 0;
      bool refreshed = false;
      final Dio dio = _dioWith((RequestOptions options) async {
        calls++;
        if (calls == 1) {
          expect(options.headers['Authorization'], 'Bearer old-token');
          return _json(401, <String, Object?>{
            'code': 'token_expired',
            'message': 'expired',
          });
        }
        expect(options.headers['Authorization'], 'Bearer new-token');
        return _json(200, <String, Object?>{
          'nextCursor': 0,
          'hasMore': false,
          'oldestAvailableRev': 0,
          'serverTime': 0,
          'changes': <Object?>[],
        });
      });

      final DioSyncTransport transport = DioSyncTransport(
        dio: dio,
        accessToken: () async => refreshed ? 'new-token' : 'old-token',
        refreshAccessToken: () async {
          refreshed = true;
          return true;
        },
      );

      final RemotePullPage page = await transport.pull(since: 0);
      expect(calls, 2);
      expect(page.changes, isEmpty);
      expect(page.nextCursor, 0);
    });
  });

  group('DioSyncTransport.push', () {
    test('发送 deviceId / ops / atomic，并解析逐条结果', () async {
      late Map<String, Object?> captured;
      final Dio dio = _dioWith((RequestOptions options) async {
        expect(options.method, 'POST');
        captured = options.data as Map<String, Object?>;
        return _json(200, <String, Object?>{
          'cursor': 88,
          'serverTime': 1700000001000,
          'committed': true,
          'results': <Object?>[
            <String, Object?>{
              'clientOpId': 'op-1',
              'status': 'applied',
              'rev': 88,
            },
            <String, Object?>{
              'clientOpId': 'op-2',
              'status': 'conflict',
              'currentRev': 90,
              'serverDocument': <String, Object?>{
                'id': 'cal-2',
                'name': '服务端版本',
              },
              'reason': 'rev_mismatch',
            },
          ],
        });
      });

      final DioSyncTransport transport = DioSyncTransport(
        dio: dio,
        accessToken: () async => 'access-token',
      );
      final RemotePushResult result = await transport.push(
        deviceId: 'device-1',
        ops: <RemoteOp>[
          RemoteOp(
            clientOpId: 'op-1',
            entity: EntityType.calendar,
            kind: SyncOpKind.upsert,
            id: 'cal-1',
            clientUpdatedAt: 1700000000000,
            data: <String, Object?>{'id': 'cal-1', 'name': '工作'},
          ),
          RemoteOp(
            clientOpId: 'op-2',
            entity: EntityType.calendar,
            kind: SyncOpKind.delete,
            id: 'cal-2',
            baseRev: 89,
            clientUpdatedAt: 1700000000000,
          ),
        ],
        atomic: true,
      );

      expect(captured['deviceId'], 'device-1');
      expect(captured['atomic'], isTrue);
      final List<Object?> sentOps = captured['ops']! as List<Object?>;
      expect(sentOps, hasLength(2));
      final Map<Object?, Object?> first =
          sentOps.first! as Map<Object?, Object?>;
      expect(first['entity'], 'calendar');
      expect(first['op'], 'upsert');
      final Map<Object?, Object?> second =
          sentOps.last! as Map<Object?, Object?>;
      expect(second['baseRev'], 89);
      expect(second.containsKey('data'), isFalse);

      expect(result.cursor, 88);
      expect(result.committed, isTrue);
      expect(result.results, hasLength(2));
      expect(result.results.first.status, RemoteOpStatus.applied);
      expect(result.results.first.rev, 88);
      expect(result.results.last.status, RemoteOpStatus.conflict);
      expect(result.results.last.currentRev, 90);
      expect(result.results.last.serverDocument?['name'], '服务端版本');
      expect(result.results.last.reason, 'rev_mismatch');
    });
  });
}

Dio _dioWith(Future<ResponseBody> Function(RequestOptions options) handler) {
  final Dio dio = Dio(BaseOptions(baseUrl: 'https://goodday.test'));
  dio.httpClientAdapter = _FakeAdapter(handler);
  return dio;
}

ResponseBody _json(int statusCode, Map<String, Object?> body) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: <String, List<String>>{
      Headers.contentTypeHeader: <String>[Headers.jsonContentType],
    },
  );
}

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}
