#ifndef RUNNER_DEVICE_CHANNEL_H_
#define RUNNER_DEVICE_CHANNEL_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>

#include <functional>
#include <memory>
#include <string>

class DeviceChannel {
 public:
  DeviceChannel(flutter::BinaryMessenger* messenger,
                HWND window,
                std::function<void(const std::string&)> on_theme_mode);
  ~DeviceChannel();

 private:
  void HandleCall(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  HWND window_ = nullptr;
  std::function<void(const std::string&)> on_theme_mode_;
};

#endif  // RUNNER_DEVICE_CHANNEL_H_
