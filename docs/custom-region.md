# 自定义版本与地区：1.16.1 / 133

主界面的“自定义版本与地区”提供 iOS 16、17、18 与五个地区。点击地区行打开选择菜单，选择后立即重新生成预览。

| 地区 | 保存的 region | RegionCode | RegionInfo / 型号后缀 |
| --- | --- | --- | --- |
| 美国 | US | LL | LL/A |
| 加拿大 | CA | CL | CL/A |
| 德国 | DE | DN | DN/A |
| 中国大陆 | CN | CH | CH/A |
| 香港 | HK | ZP | ZP/A |

“保存版本与地区供后续改机使用”只保存偏好；“应用”保存本次预览、记住偏好并重启桌面。App 一键改机与 HTTP `/spoof` 共用偏好。打开页面、切换地区或重新随机生成只更新预览，不改变生效配置。

偏好文件仍是 `generation-options.json`，新格式为：

```json
{"schemaVersion":2,"iosMajor":17,"region":"CN"}
```

兼容原来的 `schemaVersion:1`、`iosMajor` 两字段文件，原格式继续使用美国。没有文件时保留安装包原有默认生成规则。新格式严格检查字段数、类型、大版本与地区。LL、CL、DN、CH、ZP 型号地区码也可读取，保存时统一为国家/地区代码。非法偏好阻止改机且不覆盖当前配置；恢复原机不受影响。

地区选择同步生成 `ModelNumber`、`RegionCode`、`RegionInfo`。旧 14 段导出不增加字段，校验时从型号末尾恢复地区。未知地区、型号后缀冲突、RegionInfo 冲突均不能通过。各地区沿用相同的自动机型和 iOS/build 选择规则。

“认证通过”表示逐条执行项目现有 HTML 本地格式检查和关联检查；不表示 Apple 账户或购买认证。地区功能不修改购买、登录、USB 或进程刷新逻辑。

原始 HTML（SHA-256 `53fdeb0aa508dbacfe8348539a29781776bdefecd49db27f46a9bf37fd219d2a`）的未修改 `verify()` 函数交叉验证：600 组有效参数通过，1,200 组错误地区或错误芯片对照被拒绝。可运行 `node tests/verify_region_html.js /绝对路径/reference.html` 复验。

验证入口：`python3 tests/run_region_tests.py`、`python3 tests/run_custom_profile_tests.py`、两种环境的 `tests/test_http.py`。地区测试覆盖 5×3 组合、随机性、保存/读取、旧格式往返、字段冲突与非法偏好。

升级保留现有配置及偏好。回退 1.16.0 前，若已保存新版偏好，应备份该文件并通过“恢复默认生成方式”移除，或恢复升级前的偏好；旧版只识别 schemaVersion 1。程序回退不会自动还原设备身份参数。
