# WindowsStartupAudit

WindowsStartupAudit 是一个只读的 PowerShell 工具，用于汇总常见 Windows 持久化与自启动位置、执行可解释的风险检查，并导出 JSON、CSV 和 Markdown 报告。

> 项目处于早期阶段。发现项只是复核线索，不等于恶意软件结论；修改系统前请人工确认。

## 首版功能

- 用户和系统级注册表 `Run` / `RunOnce`
- 当前用户及所有用户的“启动”文件夹（含快捷方式目标）
- 计划任务的可执行动作
- 自动启动的 Windows 服务
- 可执行文件 Authenticode 签名状态
- 缺失目标、临时或用户可写目录、网络路径、未加引号的服务路径、编码命令、动态执行和远程 URL 等可解释标记

## 快速使用

需要 Windows PowerShell 5.1+ 或 Windows 上的 PowerShell 7+。

```powershell
git clone https://github.com/Rulle560/WindowsStartupAudit.git
cd WindowsStartupAudit
powershell -NoProfile -ExecutionPolicy Bypass -File .\wsa.ps1
```

只检查部分来源并跳过签名检查：

```powershell
.\wsa.ps1 -Source RegistryRun,StartupFolder -SkipSignatureCheck
```

输出报告可能包含用户名、软件路径、服务账户和命令行参数，公开分享前请先检查并脱敏。

## 参与贡献

欢迎提交误报、安全测试样本、文档改进和新检查项。请阅读 [CONTRIBUTING.md](CONTRIBUTING.md) 与 [SECURITY.md](SECURITY.md)。

## 许可证

[MIT](LICENSE)
