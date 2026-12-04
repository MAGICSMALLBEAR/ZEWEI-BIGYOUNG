#include "audio_channel.h"

#include <flutter/standard_method_codec.h>

#include <algorithm>
#include <cstring>
#include <filesystem>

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

std::string StringArg(const flutter::EncodableMap* map, const char* key) {
  const auto* v = Arg(map, key);
  if (v == nullptr) return std::string();
  if (const auto* s = std::get_if<std::string>(v)) return *s;
  return std::string();
}

int64_t IntArg(const flutter::EncodableMap* map, const char* key,
               int64_t fallback) {
  const auto* v = Arg(map, key);
  if (v == nullptr) return fallback;
  if (const auto* i32 = std::get_if<int32_t>(v)) return *i32;
  if (const auto* i64 = std::get_if<int64_t>(v)) return *i64;
  if (const auto* d = std::get_if<double>(v)) return static_cast<int64_t>(*d);
  return fallback;
}

void WriteLe16(uint8_t* dst, uint16_t v) {
  dst[0] = static_cast<uint8_t>(v & 0xFF);
  dst[1] = static_cast<uint8_t>((v >> 8) & 0xFF);
}

void WriteLe32(uint8_t* dst, uint32_t v) {
  dst[0] = static_cast<uint8_t>(v & 0xFF);
  dst[1] = static_cast<uint8_t>((v >> 8) & 0xFF);
  dst[2] = static_cast<uint8_t>((v >> 16) & 0xFF);
  dst[3] = static_cast<uint8_t>((v >> 24) & 0xFF);
}

void WriteWavHeader(HANDLE file, uint32_t data_bytes) {
  uint8_t hdr[44] = {};
  std::memcpy(hdr + 0, "RIFF", 4);
  WriteLe32(hdr + 4, 36 + data_bytes);
  std::memcpy(hdr + 8, "WAVE", 4);
  std::memcpy(hdr + 12, "fmt ", 4);
  WriteLe32(hdr + 16, 16);
  WriteLe16(hdr + 20, 1);       // PCM
  WriteLe16(hdr + 22, 1);       // 單聲道
  WriteLe32(hdr + 24, 16000);   // 取樣率 16 kHz
  WriteLe32(hdr + 28, 32000);   // Byte rate
  WriteLe16(hdr + 32, 2);       // Block align
  WriteLe16(hdr + 34, 16);      // Bits per sample
  std::memcpy(hdr + 36, "data", 4);
  WriteLe32(hdr + 40, data_bytes);

  LARGE_INTEGER zero = {};
  SetFilePointerEx(file, zero, nullptr, FILE_BEGIN);
  DWORD written = 0;
  WriteFile(file, hdr, sizeof(hdr), &written, nullptr);
}

bool MciCmd(const std::wstring& cmd, std::wstring* out = nullptr) {
  wchar_t buf[256] = {};
  const MCIERROR err =
      mciSendStringW(cmd.c_str(), out != nullptr ? buf : nullptr,
                     out != nullptr ? 256 : 0, nullptr);
  if (err != 0) return false;
  if (out != nullptr) *out = buf;
  return true;
}

}  // namespace

AudioChannel::AudioChannel(flutter::BinaryMessenger* messenger) {
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, "tw.dageng.ziwei/audio",
      &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) { HandleCall(call, std::move(result)); });
}

AudioChannel::~AudioChannel() {
  if (channel_) channel_->SetMethodCallHandler(nullptr);
  StopRecording();
  StopPlayback();
}

