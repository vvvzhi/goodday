import 'package:openapi_generator_annotations/openapi_generator_annotations.dart';

/// 契约唯一来源是仓库根目录的 `openapi.yaml`。
///
/// 生成步骤（在 `app/tool/openapi_gen` 下）：
/// 1. `pwsh ./scripts/generate.ps1`（或手动 `Copy-Item ../../../openapi.yaml .`）
/// 2. `dart run build_runner build`
///
/// 为什么先复制：openapi-generator 的 swagger-parser 不认带 `..` 的 Windows
/// 相对路径（会去 classpath 找），而注解参数必须是编译期常量，无法在运行时拼绝对路径。
/// 复制由脚本完成，仓库根的 spec 仍是唯一来源；本目录下的 `openapi.yaml` 只是临时副本。
///
/// 产出写入 `app/lib/api/generated`（Dart 包 `goodday_api`），**禁止手改**。
@Openapi(
  inputSpec: InputSpec(path: 'openapi.yaml'),
  generatorName: Generator.dio,
  outputDirectory: '../../lib/api/generated',
  skipSpecValidation: false,
  additionalProperties: DioProperties(
    pubName: 'goodday_api',
    pubAuthor: 'GoodDay',
    pubDescription: 'Generated Dart client for the GoodDay API (do not edit).',
    pubVersion: '1.0.0',
    serializationLibrary: DioSerializationLibrary.jsonSerializable,
    nullableFields: true,
  ),
)
class GoodDayOpenApiConfig {}
