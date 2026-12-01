#include "daily_tray_channel.h"

#include <flutter/standard_method_codec.h>
#include <shellapi.h>

#include <cstdio>
#include <string>
#include <utility>
#include <variant>

#include "resource.h"

namespace {

constexpr UINT kTrayMessage = WM_APP + 42;
constexpr UINT_PTR kTimerId = 0x7A57;  // 每 30 秒檢查換日與提醒時間
constexpr UINT kTrayId = 1;
constexpr UINT kMenuOpen = 1;
constexpr UINT kMenuKeep = 2;
constexpr UINT kMenuNotifyNow = 3;
constexpr UINT kMenuExit = 4;
constexpr wchar_t kTrayRegKey[] = L"Software\\tw.dageng.ziwei\\Tray";

std::wstring Utf8ToWide(const std::string& s) {
  if (s.empty()) return std::wstring();
  const int n = MultiByteToWideChar(CP_UTF8, 0, s.data(), static_cast<int>(s.size()), nullptr, 0);
  if (n <= 0) return std::wstring();
  std::wstring w(static_cast<size_t>(n), L'\0');
  MultiByteToWideChar(CP_UTF8, 0, s.data(), static_cast<int>(s.size()), w.data(), n);
  return w;
}

const flutter::EncodableValue* Find(const flutter::EncodableMap& m, const char* key) {
  auto it = m.find(flutter::EncodableValue(std::string(key)));
  return it == m.end() ? nullptr : &it->second;
}

std::string Str(const flutter::EncodableMap& m, const char* key) {
  const auto* v = Find(m, key);
  if (v != nullptr && std::holds_alternative<std::string>(*v)) return std::get<std::string>(*v);
  return std::string();
}

int Int(const flutter::EncodableMap& m, const char* key, int fallback) {
  const auto* v = Find(m, key);
  if (v == nullptr) return fallback;
  if (std::holds_alternative<int32_t>(*v)) return std::get<int32_t>(*v);
  if (std::holds_alternative<int64_t>(*v)) return static_cast<int>(std::get<int64_t>(*v));
  return fallback;
}

bool Bool(const flutter::EncodableMap& m, const char* key) {
  const auto* v = Find(m, key);
  return v != nullptr && std::holds_alternative<bool>(*v) && std::get<bool>(*v);
}

std::string TodayKey(int* minutes_of_day = nullptr) {
  SYSTEMTIME st;
  GetLocalTime(&st);
  if (minutes_of_day != nullptr) *minutes_of_day = st.wHour * 60 + st.wMinute;
  char buf[16];
  std::snprintf(buf, sizeof(buf), "%04u-%02u-%02u", st.wYear, st.wMonth, st.wDay);
  return buf;
}

// 複製到固定長度欄位（系統匣提示 128、通知標題 64、內容 256 字元），超過就截斷
template <size_t N>
void CopyField(wchar_t (&dst)[N], const std::wstring& src) {
  wcsncpy_s(dst, N, src.c_str(), _TRUNCATE);
}

}  // namespace

DailyTrayChannel::DailyTrayChannel(flutter::BinaryMessenger* messenger, HWND window)
    : window_(window) {
  taskbar_created_ = RegisterWindowMessageW(L"TaskbarCreated");
  HKEY key = nullptr;
  if (RegOpenKeyExW(HKEY_CURRENT_USER, kTrayRegKey, 0, KEY_READ, &key) == ERROR_SUCCESS) {
    DWORD v = 0, size = sizeof(v);
    if (RegQueryValueExW(key, L"KeepInTray", nullptr, nullptr, reinterpret_cast<LPBYTE>(&v), &size) == ERROR_SUCCESS) {
      keep_in_tray_ = v != 0;
    }
    RegCloseKey(key);
  }
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, "tw.dageng.ziwei/daily", &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler([this](const auto& call, auto result) { HandleCall(call, std::move(result)); });
}

DailyTrayChannel::~DailyTrayChannel() {
  KillTimer(window_, kTimerId);
  RemoveTray();
}

void DailyTrayChannel::SaveKeepInTray() const {
  HKEY key = nullptr;
  if (RegCreateKeyExW(HKEY_CURRENT_USER, kTrayRegKey, 0, nullptr, 0, KEY_WRITE, nullptr, &key, nullptr) == ERROR_SUCCESS) {
    DWORD v = keep_in_tray_ ? 1 : 0;
    RegSetValueExW(key, L"KeepInTray", 0, REG_DWORD, reinterpret_cast<const BYTE*>(&v), sizeof(v));
    RegCloseKey(key);
  }
}

const DailyTrayChannel::Entry* DailyTrayChannel::Today() const {
  const std::string today = TodayKey();
  for (const auto& e : entries_) {
    if (e.date == today) return &e;
  }
  return nullptr;
}

