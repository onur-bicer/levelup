#include "flutter_window.h"

#include <flutter/standard_method_codec.h>

#include <mmsystem.h>
#include <optional>
#include <string>

#pragma comment(lib, "winmm.lib")

#include "flutter/generated_plugin_registrant.h"

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());

  window_channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), "levelup/window",
      &flutter::StandardMethodCodec::GetInstance());
  window_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
        HWND hwnd = GetHandle();
        const std::string& m = call.method_name();
        if (m == "minimize") {
          ShowWindow(hwnd, SW_MINIMIZE);
        } else if (m == "toggleMaximize") {
          ShowWindow(hwnd, IsZoomed(hwnd) ? SW_RESTORE : SW_MAXIMIZE);
        } else if (m == "close") {
          PostMessage(hwnd, WM_CLOSE, 0, 0);
        } else if (m == "show") {
          // Tepsiden ya da bildirime tıklanınca öne getir.
          if (IsIconic(hwnd) || !IsWindowVisible(hwnd)) ShowWindow(hwnd, SW_RESTORE);
          ShowWindow(hwnd, SW_SHOW);
          SetForegroundWindow(hwnd);
        } else if (m == "setCloseToTray") {
          const auto* v = std::get_if<bool>(call.arguments());
          close_to_tray_ = v != nullptr && *v;
        } else if (m == "quit") {
          quitting_ = true;
          PostMessage(hwnd, WM_CLOSE, 0, 0);
        } else if (m == "playSound") {
          // Kısa bir sesi (.wav ya da .mp3) arka planda çalar: kalkış/iniş sesi, kâğıt yırtılması.
          if (const auto* p = std::get_if<std::string>(call.arguments())) {
            const int len = MultiByteToWideChar(CP_UTF8, 0, p->c_str(), -1, nullptr, 0);
            std::wstring w(len, L'\0');
            MultiByteToWideChar(CP_UTF8, 0, p->c_str(), -1, w.data(), len);
            const std::wstring path(w.c_str());
            if (path.size() > 4 && _wcsicmp(path.c_str() + path.size() - 4, L".mp3") == 0) {
              // mp3: Windows MCI ile (ek kitaplık gerekmez). Önceki çalanı kapatır.
              mciSendStringW(L"close lvsound", nullptr, 0, nullptr);
              const std::wstring open = L"open \"" + path + L"\" type mpegvideo alias lvsound";
              if (mciSendStringW(open.c_str(), nullptr, 0, nullptr) == 0) {
                mciSendStringW(L"play lvsound", nullptr, 0, nullptr);
              }
            } else {
              PlaySoundW(path.c_str(), nullptr, SND_FILENAME | SND_ASYNC | SND_NODEFAULT);
            }
          }
        } else if (m == "loopStart") {
          // Kesintisiz döngü (kabin uğultusu): ayrı MCI takma adı, diğer seslerle aynı anda çalar.
          if (const auto* args = std::get_if<flutter::EncodableMap>(call.arguments())) {
            const auto pit = args->find(flutter::EncodableValue("path"));
            const auto vit = args->find(flutter::EncodableValue("volume"));
            if (pit != args->end()) {
              const auto& p = std::get<std::string>(pit->second);
              const int len = MultiByteToWideChar(CP_UTF8, 0, p.c_str(), -1, nullptr, 0);
              std::wstring w(len, L'\0');
              MultiByteToWideChar(CP_UTF8, 0, p.c_str(), -1, w.data(), len);
              const std::wstring path(w.c_str());
              mciSendStringW(L"close lvloop", nullptr, 0, nullptr);
              const std::wstring open = L"open \"" + path + L"\" type mpegvideo alias lvloop";
              if (mciSendStringW(open.c_str(), nullptr, 0, nullptr) == 0) {
                const int vol = vit != args->end() ? std::get<int32_t>(vit->second) : 500;
                const std::wstring sv = L"setaudio lvloop volume to " + std::to_wstring(vol);
                mciSendStringW(sv.c_str(), nullptr, 0, nullptr);
                mciSendStringW(L"play lvloop repeat", nullptr, 0, nullptr);
              }
            }
          }
        } else if (m == "loopVolume") {
          if (const auto* v = std::get_if<int32_t>(call.arguments())) {
            const std::wstring sv = L"setaudio lvloop volume to " + std::to_wstring(*v);
            mciSendStringW(sv.c_str(), nullptr, 0, nullptr);
          }
        } else if (m == "loopStop") {
          mciSendStringW(L"close lvloop", nullptr, 0, nullptr);
        } else if (m == "isMaximized") {
          result->Success(flutter::EncodableValue(IsZoomed(hwnd) != 0));
          return;
        } else {
          result->NotImplemented();
          return;
        }
        result->Success();
      });
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
    case WM_CLOSE:
      if (close_to_tray_ && !quitting_) {
        ShowWindow(hwnd, SW_HIDE);
        return 0;
      }
      break;
    case WM_SIZE:
      // Büyüt/geri al simgesi doğru kalsın.
      if (window_channel_) {
        window_channel_->InvokeMethod(
            "maximized", std::make_unique<flutter::EncodableValue>(IsZoomed(hwnd) != 0));
      }
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