void AudioChannel::HandleCall(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
  const auto& method = call.method_name();

  if (method == "startRecording") {
    const std::string path = StringArg(args, "path");
    const int64_t max_ms =
        std::clamp<int64_t>(IntArg(args, "maxDurationMs", 3600000), 1000, 3600000);
    if (path.empty()) {
      result->Error("audio", "缺少錄音輸出路徑");
      return;
    }
    std::string err;
    if (!StartRecording(path, max_ms, &err)) {
      flutter::EncodableMap out;
      out[flutter::EncodableValue("ok")] = flutter::EncodableValue(false);
      out[flutter::EncodableValue("reason")] = flutter::EncodableValue(err);
      result->Success(flutter::EncodableValue(out));
      return;
    }
    flutter::EncodableMap out;
    out[flutter::EncodableValue("ok")] = flutter::EncodableValue(true);
    out[flutter::EncodableValue("mimeType")] = flutter::EncodableValue("audio/wav");
    out[flutter::EncodableValue("ext")] = flutter::EncodableValue("wav");
    result->Success(flutter::EncodableValue(out));
    return;
  }

  if (method == "stopRecording") {
    const auto [path, dur] = StopRecording();
    flutter::EncodableMap out;
    out[flutter::EncodableValue("path")] = flutter::EncodableValue(path);
    out[flutter::EncodableValue("durationMs")] =
        flutter::EncodableValue(static_cast<int32_t>(dur));
    result->Success(flutter::EncodableValue(out));
    return;
  }

  if (method == "startPlayback") {
    const std::string path = StringArg(args, "path");
    const std::wstring wpath = Utf8ToWide(path);
    if (wpath.empty() || !std::filesystem::exists(std::filesystem::path(wpath))) {
      flutter::EncodableMap out;
      out[flutter::EncodableValue("ok")] = flutter::EncodableValue(false);
      out[flutter::EncodableValue("reason")] = flutter::EncodableValue("找不到音訊檔案");
      result->Success(flutter::EncodableValue(out));
      return;
    }
    StopPlayback();
    if (!MciCmd(L"open \"" + wpath + L"\" alias ziwei_audio")) {
      flutter::EncodableMap out;
      out[flutter::EncodableValue("ok")] = flutter::EncodableValue(false);
      out[flutter::EncodableValue("reason")] = flutter::EncodableValue("無法開啟音訊檔案");
      result->Success(flutter::EncodableValue(out));
      return;
    }
    playback_open_ = true;
    MciCmd(L"set ziwei_audio time format milliseconds");
    std::wstring len_str;
    if (MciCmd(L"status ziwei_audio length", &len_str) && !len_str.empty()) {
      playback_duration_ms_ = _wtoi64(len_str.c_str());
    }
    playback_playing_ = MciCmd(L"play ziwei_audio from 0");
    flutter::EncodableMap out;
    out[flutter::EncodableValue("ok")] = flutter::EncodableValue(playback_playing_);
    out[flutter::EncodableValue("durationMs")] =
        flutter::EncodableValue(static_cast<int32_t>(playback_duration_ms_));
    result->Success(flutter::EncodableValue(out));
    return;
  }

  if (method == "pausePlayback") {
    if (playback_open_) {
      MciCmd(L"pause ziwei_audio");
      playback_playing_ = false;
    }
    result->Success();
    return;
  }

  if (method == "resumePlayback") {
    if (playback_open_) {
      playback_playing_ = MciCmd(L"resume ziwei_audio");
    }
    result->Success();
    return;
  }

  if (method == "seekPlayback") {
    const int64_t pos = std::clamp<int64_t>(IntArg(args, "positionMs", 0), 0,
                                            playback_duration_ms_ > 0 ? playback_duration_ms_ : 3600000);
    if (playback_open_) {
      if (playback_playing_) {
        MciCmd(L"play ziwei_audio from " + std::to_wstring(pos));
      } else {
        MciCmd(L"seek ziwei_audio to " + std::to_wstring(pos));
      }
    }
    result->Success();
    return;
  }

  if (method == "stopPlayback") {
    StopPlayback();
    result->Success();
    return;
  }

  if (method == "getPlaybackPosition") {
    int64_t pos = 0;
    bool playing = false;
    if (playback_open_) {
      std::wstring pos_str, mode_str;
      if (MciCmd(L"status ziwei_audio position", &pos_str) && !pos_str.empty()) {
        pos = _wtoi64(pos_str.c_str());
      }
      if (MciCmd(L"status ziwei_audio mode", &mode_str)) {
        playing = (mode_str == L"playing");
        playback_playing_ = playing;
      }
    }
    flutter::EncodableMap out;
    out[flutter::EncodableValue("positionMs")] =
        flutter::EncodableValue(static_cast<int32_t>(pos));
    out[flutter::EncodableValue("durationMs")] =
        flutter::EncodableValue(static_cast<int32_t>(playback_duration_ms_));
    out[flutter::EncodableValue("playing")] = flutter::EncodableValue(playing);
    result->Success(flutter::EncodableValue(out));
    return;
  }

  result->NotImplemented();
}