void DailyTrayChannel::UpdateTray() {
  if (entries_.empty()) {
    RemoveTray();
    return;
  }
  const Entry* e = Today();
  NOTIFYICONDATAW nid{};
  nid.cbSize = sizeof(nid);
  nid.hWnd = window_;
  nid.uID = kTrayId;
  nid.uFlags = NIF_ICON | NIF_MESSAGE | NIF_TIP;
  nid.uCallbackMessage = kTrayMessage;
  nid.hIcon = LoadIconW(GetModuleHandleW(nullptr), MAKEINTRESOURCEW(IDI_APP_ICON));
  CopyField(nid.szTip, L"紫微斗數｜" + (e != nullptr ? e->title : std::wstring(L"今天的流日尚未算好，打開 App 會自動補上")));
  if (!tray_added_) {
    tray_added_ = Shell_NotifyIconW(NIM_ADD, &nid) != FALSE;
  } else if (!Shell_NotifyIconW(NIM_MODIFY, &nid)) {
    tray_added_ = Shell_NotifyIconW(NIM_ADD, &nid) != FALSE;
  }
  shown_date_ = TodayKey();
}

void DailyTrayChannel::RemoveTray() {
  if (!tray_added_) return;
  NOTIFYICONDATAW nid{};
  nid.cbSize = sizeof(nid);
  nid.hWnd = window_;
  nid.uID = kTrayId;
  Shell_NotifyIconW(NIM_DELETE, &nid);
  tray_added_ = false;
}

void DailyTrayChannel::ShowBalloon(const std::wstring& title, const std::wstring& body) {
  if (!tray_added_) UpdateTray();
  if (!tray_added_) return;
  NOTIFYICONDATAW nid{};
  nid.cbSize = sizeof(nid);
  nid.hWnd = window_;
  nid.uID = kTrayId;
  nid.uFlags = NIF_INFO;
  nid.dwInfoFlags = NIIF_INFO;
  CopyField(nid.szInfoTitle, title);
  CopyField(nid.szInfo, body);
  Shell_NotifyIconW(NIM_MODIFY, &nid);
}

void DailyTrayChannel::ShowMainWindow() {
  ShowWindow(window_, IsIconic(window_) ? SW_RESTORE : SW_SHOW);
  SetForegroundWindow(window_);
}

void DailyTrayChannel::ShowMenu() {
  HMENU menu = CreatePopupMenu();
  if (menu == nullptr) return;
  const Entry* e = Today();
  if (e != nullptr) {
    AppendMenuW(menu, MF_STRING | MF_GRAYED, 0, (name_.empty() ? e->title : name_ + L"｜" + e->title).c_str());
    size_t start = 0;
    while (start <= e->body.size()) {
      const size_t nl = e->body.find(L'\n', start);
      const std::wstring line = e->body.substr(start, nl == std::wstring::npos ? std::wstring::npos : nl - start);
      if (!line.empty()) AppendMenuW(menu, MF_STRING | MF_GRAYED, 0, line.c_str());
      if (nl == std::wstring::npos) break;
      start = nl + 1;
    }
  } else {
    AppendMenuW(menu, MF_STRING | MF_GRAYED, 0, L"今天的流日尚未算好，打開 App 會自動補上");
  }
  AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
  AppendMenuW(menu, MF_STRING, kMenuOpen, L"開啟紫微斗數");
  if (e != nullptr) AppendMenuW(menu, MF_STRING, kMenuNotifyNow, L"跳出今天的提醒");
  AppendMenuW(menu, MF_STRING | (keep_in_tray_ ? MF_CHECKED : MF_UNCHECKED), kMenuKeep, L"關閉視窗時留在系統匣");
  AppendMenuW(menu, MF_STRING, kMenuExit, L"結束");
  POINT pt;
  GetCursorPos(&pt);
  SetForegroundWindow(window_);  // 點選單外面時選單才會關閉
  const UINT cmd = TrackPopupMenu(menu, TPM_RETURNCMD | TPM_NONOTIFY | TPM_RIGHTBUTTON, pt.x, pt.y, 0, window_, nullptr);
  DestroyMenu(menu);
  switch (cmd) {
    case kMenuOpen:
      ShowMainWindow();
      break;
    case kMenuNotifyNow:
      if (e != nullptr) ShowBalloon(e->title, e->body);
      break;
    case kMenuKeep:
      keep_in_tray_ = !keep_in_tray_;
      SaveKeepInTray();
      break;
    case kMenuExit:
      keep_in_tray_ = false;  // 只影響這次關閉，設定值已存在登錄
      PostMessageW(window_, WM_CLOSE, 0, 0);
      break;
  }
}

void DailyTrayChannel::Tick() {
  int now = 0;
  const std::string today = TodayKey(&now);
  if (today != shown_date_) UpdateTray();  // 換日：系統匣改顯示新的一天
  if (notify_ && notified_date_ != today && now >= hour_ * 60 + minute_) {
    notified_date_ = today;
    if (const Entry* e = Today()) ShowBalloon(e->title, e->body);
  }
  if (followups_on_ && followup_notified_date_ != today && now >= followup_hour_ * 60 + followup_minute_) {
    for (const auto& f : followups_) {
      if (f.date == today) {
        followup_notified_date_ = today;
        ShowBalloon(f.title, f.body);
        break;
      }
    }
  }
}

