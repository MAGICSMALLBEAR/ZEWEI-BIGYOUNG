#include "tts_channel.h"

#include <flutter/standard_method_codec.h>

#include <algorithm>
#include <cmath>
#include <variant>

namespace {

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

const flutter::EncodableValue* Arg(const flutter::EncodableMap* map,
                                   const char* key) {
  if (map == nullptr) return nullptr;
  auto it = map->find(flutter::EncodableValue(std::string(key)));
  return it == map->end() ? nullptr : &it->second;
}

}  // namespace

TtsChannel::TtsChannel(flutter::BinaryMessenger* messenger, HWND window)
    : window_(window) {
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, "tw.dageng.ziwei/tts",
      &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) { HandleCall(call, std::move(result)); });
}

TtsChannel::~TtsChannel() {
  if (channel_) channel_->SetMethodCallHandler(nullptr);
  if (voice_ != nullptr) {
    voice_->Speak(nullptr, static_cast<DWORD>(SPF_PURGEBEFORESPEAK), nullptr);
    voice_->Release();
    voice_ = nullptr;
  }
}

bool TtsChannel::EnsureVoice() {
  if (voice_ != nullptr) return true;
  const HRESULT hr = CoCreateInstance(CLSID_SpVoice, nullptr, CLSCTX_ALL,
                                      IID_ISpVoice,
                                      reinterpret_cast<void**>(&voice_));
  if (FAILED(hr) || voice_ == nullptr) {
    voice_ = nullptr;
    return false;
  }
  voice_->SetNotifyWindowMessage(window_, kMessage, 0, 0);
  const ULONGLONG interest = SPFEI(SPEI_END_INPUT_STREAM);
  voice_->SetInterest(interest, interest);
  has_chinese_ = SelectChineseVoice();
  return true;
}

// 依序找繁體中文（台灣 404、香港 C04）、簡體中文（804）語音；
// 先找桌面版 SAPI 語音，再找 Windows 10/11 內建的 OneCore 語音。
bool TtsChannel::SelectChineseVoice() {
  const wchar_t* categories[] = {
      SPCAT_VOICES,
      L"HKEY_LOCAL_MACHINE\\SOFTWARE\\Microsoft\\Speech_OneCore\\Voices"};
  const wchar_t* languages[] = {L"Language=404", L"Language=C04",
                                L"Language=804"};
  for (const wchar_t* language : languages) {
    for (const wchar_t* id : categories) {
      ISpObjectTokenCategory* category = nullptr;
      if (FAILED(CoCreateInstance(CLSID_SpObjectTokenCategory, nullptr,
                                  CLSCTX_ALL, IID_ISpObjectTokenCategory,
                                  reinterpret_cast<void**>(&category))) ||
          category == nullptr) {
        continue;
      }
      bool found = false;
      IEnumSpObjectTokens* tokens = nullptr;
      if (SUCCEEDED(category->SetId(id, FALSE)) &&
          SUCCEEDED(category->EnumTokens(language, nullptr, &tokens)) &&
          tokens != nullptr) {
        ISpObjectToken* token = nullptr;
        if (tokens->Next(1, &token, nullptr) == S_OK && token != nullptr) {
          found = SUCCEEDED(voice_->SetVoice(token));
          token->Release();
        }
        tokens->Release();
      }
      category->Release();
      if (found) return true;
    }
  }
  return false;
}

void TtsChannel::HandleCall(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
  if (call.method_name() == "speak") {
    if (!EnsureVoice()) {
      result->Error("tts", "此電腦沒有可用的 Windows 語音引擎");
      return;
    }
    if (!has_chinese_) has_chinese_ = SelectChineseVoice();
    if (!has_chinese_) {
      result->Error("tts_lang",
                    "此電腦未安裝中文語音，請到「設定 → 時間與語言 → 語音」"
                    "新增中文（台灣）語音");
      return;
    }
    std::string text;
    if (const auto* v = Arg(args, "text")) {
      if (const auto* s = std::get_if<std::string>(v)) text = *s;
    }
    double rate = 1.0;
    if (const auto* v = Arg(args, "rate")) {
      if (const auto* d = std::get_if<double>(v)) rate = *d;
    }
    const std::wstring wide = Utf8ToWide(text);
    if (wide.empty()) {
      result->Success(flutter::EncodableValue(false));
      return;
    }
    // SAPI 語速 -10～10；0.8 慢 → -2、1.0 → 0、1.25 快 → +3
    const long sapi_rate =
        std::clamp(std::lround((rate - 1.0) * 10.0), -10L, 10L);
    voice_->SetRate(sapi_rate);
    ULONG stream = 0;
    const HRESULT hr = voice_->Speak(
        wide.c_str(),
        static_cast<DWORD>(SPF_ASYNC | SPF_PURGEBEFORESPEAK | SPF_IS_NOT_XML),
        &stream);
    if (FAILED(hr)) {
      current_stream_ = 0;
      result->Error("tts", "語音朗讀失敗");
      return;
    }
    current_stream_ = stream;
    result->Success(flutter::EncodableValue(true));
  } else if (call.method_name() == "stop") {
    current_stream_ = 0;
    if (voice_ != nullptr) {
      voice_->Speak(nullptr,
                    static_cast<DWORD>(SPF_ASYNC | SPF_PURGEBEFORESPEAK),
                    nullptr);
    }
    result->Success(flutter::EncodableValue(true));
  } else {
    result->NotImplemented();
  }
}

bool TtsChannel::HandleMessage(UINT message) {
  if (message != kMessage) return false;
  if (voice_ == nullptr) return true;
  SPEVENT event;
  ULONG fetched = 0;
  while (voice_->GetEvents(1, &event, &fetched) == S_OK && fetched == 1) {
    // 只回報目前這段朗讀結束；被新朗讀取代的舊段不回報
    if (event.eEventId == SPEI_END_INPUT_STREAM && current_stream_ != 0 &&
        event.ulStreamNum == current_stream_) {
      current_stream_ = 0;
      channel_->InvokeMethod("onDone", nullptr);
    }
    if (event.elParamType == SPET_LPARAM_IS_OBJECT ||
        event.elParamType == SPET_LPARAM_IS_TOKEN) {
      reinterpret_cast<IUnknown*>(event.lParam)->Release();
    } else if (event.elParamType == SPET_LPARAM_IS_POINTER ||
               event.elParamType == SPET_LPARAM_IS_STRING) {
      CoTaskMemFree(reinterpret_cast<void*>(event.lParam));
    }
  }
  return true;
}
