#ifndef RUNNER_SECRETS_CHANNEL_H_
#define RUNNER_SECRETS_CHANNEL_H_
#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <memory>

class SecretsChannel {
 public:
  explicit SecretsChannel(flutter::BinaryMessenger* messenger);
  ~SecretsChannel();
 private:
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
};
#endif