bool DailyTrayChannel::HandleMessage(UINT message, WPARAM wparam, LPARAM lparam) {
  if (message == kTrayMessage) {
    const UINT event = LOWORD(lparam);
    if (event == WM_LBUTTONUP) {
      ShowMainWindow();
    } else if (event == NIN_BALLOONUSERCLICK) {
      ShowMainWindow();
      channel_->InvokeMethod("openDaily", nullptr);  // 點通知：打開每日運勢頁（同 Android 小工具）
    } else if (event == WM_RBUTTONUP || event == WM_CONTEXTMENU) {
      ShowMenu();
    }
    return true;
  }
  if (message == WM_TIMER && wparam == kTimerId) {
    Tick();
    return true;
  }
  if (taskbar_created_ != 0 && message == taskbar_created_) {
    // 檔案總管重新啟動後系統匣圖示會消失，重新加回
    tray_added_ = false;
    if (!entries_.empty()) UpdateTray();
    return false;
  }
  if (message == WM_CLOSE && keep_in_tray_ && tray_added_) {
    ShowWindow(window_, SW_HIDE);
    return true;
  }
  return false;
}

void DailyTrayChannel::HandleCall(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  const std::string& method = call.method_name();
  const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
  auto status = [this]() {
    flutter::EncodableMap m;
    m[flutter::EncodableValue("permission")] = flutter::EncodableValue(true);
    m[flutter::EncodableValue("days")] = flutter::EncodableValue(static_cast<int32_t>(entries_.size()));
    m[flutter::EncodableValue("lastDate")] = flutter::EncodableValue(entries_.empty() ? std::string() : entries_.back().date);
    m[flutter::EncodableValue("notify")] = flutter::EncodableValue(notify_);
    m[flutter::EncodableValue("tray")] = flutter::EncodableValue(tray_added_);
    m[flutter::EncodableValue("keepInTray")] = flutter::EncodableValue(keep_in_tray_);
    return flutter::EncodableValue(m);
  };
  if (method == "save" && args != nullptr) {
    notify_ = Bool(*args, "notify");
    hour_ = Int(*args, "hour", 7);
    minute_ = Int(*args, "minute", 30);
    name_ = Utf8ToWide(Str(*args, "name"));
    entries_.clear();
    if (const auto* list = Find(*args, "entries")) {
      if (const auto* l = std::get_if<flutter::EncodableList>(list)) {
        for (const auto& item : *l) {
          if (const auto* m = std::get_if<flutter::EncodableMap>(&item)) {
            entries_.push_back({Str(*m, "date"), Utf8ToWide(Str(*m, "title")), Utf8ToWide(Str(*m, "body"))});
          }
        }
      }
    }
    UpdateTray();
    SetTimer(window_, kTimerId, 30 * 1000, nullptr);
    result->Success(status());
  } else if (method == "saveFollowups" && args != nullptr) {
    followups_on_ = Bool(*args, "enabled");
    followup_hour_ = Int(*args, "hour", 9);
    followup_minute_ = Int(*args, "minute", 0);
    followups_.clear();
    if (const auto* list = Find(*args, "dates")) {
      if (const auto* l = std::get_if<flutter::EncodableList>(list)) {
        for (const auto& item : *l) {
          if (const auto* m = std::get_if<flutter::EncodableMap>(&item)) {
            followups_.push_back({Str(*m, "date"), Utf8ToWide(Str(*m, "title")), Utf8ToWide(Str(*m, "body"))});
          }
        }
      }
    }
    SetTimer(window_, kTimerId, 30 * 1000, nullptr);
    flutter::EncodableMap m;
    m[flutter::EncodableValue("permission")] = flutter::EncodableValue(true);
    m[flutter::EncodableValue("scheduled")] = flutter::EncodableValue(static_cast<int32_t>(followups_on_ ? followups_.size() : 0));
    result->Success(flutter::EncodableValue(m));
  } else if (method == "followupStatus") {
    flutter::EncodableMap m;
    m[flutter::EncodableValue("permission")] = flutter::EncodableValue(true);
    m[flutter::EncodableValue("scheduled")] = flutter::EncodableValue(static_cast<int32_t>(followups_on_ ? followups_.size() : 0));
    result->Success(flutter::EncodableValue(m));
  } else if (method == "notifyFollowupNow") {
    ShowBalloon(L"紫微斗數回驗提醒", L"開啟 App 查看待回驗清單，記錄應驗結果。");
    result->Success(flutter::EncodableValue(tray_added_));
  } else if (method == "status") {
    result->Success(status());
  } else if (method == "requestPermission") {
    result->Success(flutter::EncodableValue(true));
  } else if (method == "notifyNow") {
    const Entry* e = Today();
    if (e != nullptr) ShowBalloon(e->title, e->body);
    result->Success(flutter::EncodableValue(e != nullptr && tray_added_));
  } else if (method == "clear") {
    entries_.clear();
    notify_ = false;
    if (!followups_on_) KillTimer(window_, kTimerId);
    RemoveTray();
    result->Success();
  } else if (method == "launchAction") {
    result->Success(flutter::EncodableValue(flutter::EncodableMap()));
  } else {
    result->NotImplemented();
  }
}
