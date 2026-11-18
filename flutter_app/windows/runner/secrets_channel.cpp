#include "secrets_channel.h"
#include <windows.h>
#include <wincred.h>
#include <flutter/standard_method_codec.h>
#include <string>
#include <variant>

namespace {
constexpr wchar_t kTarget[] = L"tw.dageng.ziwei/credentials";
}

SecretsChannel::SecretsChannel(flutter::BinaryMessenger* messenger) {
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, "tw.dageng.ziwei/secrets", &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler([](const auto& call, auto result) {
    if (call.method_name() == "read") {
      PCREDENTIALW credential = nullptr;
      if (!CredReadW(kTarget, CRED_TYPE_GENERIC, 0, &credential)) {
        if (GetLastError() == ERROR_NOT_FOUND) { result->Success(); }
        else { result->Error("credentials", "Unable to read Windows Credential Manager"); }
        return;
      }
      const std::string value(reinterpret_cast<const char*>(credential->CredentialBlob),
                              credential->CredentialBlobSize);
      CredFree(credential);
      result->Success(flutter::EncodableValue(value));
    } else if (call.method_name() == "write") {
      const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
      if (args == nullptr) { result->Error("credentials", "Invalid arguments"); return; }
      auto it = args->find(flutter::EncodableValue("value"));
      const auto* value = it == args->end() ? nullptr : std::get_if<std::string>(&it->second);
      if (value == nullptr || value->size() > CRED_MAX_CREDENTIAL_BLOB_SIZE) {
        result->Error("credentials", "Credential data is too large or invalid"); return;
      }
      CREDENTIALW credential{};
      credential.Type = CRED_TYPE_GENERIC;
      credential.TargetName = const_cast<LPWSTR>(kTarget);
      credential.UserName = const_cast<LPWSTR>(L"ziwei");
      credential.Persist = CRED_PERSIST_LOCAL_MACHINE;
      credential.CredentialBlobSize = static_cast<DWORD>(value->size());
      credential.CredentialBlob = reinterpret_cast<LPBYTE>(const_cast<char*>(value->data()));
      if (CredWriteW(&credential, 0)) { result->Success(); }
      else { result->Error("credentials", "Unable to save Windows Credential Manager"); }
    } else { result->NotImplemented(); }
  });
}

SecretsChannel::~SecretsChannel() {
  channel_->SetMethodCallHandler(nullptr);
}
