// Copyright (C) 2004-2026 Robert Griebl
// SPDX-License-Identifier: GPL-3.0-only

#include <QtCore/QThreadPool>
#include <QtCore/QCoreApplication>

#if defined(BS_BACKEND)
#  include "backend/backendapplication.h"
using BSApplicationType = BackendApplication;
#elif defined(BS_DESKTOP)
#  include "desktop/desktopapplication.h"
using BSApplicationType = DesktopApplication;
#elif defined(BS_MOBILE)
#  include "mobile/mobileapplication.h"
using BSApplicationType = MobileApplication;
#endif

#if defined(BS_LIBSTDCPP_USES_TBB)
#  include <oneapi/tbb/global_control.h>
#endif

#if defined(Q_OS_WINDOWS) && defined(_MSC_VER) && !defined(BS_BACKEND)
#  include <cwchar>
#  include <windows.h>
#  include "utility/utility.h"

static void warnAboutOutdatedCrt()
{
    // This should not happen (the installers make sure), but if the user replaces the DLL in
    // System32 or did not reboot as requested by the installer, we at least want to warn them.
    // Google for "std::mutex constexpr constructor crash".
    const auto [major, minor] = Utility::Windows::crtVersion();
    const int majorReq = 14;
    const int minorReq = _MSC_VER - 1900;

    if ((major == 0) || (major > majorReq) || ((major == majorReq) && (minor >= minorReq)))
        return;

    wchar_t text[768];
    std::swprintf(text, sizeof(text) / sizeof(*text),
                  L"The Microsoft Visual C++ runtime installed on this system is version "
                  L"%d.%d, but BrickStore needs %d.%d or newer.\n\n"
                  L"Another program has replaced msvcp140.dll in your Windows system directory "
                  L"with an older copy or you did not reboot as requested by the installer.\n\n"
                  L"BrickStore will start, but expect it to crash at random until this is fixed.\n\n"
                  L"Please repair the \"Microsoft Visual C++ Redistributable\" entry in "
                  L"Windows Settings > Installed apps or reboot your system.",
                  major, minor, majorReq, minorReq);

    ::MessageBoxW(nullptr, text, L"BrickStore", MB_OK | MB_ICONWARNING | MB_SETFOREGROUND);
}
#endif


int main(int argc, char **argv)
{
#if defined(Q_OS_WINDOWS) && defined(_MSC_VER) && !defined(BS_BACKEND)
    warnAboutOutdatedCrt();
#endif
#if defined(SANITIZER_ENABLED)
    QThreadPool::globalInstance()->setExpiryTimeout(0);
#endif
#if defined(BS_LIBSTDCPP_USES_TBB)
    oneapi::tbb::task_scheduler_handle tbb { tbb::attach { } };
#endif
    int exitCode = 0;
    {
        BSApplicationType a(argc, argv);
        a.init();
        a.afterInit();

        exitCode = a.exec();

        // We are using QThreadStorage in thread-pool threads, so we have to make
        // sure they are all joined before destroying the static QThreadStorage
        // objects. This goes for QThreadPool and also the libstdc++/libtbb
        // thread-pool on Linux.
        QThreadPool::globalInstance()->clear();
        QThreadPool::globalInstance()->waitForDone();
    }
#if defined(BS_LIBSTDCPP_USES_TBB)
    oneapi::tbb::finalize(tbb);
#endif
    BSApplicationType::checkRestart();
    return exitCode;
}
