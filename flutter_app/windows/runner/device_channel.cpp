#include "device_channel.h"

#include <commdlg.h>
#include <flutter/standard_method_codec.h>
#include <shellapi.h>
#include <shobjidl.h>

#include <algorithm>
#include <cstdint>
#include <cstdio>
#include <string>
#include <utility>
#include <variant>
#include <vector>

namespace {

constexpr wchar_t kVideoRegKey[] = L"Software\\tw.dageng.ziwei\\Video";

std::wstring Utf8ToWide(const std::string& s) {
  if (s.empty()) return std::wstring();
  const int n = MultiByteToWideChar(CP_UTF8, 0, s.data(),
                                    static_cast<int>(s.size()), nullptr, 0);
  if (n <= 0) return std::wstring();
  std::wstring w(static_cast<size_t>(n), L'\0');
  MultiByteToWideChar(CP_UTF8, 0, s.data(), static_cast<int>(s.size()),
                      w.data(), n);
  return w;
}

std::string WideToUtf8(const std::wstring& w) {
  if (w.empty()) return std::string();
  const int n = WideCharToMultiByte(CP_UTF8, 0, w.data(),
                                    static_cast<int>(w.size()), nullptr, 0,
                                    nullptr, nullptr);
  if (n <= 0) return std::string();
  std::string s(static_cast<size_t>(n), '\0');
  WideCharToMultiByte(CP_UTF8, 0, w.data(), static_cast<int>(w.size()),
                      s.data(), n, nullptr, nullptr);
  return s;
}

const flutter::EncodableValue* Arg(const flutter::EncodableMap* map,
                                   const char* key) {
  if (map == nullptr) return nullptr;
  auto it = map->find(flutter::EncodableValue(std::string(key)));
  return it == map->end() ? nullptr : &it->second;
}

std::string ArgString(const flutter::EncodableMap* map, const char* key) {
  const auto* v = Arg(map, key);
  if (v == nullptr) return std::string();
  if (const auto* s = std::get_if<std::string>(v)) return *s;
  return std::string();
}

bool ArgBool(const flutter::EncodableMap* map, const char* key, bool fallback) {
  const auto* v = Arg(map, key);
  if (v == nullptr) return fallback;
  if (const auto* b = std::get_if<bool>(v)) return *b;
  return fallback;
}

bool ArgInt(const flutter::EncodableMap* map, const char* key, int* out) {
  const auto* v = Arg(map, key);
  if (v == nullptr) return false;
  if (const auto* i32 = std::get_if<int32_t>(v)) {
    *out = *i32;
    return true;
  }
  if (const auto* i64 = std::get_if<int64_t>(v)) {
    *out = static_cast<int>(*i64);
    return true;
  }
  return false;
}

std::wstring LowerExtension(const std::wstring& name) {
  const size_t dot = name.find_last_of(L'.');
  if (dot == std::wstring::npos || dot + 1 >= name.size()) return L"";
  std::wstring ext = name.substr(dot + 1);
  for (wchar_t& ch : ext) {
    if (ch >= L'A' && ch <= L'Z') {
      ch = static_cast<wchar_t>(ch - L'A' + L'a');
    }
  }
  return ext;
}

std::wstring MakeFilter(const wchar_t* label, const wchar_t* pattern) {
  std::wstring out;
  if (label != nullptr && pattern != nullptr) {
    out.append(label);
    out.push_back(L'\0');
    out.append(pattern);
    out.push_back(L'\0');
  }
  out.append(L"所有檔案 (*.*)");
  out.push_back(L'\0');
  out.append(L"*.*");
  out.push_back(L'\0');
  out.push_back(L'\0');
  return out;
}

void BuildFilterForName(const std::wstring& name,
                        std::wstring* filter,
                        std::wstring* def_ext) {
  const std::wstring ext = LowerExtension(name);
  *def_ext = ext;
  if (ext == L"json") {
    *filter = MakeFilter(L"JSON 檔案 (*.json)", L"*.json");
  } else if (ext == L"csv") {
    *filter = MakeFilter(L"CSV 檔案 (*.csv)", L"*.csv");
  } else if (ext == L"txt") {
    *filter = MakeFilter(L"純文字檔案 (*.txt)", L"*.txt");
  } else if (ext == L"ics") {
    *filter = MakeFilter(L"行事曆檔案 (*.ics)", L"*.ics");
  } else if (ext == L"png") {
    *filter = MakeFilter(L"PNG 圖片 (*.png)", L"*.png");
  } else if (ext == L"xlsx") {
    *filter = MakeFilter(L"Excel 活頁簿 (*.xlsx)", L"*.xlsx");
  } else {
    *filter = MakeFilter(nullptr, nullptr);
  }
}

bool PickSaveFile(HWND owner,
                  const std::wstring& initial_name,
                  std::wstring* out_path) {
  std::wstring filter;
  std::wstring def_ext;
  BuildFilterForName(initial_name, &filter, &def_ext);

  std::vector<wchar_t> buf(4096, L'\0');
  const size_t copy_len = (std::min)(initial_name.size(), buf.size() - 1);
  std::copy_n(initial_name.begin(), copy_len, buf.begin());

  OPENFILENAMEW ofn{};
  ofn.lStructSize = sizeof(ofn);
  ofn.hwndOwner = owner;
  ofn.lpstrFilter = filter.c_str();
  ofn.lpstrFile = buf.data();
  ofn.nMaxFile = static_cast<DWORD>(buf.size());
  ofn.lpstrDefExt = def_ext.empty() ? nullptr : def_ext.c_str();
  ofn.Flags = OFN_OVERWRITEPROMPT | OFN_PATHMUSTEXIST | OFN_NOCHANGEDIR;
  if (!GetSaveFileNameW(&ofn)) {
    return false;
  }
  *out_path = std::wstring(buf.data());
  return true;
}

bool PickOpenFile(HWND owner,
                  const wchar_t* filter,
                  std::wstring* out_path) {
  std::vector<wchar_t> buf(4096, L'\0');
  OPENFILENAMEW ofn{};
  ofn.lStructSize = sizeof(ofn);
  ofn.hwndOwner = owner;
  ofn.lpstrFilter = filter;
  ofn.lpstrFile = buf.data();
  ofn.nMaxFile = static_cast<DWORD>(buf.size());
  ofn.Flags = OFN_FILEMUSTEXIST | OFN_PATHMUSTEXIST | OFN_NOCHANGEDIR;
  if (!GetOpenFileNameW(&ofn)) {
    return false;
  }
  *out_path = std::wstring(buf.data());
  return true;
}

bool WriteAllBytes(const std::wstring& path, const void* data, size_t size) {
  HANDLE file = CreateFileW(path.c_str(), GENERIC_WRITE, 0, nullptr,
                            CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (file == INVALID_HANDLE_VALUE) return false;
  const auto* ptr = static_cast<const uint8_t*>(data);
  size_t remaining = size;
  bool ok = true;
  while (remaining > 0) {
    const DWORD chunk = static_cast<DWORD>(
        (std::min)(remaining, static_cast<size_t>(65536)));
    DWORD written = 0;
    if (!WriteFile(file, ptr, chunk, &written, nullptr) || written != chunk) {
      ok = false;
      break;
    }
    ptr += written;
    remaining -= written;
  }
  CloseHandle(file);
  return ok;
}

bool ReadAllBytes(const std::wstring& path, std::vector<uint8_t>* out) {
  HANDLE file = CreateFileW(path.c_str(), GENERIC_READ, FILE_SHARE_READ,
                            nullptr, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL,
                            nullptr);
  if (file == INVALID_HANDLE_VALUE) return false;
  LARGE_INTEGER size{};
  if (!GetFileSizeEx(file, &size) || size.QuadPart < 0 ||
      size.QuadPart > 64 * 1024 * 1024) {
    CloseHandle(file);
    return false;
  }
  out->resize(static_cast<size_t>(size.QuadPart));
  size_t offset = 0;
  bool ok = true;
  while (offset < out->size()) {
    const DWORD chunk = static_cast<DWORD>(
        (std::min)(out->size() - offset, static_cast<size_t>(65536)));
    DWORD read_bytes = 0;
    if (!ReadFile(file, out->data() + offset, chunk, &read_bytes, nullptr)) {
      ok = false;
      break;
    }
    if (read_bytes == 0) break;
    offset += read_bytes;
  }
  CloseHandle(file);
  if (!ok) return false;
  out->resize(offset);
  return true;
}

void WriteVideoReg(const std::wstring& name, const std::wstring& value) {
  HKEY key = nullptr;
  if (RegCreateKeyExW(HKEY_CURRENT_USER, kVideoRegKey, 0, nullptr, 0, KEY_WRITE,
                      nullptr, &key, nullptr) != ERROR_SUCCESS) {
    return;
  }
  const DWORD bytes = static_cast<DWORD>((value.size() + 1) * sizeof(wchar_t));
  RegSetValueExW(key, name.c_str(), 0, REG_SZ,
                 reinterpret_cast<const BYTE*>(value.c_str()), bytes);
  RegCloseKey(key);
}

bool ReadVideoReg(const std::wstring& name, std::wstring* out) {
  DWORD bytes = 0;
  if (RegGetValueW(HKEY_CURRENT_USER, kVideoRegKey, name.c_str(), RRF_RT_REG_SZ,
                   nullptr, nullptr, &bytes) != ERROR_SUCCESS ||
      bytes < sizeof(wchar_t)) {
    return false;
  }
  std::wstring buf(bytes / sizeof(wchar_t), L'\0');
  if (RegGetValueW(HKEY_CURRENT_USER, kVideoRegKey, name.c_str(), RRF_RT_REG_SZ,
                   nullptr, buf.data(), &bytes) != ERROR_SUCCESS) {
    return false;
  }
  while (!buf.empty() && buf.back() == L'\0') {
    buf.pop_back();
  }
  *out = std::move(buf);
  return !out->empty();
}

bool FileExists(const std::wstring& path) {
  const DWORD attrs = GetFileAttributesW(path.c_str());
  return attrs != INVALID_FILE_ATTRIBUTES &&
         (attrs & FILE_ATTRIBUTE_DIRECTORY) == 0;
}

bool FindEpisodeVideoInFolder(const std::wstring& folder,
                              int episode,
                              std::wstring* out_path) {
  wchar_t p1[16];
  wchar_t p2[16];
  std::swprintf(p1, 16, L"%02d_", episode);
  std::swprintf(p2, 16, L"%d_", episode);
  const std::wstring prefix1(p1);
  const std::wstring prefix2(p2);

  std::wstring pattern = folder;
  if (!pattern.empty() && pattern.back() != L'\\' && pattern.back() != L'/') {
    pattern.push_back(L'\\');
  }
  const std::wstring dir_prefix = pattern;
  pattern += L"*";

  WIN32_FIND_DATAW ffd{};
  HANDLE find = FindFirstFileW(pattern.c_str(), &ffd);
  if (find == INVALID_HANDLE_VALUE) return false;
  bool found = false;
  do {
    if (ffd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) continue;
    const std::wstring fname(ffd.cFileName);
    if (fname.rfind(prefix1, 0) == 0 || fname.rfind(prefix2, 0) == 0) {
      const std::wstring ext = LowerExtension(fname);
      if (ext == L"mp4" || ext == L"mkv" || ext == L"mov" || ext == L"avi" ||
          ext == L"webm") {
        *out_path = dir_prefix + fname;
        found = true;
        break;
      }
    }
  } while (FindNextFileW(find, &ffd));
  FindClose(find);
  return found;
}

struct IcuApi {
  using UCal = void*;
  using UEnum = void*;
  using UCalOpenFn = UCal (*)(const wchar_t* zone_id,
                              int32_t len,
                              const char* locale,
                              int32_t type,
                              int32_t* status);
  using UCalCloseFn = void (*)(UCal cal);
  using UCalSetDateTimeFn = void (*)(UCal cal,
                                     int32_t year,
                                     int32_t month,
                                     int32_t date,
                                     int32_t hour,
                                     int32_t minute,
                                     int32_t second,
                                     int32_t* status);
  using UCalGetFn = int32_t (*)(const UCal cal, int32_t field, int32_t* status);
  using UCalOpenTimeZonesFn = UEnum (*)(int32_t* status);
  using UEnumNextFn = const char* (*)(UEnum en,
                                      int32_t* result_length,
                                      int32_t* status);
  using UEnumCloseFn = void (*)(UEnum en);

  HMODULE dll = nullptr;
  UCalOpenFn ucal_open = nullptr;
  UCalCloseFn ucal_close = nullptr;
  UCalSetDateTimeFn ucal_setDateTime = nullptr;
  UCalGetFn ucal_get = nullptr;
  UCalOpenTimeZonesFn ucal_openTimeZones = nullptr;
  UEnumNextFn uenum_next = nullptr;
  UEnumCloseFn uenum_close = nullptr;

  bool Load() {
    if (dll != nullptr) return true;
    dll = LoadLibraryW(L"icu.dll");
    if (dll == nullptr) return false;
    ucal_open = reinterpret_cast<UCalOpenFn>(GetProcAddress(dll, "ucal_open"));
    ucal_close =
        reinterpret_cast<UCalCloseFn>(GetProcAddress(dll, "ucal_close"));
    ucal_setDateTime = reinterpret_cast<UCalSetDateTimeFn>(
        GetProcAddress(dll, "ucal_setDateTime"));
    ucal_get = reinterpret_cast<UCalGetFn>(GetProcAddress(dll, "ucal_get"));
    ucal_openTimeZones = reinterpret_cast<UCalOpenTimeZonesFn>(
        GetProcAddress(dll, "ucal_openTimeZones"));
    uenum_next =
        reinterpret_cast<UEnumNextFn>(GetProcAddress(dll, "uenum_next"));
    uenum_close =
        reinterpret_cast<UEnumCloseFn>(GetProcAddress(dll, "uenum_close"));
    if (!ucal_open || !ucal_close || !ucal_setDateTime || !ucal_get ||
        !ucal_openTimeZones || !uenum_next || !uenum_close) {
      FreeLibrary(dll);
      dll = nullptr;
      return false;
    }
    return true;
  }

  ~IcuApi() {
    if (dll != nullptr) {
      FreeLibrary(dll);
      dll = nullptr;
    }
  }
};

IcuApi& GetIcu() {
  static IcuApi api;
  return api;
}

// 剪貼簿圖片（他家命盤截圖：LINE、剪取工具複製的圖）→ 可解碼的圖檔位元組。
// 先找 PNG 格式（瀏覽器、剪取工具會放），沒有再把 CF_DIB 補上檔頭組成 BMP。
bool ReadClipboardImage(HWND owner, std::vector<uint8_t>* out) {
  if (!OpenClipboard(owner)) return false;
  bool ok = false;
  const UINT png_format = RegisterClipboardFormatW(L"PNG");
  if (png_format != 0 && IsClipboardFormatAvailable(png_format)) {
    HANDLE h = GetClipboardData(png_format);
    const void* p = h ? GlobalLock(h) : nullptr;
    if (p) {
      const auto* bytes = static_cast<const uint8_t*>(p);
      out->assign(bytes, bytes + GlobalSize(h));
      GlobalUnlock(h);
      ok = !out->empty();
    }
  }
  if (!ok && IsClipboardFormatAvailable(CF_DIB)) {
    HANDLE h = GetClipboardData(CF_DIB);
    const void* p = h ? GlobalLock(h) : nullptr;
    if (p) {
      const SIZE_T dib_size = GlobalSize(h);
      const auto* info = static_cast<const BITMAPINFOHEADER*>(p);
      if (dib_size >= sizeof(BITMAPINFOHEADER) && info->biSize >= sizeof(BITMAPINFOHEADER)) {
        // 像素資料前面：資訊標頭、BI_BITFIELDS 的三個色彩遮罩（僅舊式 40 位元組標頭）、調色盤
        DWORD offset = info->biSize;
        if (info->biSize == sizeof(BITMAPINFOHEADER) && info->biCompression == BI_BITFIELDS) offset += 12;
        DWORD colors = info->biClrUsed;
        if (colors == 0 && info->biBitCount <= 8) colors = 1u << info->biBitCount;
        offset += colors * sizeof(RGBQUAD);
        BITMAPFILEHEADER file = {};
        file.bfType = 0x4D42;  // "BM"
        file.bfSize = static_cast<DWORD>(sizeof(BITMAPFILEHEADER) + dib_size);
        file.bfOffBits = static_cast<DWORD>(sizeof(BITMAPFILEHEADER) + offset);
        const auto* head = reinterpret_cast<const uint8_t*>(&file);
        const auto* body = static_cast<const uint8_t*>(p);
        out->assign(head, head + sizeof(BITMAPFILEHEADER));
        out->insert(out->end(), body, body + dib_size);
        ok = true;
      }
      GlobalUnlock(h);
    }
  }
  CloseClipboard();
  return ok;
}

}  // namespace

DeviceChannel::DeviceChannel(
    flutter::BinaryMessenger* messenger,
    HWND window,
    std::function<void(const std::string&)> on_theme_mode)
    : window_(window), on_theme_mode_(std::move(on_theme_mode)) {
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, "tw.dageng.ziwei/device",
      &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) { HandleCall(call, std::move(result)); });
}

