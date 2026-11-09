#ifndef RUNNER_TTS_CHANNEL_H_
#define RUNNER_TTS_CHANNEL_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>
#include <sapi.h>

#include <memory>
#include <string>

// 語音朗讀通道 tw.dageng.ziwei/tts：以 Windows SAPI 5 實作，
// 與 Android（TextToSpeech）、iOS（AVSpeechSynthesizer）相同的 speak / stop / onDone 介面。
class TtsChannel {
 public:
  // SAPI 透過這個視窗訊息通知朗讀事件
  static constexpr UINT kMessage = WM_APP + 0x51;

  TtsChannel(flutter::BinaryMessenger* messenger, HWND window);
  ~TtsChannel();

  // 處理 SAPI 事件訊息；回傳 true 表示已處理
  bool HandleMessage(UINT message);

 private:
  void HandleCall(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);
  bool EnsureVoice();
  bool SelectChineseVoice();

  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  HWND window_;
  ISpVoice* voice_ = nullptr;
  bool has_chinese_ = false;
  ULONG current_stream_ = 0;
};

#endif  // RUNNER_TTS_CHANNEL_H_
