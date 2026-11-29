#pragma once

#include <string>

// PawnIO 内核驱动的检测与安装。
// LibreHardwareMonitor 0.9.6 起通过它读取 MSR / EC / SMBus，没装驱动时 CPU 温度、主板、内存传感器会静默消失。
// 本文件只依赖 Win32，不依赖 MFC（vcxproj 中该文件不使用预编译头），方便独立编译验证。
namespace PawnIoHelper
{
    enum class InstallState
    {
        Installed,      //已安装且版本 >= 2.0.0
        NotInstalled,   //注册表里没有 PawnIO 的卸载项
        TooOld,         //已安装，但 DisplayVersion 缺失、无法解析或低于 2.0.0
    };

    //读取 HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\PawnIO 的 DisplayVersion。
    //installed_version 不为空时写入读到的版本字符串（没读到时为空）。
    InstallState GetInstallState(std::wstring* installed_version = nullptr);

    //版本字符串是否 >= 2.0.0。空字符串、格式非法视为 false。
    bool IsSupportedVersion(const std::wstring& version);

    //运行 <module_dir>\PawnIO_setup.exe -install 并等待它结束，返回其退出码（0 = 成功，3010 = 需重启电脑）。
    //安装程序不存在或无法启动时返回 -1。
    int RunInstaller(const std::wstring& module_dir);
}