DeviceChannel::~DeviceChannel() {
  if (channel_) channel_->SetMethodCallHandler(nullptr);
}

void DeviceChannel::HandleCall(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
  const std::string& method = call.method_name();

  if (method == "saveText") {
    const std::string name = ArgString(args, "name");
    const std::string text = ArgString(args, "text");
    std::wstring path;
    if (!PickSaveFile(window_, Utf8ToWide(name), &path)) {
      result->Success(flutter::EncodableValue(false));
      return;
    }
    if (!WriteAllBytes(path, text.data(), text.size())) {
      result->Error("io", "無法寫入檔案");
      return;
    }
    result->Success(flutter::EncodableValue(true));
    return;
  }

  if (method == "saveBytes") {
    const std::string name = ArgString(args, "name");
    const auto* bytes_val = Arg(args, "bytes");
    const auto* bytes =
        bytes_val == nullptr ? nullptr : std::get_if<std::vector<uint8_t>>(bytes_val);
    if (bytes == nullptr) {
      result->Error("args", "缺少檔案位元組資料");
      return;
    }
    std::wstring path;
    if (!PickSaveFile(window_, Utf8ToWide(name), &path)) {
      result->Success();
      return;
    }
    if (!WriteAllBytes(path, bytes->data(), bytes->size())) {
      result->Error("io", "無法寫入檔案");
      return;
    }
    result->Success(flutter::EncodableValue(WideToUtf8(path)));
    return;
  }

  if (method == "readBackup") {
    const bool is_csv = ArgBool(args, "csv", false);
    const std::wstring filter = is_csv
        ? MakeFilter(L"CSV 檔案 (*.csv)", L"*.csv")
        : MakeFilter(L"JSON 備份 (*.json)", L"*.json");
    std::wstring path;
    if (!PickOpenFile(window_, filter.c_str(), &path)) {
      result->Success();
      return;
    }
    std::vector<uint8_t> data;
    if (!ReadAllBytes(path, &data)) {
      result->Error("io", "無法讀取檔案");
      return;
    }
    std::string text(reinterpret_cast<const char*>(data.data()), data.size());
    result->Success(flutter::EncodableValue(text));
    return;
  }

  if (method == "readImage") {
    const std::wstring filter = MakeFilter(
        L"圖片 (*.png;*.jpg;*.jpeg;*.bmp;*.gif;*.webp)", L"*.png;*.jpg;*.jpeg;*.bmp;*.gif;*.webp");
    std::wstring path;
    if (!PickOpenFile(window_, filter.c_str(), &path)) {
      result->Success();
      return;
    }
    std::vector<uint8_t> data;
    if (!ReadAllBytes(path, &data)) {
      result->Error("io", "無法讀取圖片");
      return;
    }
    result->Success(flutter::EncodableValue(data));
    return;
  }

  if (method == "readClipboardImage") {
    std::vector<uint8_t> data;
    if (!ReadClipboardImage(window_, &data)) {
      result->Success();  // 剪貼簿沒有圖片
      return;
    }
    result->Success(flutter::EncodableValue(data));
    return;
  }

  if (method == "readXlsx") {
    const std::wstring filter = MakeFilter(L"Excel 活頁簿 (*.xlsx)", L"*.xlsx");
    std::wstring path;
    if (!PickOpenFile(window_, filter.c_str(), &path)) {
      result->Success();
      return;
    }
    std::vector<uint8_t> data;
    if (!ReadAllBytes(path, &data)) {
      result->Error("io", "無法讀取檔案");
      return;
    }
    result->Success(flutter::EncodableValue(data));
    return;
  }

  if (method == "openPath") {
    const std::wstring path = Utf8ToWide(ArgString(args, "path"));
    if (path.empty()) {
      result->Success(flutter::EncodableValue(false));
      return;
    }
    const bool reveal = ArgBool(args, "reveal", false);
    HINSTANCE res = nullptr;
    if (reveal) {
      const std::wstring params = L"/select,\"" + path + L"\"";
      res = ShellExecuteW(window_, L"open", L"explorer.exe", params.c_str(),
                          nullptr, SW_SHOWNORMAL);
    } else {
      res = ShellExecuteW(window_, L"open", path.c_str(), nullptr, nullptr,
                          SW_SHOWNORMAL);
    }
    result->Success(
        flutter::EncodableValue(reinterpret_cast<INT_PTR>(res) > 32));
    return;
  }

  // 語音生辰（Windows）：模擬按下 Win+H，開啟 Windows 內建的語音輸入，辨識結果直接打進目前有焦點的文字框
  if (method == "startVoiceTyping") {
    INPUT inputs[4] = {};
    for (auto& in : inputs) in.type = INPUT_KEYBOARD;
    inputs[0].ki.wVk = VK_LWIN;
    inputs[1].ki.wVk = 'H';
    inputs[2].ki.wVk = 'H';
    inputs[2].ki.dwFlags = KEYEVENTF_KEYUP;
    inputs[3].ki.wVk = VK_LWIN;
    inputs[3].ki.dwFlags = KEYEVENTF_KEYUP;
    const UINT sent = SendInput(4, inputs, sizeof(INPUT));
    result->Success(flutter::EncodableValue(sent == 4));
    return;
  }

  if (method == "chooseVideoFolder") {
    IFileOpenDialog* dlg = nullptr;
    HRESULT hr = CoCreateInstance(CLSID_FileOpenDialog, nullptr, CLSCTX_ALL,
                                  IID_IFileOpenDialog,
                                  reinterpret_cast<void**>(&dlg));
    if (FAILED(hr) || dlg == nullptr) {
      result->Success(flutter::EncodableValue(false));
      return;
    }
    DWORD opts = 0;
    dlg->GetOptions(&opts);
    dlg->SetOptions(opts | FOS_PICKFOLDERS | FOS_FORCEFILESYSTEM);
    dlg->SetTitle(L"選取課程影片資料夾");
    bool ok = false;
    if (SUCCEEDED(dlg->Show(window_))) {
      IShellItem* item = nullptr;
      if (SUCCEEDED(dlg->GetResult(&item)) && item != nullptr) {
        PWSTR folder_path = nullptr;
        if (SUCCEEDED(item->GetDisplayName(SIGDN_FILESYSPATH, &folder_path)) &&
            folder_path != nullptr) {
          WriteVideoReg(L"Folder", folder_path);
          CoTaskMemFree(folder_path);
          ok = true;
        }
        item->Release();
      }
    }
    dlg->Release();
    result->Success(flutter::EncodableValue(ok));
    return;
  }

  if (method == "chooseVideo") {
    int episode = 0;
    if (!ArgInt(args, "episode", &episode)) {
      result->Success(flutter::EncodableValue(false));
      return;
    }
    const std::wstring filter =
        MakeFilter(L"影片檔案 (*.mp4;*.mkv;*.mov;*.avi;*.webm)", L"*.mp4;*.mkv;*.mov;*.avi;*.webm");
    std::wstring path;
    if (!PickOpenFile(window_, filter.c_str(), &path)) {
      result->Success(flutter::EncodableValue(false));
      return;
    }
    wchar_t key[32];
    std::swprintf(key, 32, L"Ep_%d", episode);
    WriteVideoReg(key, path);
    result->Success(flutter::EncodableValue(true));
    return;
  }

  if (method == "playVideo") {
    int episode = 0;
    if (!ArgInt(args, "episode", &episode)) {
      result->Success(flutter::EncodableMap{
          {flutter::EncodableValue("played"), flutter::EncodableValue(false)}});
      return;
    }
    wchar_t key[32];
    std::swprintf(key, 32, L"Ep_%d", episode);
    std::wstring path;
    bool has_file = ReadVideoReg(key, &path) && FileExists(path);
    if (!has_file) {
      std::wstring folder;
      if (ReadVideoReg(L"Folder", &folder)) {
        has_file = FindEpisodeVideoInFolder(folder, episode, &path);
      }
    }
    if (!has_file) {
      result->Success(flutter::EncodableMap{
          {flutter::EncodableValue("played"), flutter::EncodableValue(false)}});
      return;
    }
    HINSTANCE res = ShellExecuteW(window_, L"open", path.c_str(), nullptr,
                                  nullptr, SW_SHOWNORMAL);
    const bool played = reinterpret_cast<INT_PTR>(res) > 32;
    result->Success(flutter::EncodableMap{
        {flutter::EncodableValue("played"), flutter::EncodableValue(played)}});
    return;
  }

  if (method == "timeZones") {
    IcuApi& icu = GetIcu();
    if (!icu.Load()) {
      result->Error("icu", "無法載入 Windows icu.dll");
      return;
    }
    int32_t status = 0;
    void* en = icu.ucal_openTimeZones(&status);
    if (status > 0 || en == nullptr) {
      result->Error("icu", "無法列舉系統時區");
      return;
    }
    flutter::EncodableList list;
    while (true) {
      int32_t len = 0;
      const char* zone = icu.uenum_next(en, &len, &status);
      if (status > 0 || zone == nullptr) break;
      list.emplace_back(std::string(zone, static_cast<size_t>(len)));
    }
    icu.uenum_close(en);
    result->Success(flutter::EncodableValue(std::move(list)));
    return;
  }

  if (method == "timeZoneOffset") {
    IcuApi& icu = GetIcu();
    if (!icu.Load()) {
      result->Error("icu", "無法載入 Windows icu.dll");
      return;
    }
    const std::wstring zone = Utf8ToWide(ArgString(args, "zone"));
    int year = 0, month = 0, day = 0, hour = 0, minute = 0;
    if (zone.empty() || !ArgInt(args, "year", &year) ||
        !ArgInt(args, "month", &month) || !ArgInt(args, "day", &day) ||
        !ArgInt(args, "hour", &hour) || !ArgInt(args, "minute", &minute)) {
      result->Error("args", "時區參數不完整");
      return;
    }
    constexpr int32_t kUcalGregorian = 1;
    constexpr int32_t kUcalZoneOffset = 15;
    constexpr int32_t kUcalDstOffset = 16;
    int32_t status = 0;
    void* cal = icu.ucal_open(zone.c_str(), static_cast<int32_t>(zone.size()),
                              nullptr, kUcalGregorian, &status);
    if (status > 0 || cal == nullptr) {
      if (cal != nullptr) icu.ucal_close(cal);
      result->Error("icu", "找不到指定時區");
      return;
    }
    icu.ucal_setDateTime(cal, year, month - 1, day, hour, minute, 0, &status);
    const int32_t zone_ms =
        status <= 0 ? icu.ucal_get(cal, kUcalZoneOffset, &status) : 0;
    const int32_t dst_ms =
        status <= 0 ? icu.ucal_get(cal, kUcalDstOffset, &status) : 0;
    icu.ucal_close(cal);
    if (status > 0) {
      result->Error("icu", "時區時差計算失敗");
      return;
    }
    const int32_t minutes = (zone_ms + dst_ms) / 60000;
    result->Success(flutter::EncodableValue(minutes));
    return;
  }

  if (method == "setWindowTheme") {
    const std::string mode = ArgString(args, "mode");
    if (on_theme_mode_) {
      on_theme_mode_(mode);
    }
    result->Success();
    return;
  }

  if (method == "biometricAvailable" || method == "biometricAuth") {
    result->Success(flutter::EncodableValue(false));
    return;
  }

  result->NotImplemented();
}
