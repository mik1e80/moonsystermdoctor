/* Copyright 2026 MoonSystemDoctor contributors. SPDX-License-Identifier: Apache-2.0
 * Only platform counters cross this boundary; diagnostic policy is MoonBit.
 * Return -1 for unavailable counters. No allocation is returned to MoonBit. */
#include <moonbit.h>
#include <stdint.h>
#include <limits.h>
#include <errno.h>
#include <string.h>
#include <stdio.h>
#if defined(_WIN32)
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#else
#include <unistd.h>
#include <sys/statvfs.h>
#include <sys/utsname.h>
#if defined(__linux__)
#include <sys/sysinfo.h>
#elif defined(__APPLE__)
#include <mach/mach.h>
#include <sys/sysctl.h>
#endif
#endif

MOONBIT_FFI_EXPORT int32_t msd_architecture(void) {
#if defined(__x86_64__) || defined(_M_X64)
  return 1;
#elif defined(__aarch64__) || defined(_M_ARM64)
  return 2;
#elif defined(__i386__) || defined(_M_IX86)
  return 3;
#elif defined(__arm__) || defined(_M_ARM)
  return 4;
#else
  return 0;
#endif
}

static int64_t bounded_product(uint64_t count, uint64_t size) {
  if (size && count > INT64_MAX / size) return -1;
  return (int64_t)(count * size);
}

MOONBIT_FFI_EXPORT moonbit_bytes_t msd_os_version(void) {
  const char *version = "unknown";
#if defined(_WIN32)
  char buffer[64];
  typedef LONG (WINAPI *get_version_fn)(OSVERSIONINFOW *);
  HMODULE ntdll = GetModuleHandleW(L"ntdll.dll");
  get_version_fn get_version = ntdll
    ? (get_version_fn)GetProcAddress(ntdll, "RtlGetVersion") : NULL;
  OSVERSIONINFOW info = {0};
  info.dwOSVersionInfoSize = sizeof(info);
  if (get_version && get_version(&info) == 0) {
    snprintf(buffer, sizeof(buffer), "%lu.%lu.%lu",
      (unsigned long)info.dwMajorVersion, (unsigned long)info.dwMinorVersion,
      (unsigned long)info.dwBuildNumber);
    version = buffer;
  }
#else
  struct utsname info;
  if (uname(&info) == 0) version = info.release;
#endif
  size_t size = strlen(version);
  moonbit_bytes_t result = moonbit_make_bytes((int32_t)size, 0);
  memcpy(result, version, size);
  return result;
}

MOONBIT_FFI_EXPORT int64_t msd_process_id(void) {
#if defined(_WIN32)
  return (int64_t)GetCurrentProcessId();
#else
  return (int64_t)getpid();
#endif
}

MOONBIT_FFI_EXPORT int64_t msd_memory_total(void) {
#if defined(_WIN32)
  MEMORYSTATUSEX status;
  status.dwLength = sizeof(status);
  if (!GlobalMemoryStatusEx(&status) || status.ullTotalPhys > INT64_MAX) return -1;
  return (int64_t)status.ullTotalPhys;
#elif defined(__linux__)
  struct sysinfo info;
  if (sysinfo(&info)) return -1;
  return bounded_product(info.totalram, info.mem_unit);
#elif defined(__APPLE__)
  uint64_t size;
  size_t length = sizeof(size);
  if (sysctlbyname("hw.memsize", &size, &length, NULL, 0) != 0) return -1;
  return size <= INT64_MAX ? (int64_t)size : -1;
#else
  return -1;
#endif
}

MOONBIT_FFI_EXPORT int64_t msd_cpu_count(void) {
#if defined(_WIN32)
  SYSTEM_INFO info;
  GetNativeSystemInfo(&info);
  return info.dwNumberOfProcessors ? (int64_t)info.dwNumberOfProcessors : -1;
#else
  long count = sysconf(_SC_NPROCESSORS_ONLN);
  return count > 0 ? (int64_t)count : -1;
#endif
}

MOONBIT_FFI_EXPORT int64_t msd_memory_available(void) {
#if defined(_WIN32)
  MEMORYSTATUSEX status;
  status.dwLength = sizeof(status);
  if (!GlobalMemoryStatusEx(&status) || status.ullAvailPhys > INT64_MAX) return -1;
  return (int64_t)status.ullAvailPhys;
#elif defined(__linux__)
  struct sysinfo info;
  if (sysinfo(&info)) return -1;
  /* Conservative free RAM, excluding reclaimable caches. Not MemAvailable. */
  return bounded_product(info.freeram, info.mem_unit);
#elif defined(__APPLE__)
  vm_statistics64_data_t stats;
  mach_msg_type_number_t count = HOST_VM_INFO64_COUNT;
  vm_size_t page_size;
  mach_port_t host = mach_host_self();
  kern_return_t page_result = host_page_size(host, &page_size);
  kern_return_t stats_result = host_statistics64(host, HOST_VM_INFO64, (host_info64_t)&stats, &count);
  mach_port_deallocate(mach_task_self(), host);
  if (page_result != KERN_SUCCESS || stats_result != KERN_SUCCESS) return -1;
  return bounded_product((uint64_t)stats.free_count, page_size);
#else
  return -1;
#endif
}

MOONBIT_FFI_EXPORT int64_t msd_disk_available(moonbit_bytes_t path) {
#if defined(_WIN32)
  WCHAR wide_path[32768];
  if (!MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, (const char *)path, -1, wide_path, 32768)) return -1;
  ULARGE_INTEGER available;
  if (!GetDiskFreeSpaceExW(wide_path, &available, NULL, NULL)) {
    return GetLastError() == ERROR_ACCESS_DENIED ? -2 : -1;
  }
  if (available.QuadPart > INT64_MAX) return -1;
  return (int64_t)available.QuadPart;
#else
  struct statvfs stats;
  if (statvfs((const char *)path, &stats)) return errno == EACCES || errno == EPERM ? -2 : -1;
  return bounded_product(stats.f_bavail, stats.f_frsize);
#endif
}
