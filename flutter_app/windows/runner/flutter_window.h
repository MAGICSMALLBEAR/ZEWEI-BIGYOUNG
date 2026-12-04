#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>

#include <memory>

#include "audio_channel.h"
#include "daily_tray_channel.h"
#include "device_channel.h"
#include "tts_channel.h"
#include "secrets_channel.h"
#include "win32_window.h"

// A window that does nothing but host a Flutter view.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  // Text-to-speech channel (SAPI), credentials, and desktop device services.
  std::unique_ptr<TtsChannel> tts_;
  std::unique_ptr<SecretsChannel> secrets_;
  std::unique_ptr<DeviceChannel> device_;
  // 每日流日系統匣（N9）
  std::unique_ptr<DailyTrayChannel> daily_;
  // 講解錄音與播放通道（N10）
  std::unique_ptr<AudioChannel> audio_;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