bool AudioChannel::StartRecording(const std::string& path,
                                  int64_t max_duration_ms,
                                  std::string* error_out) {
  StopRecording();

  const std::wstring wpath = Utf8ToWide(path);
  std::error_code ec;
  std::filesystem::create_directories(std::filesystem::path(wpath).parent_path(), ec);

  HANDLE hf = CreateFileW(wpath.c_str(), GENERIC_WRITE, FILE_SHARE_READ, nullptr,
                          CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (hf == INVALID_HANDLE_VALUE) {
    if (error_out) *error_out = "無法建立錄音檔案";
    return false;
  }
  WriteWavHeader(hf, 0);

  HANDLE ev = CreateEventW(nullptr, FALSE, FALSE, nullptr);
  if (ev == nullptr) {
    CloseHandle(hf);
    if (error_out) *error_out = "無法建立音訊同步事件";
    return false;
  }

  WAVEFORMATEX fmt = {};
  fmt.wFormatTag = WAVE_FORMAT_PCM;
  fmt.nChannels = 1;
  fmt.nSamplesPerSec = 16000;
  fmt.wBitsPerSample = 16;
  fmt.nBlockAlign = 2;
  fmt.nAvgBytesPerSec = 32000;

  HWAVEIN hwi = nullptr;
  const MMRESULT open_res =
      waveInOpen(&hwi, WAVE_MAPPER, &fmt, reinterpret_cast<DWORD_PTR>(ev), 0,
                 CALLBACK_EVENT);
  if (open_res != MMSYSERR_NOERROR || hwi == nullptr) {
    CloseHandle(ev);
    CloseHandle(hf);
    if (error_out) *error_out = "找不到可用的麥克風或沒有錄音權限";
    return false;
  }

  constexpr size_t kNumBufs = 4;
  constexpr DWORD kBufBytes = 3200;  // 100 ms
  wave_hdrs_.assign(kNumBufs, WAVEHDR{});
  wave_bufs_.assign(kNumBufs, std::vector<char>(kBufBytes, 0));
  for (size_t i = 0; i < kNumBufs; i++) {
    wave_hdrs_[i].lpData = wave_bufs_[i].data();
    wave_hdrs_[i].dwBufferLength = kBufBytes;
    waveInPrepareHeader(hwi, &wave_hdrs_[i], sizeof(WAVEHDR));
    waveInAddBuffer(hwi, &wave_hdrs_[i], sizeof(WAVEHDR));
  }

  if (waveInStart(hwi) != MMSYSERR_NOERROR) {
    waveInReset(hwi);
    for (auto& hdr : wave_hdrs_) {
      waveInUnprepareHeader(hwi, &hdr, sizeof(WAVEHDR));
    }
    waveInClose(hwi);
    CloseHandle(ev);
    CloseHandle(hf);
    wave_hdrs_.clear();
    wave_bufs_.clear();
    if (error_out) *error_out = "無法啟動麥克風錄音";
    return false;
  }

  wave_in_ = hwi;
  wave_event_ = ev;
  rec_file_ = hf;
  rec_path_ = path;
  rec_max_ms_ = max_duration_ms;
  rec_start_tick_ = GetTickCount64();
  rec_data_bytes_ = 0;
  rec_stop_.store(false);

  rec_thread_ = std::thread([this]() {
    while (!rec_stop_.load()) {
      WaitForSingleObject(wave_event_, 100);
      for (auto& hdr : wave_hdrs_) {
        if ((hdr.dwFlags & WHDR_DONE) != 0) {
          if (hdr.dwBytesRecorded > 0 && rec_file_ != INVALID_HANDLE_VALUE) {
            DWORD written = 0;
            WriteFile(rec_file_, hdr.lpData, hdr.dwBytesRecorded, &written, nullptr);
            rec_data_bytes_ += written;
          }
          if (!rec_stop_.load()) {
            hdr.dwFlags &= ~WHDR_DONE;
            hdr.dwBytesRecorded = 0;
            waveInAddBuffer(wave_in_, &hdr, sizeof(WAVEHDR));
          }
        }
      }
      if (static_cast<int64_t>(GetTickCount64() - rec_start_tick_) >= rec_max_ms_) {
        rec_stop_.store(true);
      }
    }
  });
  return true;
}

std::pair<std::string, int64_t> AudioChannel::StopRecording() {
  if (wave_in_ == nullptr && rec_file_ == INVALID_HANDLE_VALUE) {
    return {std::string(), 0};
  }
  rec_stop_.store(true);
  if (wave_event_ != nullptr) SetEvent(wave_event_);
  if (rec_thread_.joinable()) rec_thread_.join();

  if (wave_in_ != nullptr) {
    waveInStop(wave_in_);
    waveInReset(wave_in_);
    for (auto& hdr : wave_hdrs_) {
      if ((hdr.dwFlags & WHDR_DONE) != 0 && hdr.dwBytesRecorded > 0 &&
          rec_file_ != INVALID_HANDLE_VALUE) {
        DWORD written = 0;
        WriteFile(rec_file_, hdr.lpData, hdr.dwBytesRecorded, &written, nullptr);
        rec_data_bytes_ += written;
      }
      waveInUnprepareHeader(wave_in_, &hdr, sizeof(WAVEHDR));
    }
    waveInClose(wave_in_);
    wave_in_ = nullptr;
  }
  wave_hdrs_.clear();
  wave_bufs_.clear();

  if (wave_event_ != nullptr) {
    CloseHandle(wave_event_);
    wave_event_ = nullptr;
  }
  if (rec_file_ != INVALID_HANDLE_VALUE) {
    WriteWavHeader(rec_file_, rec_data_bytes_);
    CloseHandle(rec_file_);
    rec_file_ = INVALID_HANDLE_VALUE;
  }
  const int64_t dur =
      rec_start_tick_ > 0 ? static_cast<int64_t>(GetTickCount64() - rec_start_tick_) : 0;
  const std::string out_path = rec_path_;
  rec_path_.clear();
  rec_start_tick_ = 0;
  rec_data_bytes_ = 0;
  return {out_path, dur};
}

void AudioChannel::StopPlayback() {
  if (playback_open_) {
    MciCmd(L"stop ziwei_audio");
    MciCmd(L"close ziwei_audio");
    playback_open_ = false;
  }
  playback_playing_ = false;
  playback_duration_ms_ = 0;
}
