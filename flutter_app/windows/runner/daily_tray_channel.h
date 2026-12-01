#ifndef RUNNER_DAILY_TRAY_CHANNEL_H_
#define RUNNER_DAILY_TRAY_CHANNEL_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>

#include <memory>
#include <string>
#include <vector>

// Windows 的每日流日（N9）：與 Android DailyFortune.kt、iOS AppDelegate 同一條
// tw.dageng.ziwei/daily 通道。Dart 端預先算好每天的標題與內容（daily_brief.dart），
// 這裡在系統匣顯示今天的流日、到時間跳 Windows 通知；可選擇關閉視窗時留在系統匣。
class DailyTrayChannel {
 public:
  DailyTrayChannel(flutter::BinaryMessenger* messenger, HWND window);
  ~DailyTrayChannel();

  // 處理系統匣、計時器與關閉視窗訊息；回傳 true 表示已處理
  bool HandleMessage(UINT message, WPARAM wparam, LPARAM lparam);

 private:
  struct Entry {
    std::string date;  // YYYY-MM-DD
    std::wstring title;
    std::wstring body;
  };
  struct Followup {
    std::string date;
    std::wstring title;
    std::wstring body;
  };

  void HandleCall(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  const Entry* Today() const;
  void UpdateTray();
  void RemoveTray();
  void ShowBalloon(const std::wstring& title, const std::wstring& body);
  void ShowMenu();
  void ShowMainWindow();
  void Tick();
  void SaveKeepInTray() const;

  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  HWND window_ = nullptr;
  UINT taskbar_created_ = 0;
  bool tray_added_ = false;
  bool keep_in_tray_ = false;
  bool notify_ = false;
  int hour_ = 7;
  int minute_ = 30;
  std::wstring name_;
  std::vector<Entry> entries_;
  bool followups_on_ = false;
  int followup_hour_ = 9;
  int followup_minute_ = 0;
  std::vector<Followup> followups_;
  std::string notified_date_;
  std::string followup_notified_date_;
  std::string shown_date_;
};

#endif  // RUNNER_DAILY_TRAY_CHANNEL_H_
