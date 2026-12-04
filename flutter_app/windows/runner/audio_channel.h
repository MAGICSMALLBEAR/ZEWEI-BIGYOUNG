#ifndef RUNNER_AUDIO_CHANNEL_H_
#define RUNNER_AUDIO_CHANNEL_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>
#include <mmsystem.h>

#include <atomic>
#include <cstdint>
#include <memory>
#include <string>
#include <thread>
#include <vector>

// 講解錄音與播放通道 tw.dageng.ziwei/audio：
// 錄音使用 waveIn（16kHz 16-bit 單聲道 WAV），播放使用 MCI（支援 WAV／M4A）。
class AudioChannel {
 public:
  explicit AudioChannel(flutter::BinaryMessenger* messenger);
  ~AudioChannel();

 private:
  void HandleCall(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  bool StartRecording(const std::string& path, int64_t max_duration_ms,
                      std::string* error_out);
  std::pair<std::string, int64_t> StopRecording();
  void StopPlayback();

  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;

  // 錄音狀態
  HWAVEIN wave_in_ = nullptr;
  HANDLE wave_event_ = nullptr;
  HANDLE rec_file_ = INVALID_HANDLE_VALUE;
  std::thread rec_thread_;
  std::atomic<bool> rec_stop_{false};
  std::string rec_path_;
  int64_t rec_max_ms_ = 3600000;
  ULONGLONG rec_start_tick_ = 0;
  uint32_t rec_data_bytes_ = 0;
  std::vector<WAVEHDR> wave_hdrs_;
  std::vector<std::vector<char>> wave_bufs_;

  // 播放狀態
  bool playback_open_ = false;
  bool playback_playing_ = false;
  int64_t playback_duration_ms_ = 0;
};

#endif  // RUNNER_AUDIO_CHANNEL_H_
