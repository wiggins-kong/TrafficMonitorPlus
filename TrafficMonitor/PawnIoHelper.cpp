#include "PawnIoHelper.h"

#include <windows.h>

namespace
{
    const wchar_t* PAWNIO_UNINSTALL_KEY = L"SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\PawnIO";

    enum class ViewResult
    {
        KeyMissing,     //注册表里没有这个卸载项
        ValueMissing,   //卸载项在，但 DisplayVersion 读不到
        Found,
    };

    ViewResult ReadVersionFromView(REGSAM view, std::wstring& version)
    {
        version.clear();
        HKEY key{};
        if (RegOpenKeyExW(HKEY_LOCAL_MACHINE, PAWNIO_UNINSTALL_KEY, 0, KEY_READ | view, &key) != ERROR_SUCCESS)
            return ViewResult::KeyMissing;

        DWORD type{};
        DWORD size{};
        if (RegQueryValueExW(key, L"DisplayVersion", nullptr, &type, nullptr, &size) == ERROR_SUCCESS
            && (type == REG_SZ || type == REG_EXPAND_SZ) && size >= sizeof(wchar_t))
        {
            std::wstring buffer(size / sizeof(wchar_t), L'\0');
            if (RegQueryValueExW(key, L"DisplayVersion", nullptr, &type, reinterpret_cast<LPBYTE>(&buffer[0]), &size) == ERROR_SUCCESS)
            {
                buffer.resize(size / sizeof(wchar_t));
                while (!buffer.empty() && buffer.back() == L'\0')
                    buffer.pop_back();
                version = buffer;
            }
        }
        RegCloseKey(key);
        return version.empty() ? ViewResult::ValueMissing : ViewResult::Found;
    }

    //与 .NET 的 Version.TryParse 一样：2 到 4 段非负整数，至少要有主版本和次版本
    bool ParseVersion(const std::wstring& version, unsigned __int64& major, unsigned __int64& minor)
    {
        unsigned __int64 parts[4]{};
        int part_count{};
        size_t pos{};
        while (pos <= version.size())
        {
            size_t dot = version.find(L'.', pos);
            if (dot == std::wstring::npos)
                dot = version.size();
            if (dot == pos || part_count >= 4)
                return false;
            unsigned __int64 value{};
            for (size_t i = pos; i < dot; ++i)
            {
                if (version[i] < L'0' || version[i] > L'9')
                    return false;
                value = value * 10 + (version[i] - L'0');
            }
            parts[part_count++] = value;
            if (dot == version.size())
                break;
            pos = dot + 1;
        }
        if (part_count < 2)
            return false;
        major = parts[0];
        minor = parts[1];
        return true;
    }
}

bool PawnIoHelper::IsSupportedVersion(const std::wstring& version)
{
    unsigned __int64 major{}, minor{};
    if (!ParseVersion(version, major, minor))
        return false;
    return major >= 2;      //最低要求 2.0.0
}

PawnIoHelper::InstallState PawnIoHelper::GetInstallState(std::wstring* installed_version)
{
    std::wstring version;
    //与 LibreHardwareMonitor 的 PawnIo.IsInstalled 一致：64 位视图为主，32 位视图兜底
    ViewResult result = ReadVersionFromView(KEY_WOW64_64KEY, version);
    if (result != ViewResult::Found)
    {
        std::wstring version32;
        ViewResult result32 = ReadVersionFromView(KEY_WOW64_32KEY, version32);
        if (result32 == ViewResult::Found)
        {
            version = version32;
            result = ViewResult::Found;
        }
        else if (result == ViewResult::KeyMissing)
        {
            result = result32;
        }
    }
    if (installed_version != nullptr)
        *installed_version = version;

    if (result == ViewResult::KeyMissing)
        return InstallState::NotInstalled;
    if (result == ViewResult::ValueMissing)
        return InstallState::TooOld;
    return IsSupportedVersion(version) ? InstallState::Installed : InstallState::TooOld;
}

int PawnIoHelper::RunInstaller(const std::wstring& module_dir)
{
    std::wstring dir = module_dir;
    if (!dir.empty() && dir.back() != L'\\' && dir.back() != L'/')
        dir += L'\\';
    std::wstring exe_path = dir + L"PawnIO_setup.exe";
    if (GetFileAttributesW(exe_path.c_str()) == INVALID_FILE_ATTRIBUTES)
        return -1;

    std::wstring cmd_line = L"\"" + exe_path + L"\" -install";
    STARTUPINFOW startup_info{};
    startup_info.cb = sizeof(startup_info);
    PROCESS_INFORMATION process_info{};
    if (!CreateProcessW(exe_path.c_str(), cmd_line.data(), nullptr, nullptr, FALSE, 0, nullptr, dir.c_str(), &startup_info, &process_info))
        return -1;

    WaitForSingleObject(process_info.hProcess, INFINITE);
    DWORD exit_code{};
    GetExitCodeProcess(process_info.hProcess, &exit_code);
    CloseHandle(process_info.hThread);
    CloseHandle(process_info.hProcess);
    return static_cast<int>(exit_code);
}
