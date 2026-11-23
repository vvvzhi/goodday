# 从仓库根的 openapi.yaml 重新生成 Dart 客户端（app/lib/api/generated）。
#
# 用法（在 app/tool/openapi_gen 下）：
#   pwsh ./scripts/generate.ps1
#
# 说明：
# 1. openapi-generator 的 swagger-parser 无法解析带 `..` 的 Windows 相对路径，
#    所以先把 spec 复制到本包目录再生成；仓库根的 openapi.yaml 仍是唯一来源。
# 2. 生成的 pubspec 里 sdk 下限是 3.5.0，但 dart-dio 生成器会输出 `?value`
#    这类 null-aware 元素（Dart 3.8+），json_serializable 的格式化阶段会
#    按包的语言版本解析失败。这里统一抬到与应用一致的 3.14.0（只改 environment
#    一行）。生成包嵌在 app/lib 下，若语言版本低于应用包，CFE 会报
#    "language version override has to be the same in the library and its part(s)"。
# 3. 生成包自己的 build_runner 也要跑一遍（json_serializable + copy_with_extension）。

$ErrorActionPreference = 'Stop'

$here = Split-Path -Parent $PSScriptRoot
$repoRoot = Resolve-Path (Join-Path $here '..\..\..')
$spec = Join-Path $repoRoot 'openapi.yaml'
$outDir = Join-Path $here '..\..\lib\api\generated'

if (-not (Test-Path $spec)) {
    throw "找不到契约文件：$spec"
}

Copy-Item $spec (Join-Path $here 'openapi.yaml') -Force
Write-Host "已同步 spec：$spec"

Push-Location $here
try {
    dart run build_runner build
    if ($LASTEXITCODE -ne 0) { throw "build_runner 失败（exit $LASTEXITCODE）" }
}
finally {
    Pop-Location
}

# 抬高生成包的语言版本（null-aware 元素需要 Dart 3.8+；与应用包保持一致）。
$pubspec = Join-Path $outDir 'pubspec.yaml'
$content = [System.IO.File]::ReadAllText($pubspec, [System.Text.Encoding]::UTF8)
$patched = $content -replace "sdk: '>=3\.5\.0 <4\.0\.0'", "sdk: '>=3.14.0 <4.0.0'"
if ($patched -eq $content) {
    $patched = $content -replace "sdk: '>=3\.8\.0 <4\.0\.0'", "sdk: '>=3.14.0 <4.0.0'"
}
if ($patched -ne $content) {
    [System.IO.File]::WriteAllText($pubspec, $patched, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host '已修正生成包 sdk 下限：3.14.0'
}

Push-Location $outDir
try {
    dart pub get
    if ($LASTEXITCODE -ne 0) { throw "pub get 失败（exit $LASTEXITCODE）" }
    dart run build_runner build
    if ($LASTEXITCODE -ne 0) { throw "生成包 build_runner 失败（exit $LASTEXITCODE）" }
}
finally {
    Pop-Location
}

Write-Host '生成完成：app/lib/api/generated'
