#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <flutter_windows.h>
#include <windows.h>

#include <algorithm>

#include "flutter_window.h"
#include "utils.h"

namespace {

constexpr wchar_t kSingleInstanceMutex[] =
    L"Local\\tw.dageng.ziwei.desktop.single_instance";
#define ZIWEI_WIDEN2(x) L##x
#define ZIWEI_WIDEN(x) ZIWEI_WIDEN2(x)
#if defined(FLUTTER_VERSION)
constexpr wchar_t kWindowTitle[] = L"紫微斗數 v" ZIWEI_WIDEN(FLUTTER_VERSION);
#else
constexpr wchar_t kWindowTitle[] = L"紫微斗數";
#endif
constexpr wchar_t kWindowPlacementRegKey[] =
    L"Software\\tw.dageng.ziwei\\Window";

bool ReadRegDword(HKEY key, const wchar_t* name, DWORD* out) {
  DWORD size = sizeof(*out);
  return RegQueryValueExW(key, name, nullptr, nullptr,
                          reinterpret_cast<LPBYTE>(out), &size) == ERROR_SUCCESS &&
         size == sizeof(*out);
}

bool LoadSavedWindowBounds(RECT* bounds, bool* maximized) {
  HKEY key = nullptr;
  if (RegOpenKeyExW(HKEY_CURRENT_USER, kWindowPlacementRegKey, 0, KEY_READ,
                    &key) != ERROR_SUCCESS) {
    return false;
  }
  DWORD left = 0, top = 0, width = 0, height = 0, max_flag = 0;
  const bool ok = ReadRegDword(key, L"Left", &left) &&
                  ReadRegDword(key, L"Top", &top) &&
                  ReadRegDword(key, L"Width", &width) &&
                  ReadRegDword(key, L"Height", &height);
  ReadRegDword(key, L"Maximized", &max_flag);
  RegCloseKey(key);
  if (!ok || width < 600 || height < 400) {
    return false;
  }
  RECT rc{};
  rc.left = static_cast<LONG>(left);
  rc.top = static_cast<LONG>(top);
  rc.right = rc.left + static_cast<LONG>(width);
  rc.bottom = rc.top + static_cast<LONG>(height);
  if (MonitorFromRect(&rc, MONITOR_DEFAULTTONULL) == nullptr) {
    return false;
  }
  *bounds = rc;
  *maximized = max_flag != 0;
  return true;
}

RECT ComputeDefaultCenteredBounds() {
  RECT work{};
  if (!SystemParametersInfoW(SPI_GETWORKAREA, 0, &work, 0)) {
    work = {0, 0, 1920, 1080};
  }
  const POINT pt = {work.left, work.top};
  HMONITOR monitor = MonitorFromPoint(pt, MONITOR_DEFAULTTOPRIMARY);
  const UINT dpi = FlutterDesktopGetDpiForMonitor(monitor);
  const double scale = dpi / 96.0;
  const LONG work_w = work.right - work.left;
  const LONG work_h = work.bottom - work.top;
  const LONG target_w =
      (std::min)(static_cast<LONG>(1480 * scale), work_w * 92 / 100);
  const LONG target_h =
      (std::min)(static_cast<LONG>(920 * scale), work_h * 92 / 100);
  const LONG w = (std::max)(target_w, (std::min)(work_w, static_cast<LONG>(960 * scale)));
  const LONG h = (std::max)(target_h, (std::min)(work_h, static_cast<LONG>(640 * scale)));
  RECT rc{};
  rc.left = work.left + (work_w - w) / 2;
  rc.top = work.top + (work_h - h) / 2;
  rc.right = rc.left + w;
  rc.bottom = rc.top + h;
  return rc;
}

}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  HANDLE instance_mutex = CreateMutexW(nullptr, TRUE, kSingleInstanceMutex);
  if (instance_mutex != nullptr && GetLastError() == ERROR_ALREADY_EXISTS) {
    HWND existing = FindWindowW(L"FLUTTER_RUNNER_WIN32_WINDOW", kWindowTitle);
    if (existing != nullptr) {
      // 關閉視窗時留在系統匣的話，視窗是隱藏的
      if (!IsWindowVisible(existing)) {
        ShowWindow(existing, SW_SHOW);
      }
      if (IsIconic(existing)) {
        ShowWindow(existing, SW_RESTORE);
      }
      SetForegroundWindow(existing);
    }
    CloseHandle(instance_mutex);
    return EXIT_SUCCESS;
  }

  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  RECT bounds{};
  bool maximized = false;
  if (!LoadSavedWindowBounds(&bounds, &maximized)) {
    bounds = ComputeDefaultCenteredBounds();
    maximized = false;
  }
  if (!window.CreatePhysicalRect(kWindowTitle, bounds, maximized)) {
    if (instance_mutex != nullptr) CloseHandle(instance_mutex);
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  if (instance_mutex != nullptr) {
    CloseHandle(instance_mutex);
  }
  return EXIT_SUCCESS;
}

