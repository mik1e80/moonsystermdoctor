/* SPDX-License-Identifier: Apache-2.0
 * Launch only this fixture's child. No extra job, process group or cleanup. */
#include <moonbit.h>
#include <stdint.h>
#ifdef _WIN32
#include <windows.h>
MOONBIT_FFI_EXPORT int32_t msd_fixture_spawn(const char *unused, int32_t parent) {
  WCHAR exe[32768], normal[] = L"fixture --version", child[] = L"fixture child";
  DWORD size = GetModuleFileNameW(NULL, exe, 32768);
  STARTUPINFOW si = {0};
  PROCESS_INFORMATION pi = {0};
  si.cb = sizeof(si);
  if (!size || size >= 32768 || !CreateProcessW(exe, parent ? normal : child, NULL, NULL,
      FALSE, CREATE_NO_WINDOW, NULL, NULL, &si, &pi)) return 0;
  CloseHandle(pi.hThread);
  CloseHandle(pi.hProcess);
  return 1;
}
#else
#include <unistd.h>
#include <fcntl.h>
MOONBIT_FFI_EXPORT int32_t msd_fixture_spawn(const char *path, int32_t parent) {
  pid_t child = fork();
  if (child == 0) {
    int fd = open("/dev/null", O_RDWR);
    if (fd < 0) _exit(126);
    dup2(fd, 0); dup2(fd, 1); dup2(fd, 2);
    if (fd > 2) close(fd);
    execl(path, path, parent ? "--version" : "child", (char *)NULL);
    _exit(127);
  }
  return child > 0;
}
#endif
