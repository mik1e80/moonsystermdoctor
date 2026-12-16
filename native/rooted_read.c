/* Copyright 2026 MoonSystemDoctor contributors. SPDX-License-Identifier: Apache-2.0 */
#if defined(__linux__)
#define _GNU_SOURCE
#elif defined(__APPLE__)
#define _DARWIN_C_SOURCE
#elif !defined(_WIN32)
#define _POSIX_C_SOURCE 200809L
#endif
#include <moonbit.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <wchar.h>

enum { path_capacity = 32768 };

static int wide_path(const char *utf8, wchar_t *output, int capacity) {
  int size = MultiByteToWideChar(
    CP_UTF8, MB_ERR_INVALID_CHARS, utf8, -1, output, capacity);
  for (int i = 0; i + 1 < size; ++i) {
    if (output[i] == L'/') output[i] = L'\\';
  }
  return size;
}

static HANDLE open_path(const wchar_t *path, DWORD access) {
  return CreateFileW(path, access, FILE_SHARE_READ | FILE_SHARE_WRITE, NULL,
    OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS | FILE_FLAG_OPEN_REPARSE_POINT,
    NULL);
}

static int read_rooted(const char *root, const char *relative,
    uint8_t *buffer, int32_t capacity) {
  wchar_t full[path_capacity], root_name[path_capacity], observed[path_capacity];
  if (!wide_path(root, full, path_capacity)) return -1;
  HANDLE directory = open_path(full, FILE_READ_ATTRIBUTES);
  if (directory == INVALID_HANDLE_VALUE) return -1;

  int result = -1;
  HANDLE file = INVALID_HANDLE_VALUE;
  BY_HANDLE_FILE_INFORMATION info;
  if (!GetFileInformationByHandle(directory, &info) ||
      !(info.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) ||
      (info.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT)) goto done;
  DWORD prefix = GetFinalPathNameByHandleW(directory, root_name,
    path_capacity, FILE_NAME_NORMALIZED);
  if (!prefix || prefix >= path_capacity - 2) goto done;
  if (root_name[prefix - 1] == L'\\') --prefix;
  memcpy(full, root_name, prefix * sizeof(wchar_t));
  full[prefix] = L'\\';
  if (!wide_path(relative, full + prefix + 1, path_capacity - prefix - 1))
    goto done;
  for (wchar_t *component = full + prefix + 1; *component; ++component) {
    if (*component != L'\\') continue;
    *component = L'\0';
    HANDLE parent = open_path(full, FILE_READ_ATTRIBUTES);
    *component = L'\\';
    if (parent == INVALID_HANDLE_VALUE) goto done;
    int safe = GetFileInformationByHandle(parent, &info) &&
      (info.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) &&
      !(info.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT);
    CloseHandle(parent);
    if (!safe) goto done;
  }
  file = open_path(full, GENERIC_READ);
  if (file == INVALID_HANDLE_VALUE || GetFileType(file) != FILE_TYPE_DISK ||
      !GetFileInformationByHandle(file, &info) ||
      (info.dwFileAttributes &
        (FILE_ATTRIBUTE_DIRECTORY | FILE_ATTRIBUTE_REPARSE_POINT))) goto done;
  DWORD length = GetFinalPathNameByHandleW(file, observed, path_capacity,
    FILE_NAME_NORMALIZED);
  if (length <= prefix || length >= path_capacity ||
      observed[prefix] != L'\\' ||
      wmemcmp(root_name, observed, prefix) != 0 ||
      CompareStringOrdinal(full, -1, observed, -1, TRUE) != CSTR_EQUAL)
    goto done;

  DWORD used;
  if (ReadFile(file, buffer, (DWORD)capacity, &used, NULL)) result = (int)used;
done:
  if (file != INVALID_HANDLE_VALUE) CloseHandle(file);
  CloseHandle(directory);
  return result;
}

MOONBIT_FFI_EXPORT int32_t msd_windows_path_state(const char *path) {
  wchar_t wide[path_capacity];
  if (!wide_path(path, wide, path_capacity)) return -2;
  DWORD attributes = GetFileAttributesW(wide);
  if (attributes == INVALID_FILE_ATTRIBUTES) {
    DWORD error = GetLastError();
    return error == ERROR_FILE_NOT_FOUND || error == ERROR_PATH_NOT_FOUND ? -1 : -2;
  }
  if (attributes & FILE_ATTRIBUTE_REPARSE_POINT) return 2;
  return attributes & FILE_ATTRIBUTE_DIRECTORY ? 1 : 0;
}

MOONBIT_FFI_EXPORT int32_t msd_windows_path_access(const char *path, int32_t mode) {
  wchar_t wide[path_capacity];
  if (!wide_path(path, wide, path_capacity)) return 0;
  DWORD desired = mode == 0 ? GENERIC_READ : mode == 1 ? FILE_WRITE_DATA : FILE_EXECUTE;
  HANDLE handle = open_path(wide, desired);
  if (handle == INVALID_HANDLE_VALUE) return 0;
  BY_HANDLE_FILE_INFORMATION info;
  int allowed = GetFileInformationByHandle(handle, &info) &&
    !(info.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT);
  CloseHandle(handle);
  return allowed;
}
#else
#include <errno.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>
#if defined(__linux__) && defined(__has_include)
#if __has_include(<linux/openat2.h>)
#include <linux/openat2.h>
#include <sys/syscall.h>
#endif
#endif

/* Owns the directory descriptor and closes it on every path. */
static int open_relative(int directory, const char *relative) {
#if defined(SYS_openat2) && defined(RESOLVE_BENEATH)
  struct open_how how = {
    .flags = O_RDONLY | O_CLOEXEC | O_NONBLOCK,
    .resolve = RESOLVE_BENEATH | RESOLVE_NO_SYMLINKS | RESOLVE_NO_MAGICLINKS
  };
  int scoped = (int)syscall(SYS_openat2, directory, relative, &how, sizeof(how));
  if (scoped >= 0 || errno != ENOSYS) {
    close(directory);
    return scoped;
  }
#endif
  char *path = strdup(relative);
  if (!path) {
    close(directory);
    return -1;
  }
  char *part = path;
  char *next;
  while ((next = strchr(part, '/')) != NULL) {
    *next = '\0';
    int child = openat(directory, part,
      O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    close(directory);
    directory = child;
    if (directory < 0) {
      free(path);
      return -1;
    }
    part = next + 1;
  }
  int file = openat(directory, part,
    O_RDONLY | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK);
  close(directory);
  free(path);
  return file;
}

static int read_rooted(const char *root, const char *relative,
    uint8_t *buffer, int32_t capacity) {
  int directory = open(root, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
  if (directory < 0) return -1;
  int file = open_relative(directory, relative);
  if (file < 0) return -1;

  struct stat kind;
  int32_t used = -1;
  if (fstat(file, &kind) == 0 && S_ISREG(kind.st_mode)) {
    used = 0;
    while (used < capacity) {
      ssize_t count = read(file, buffer + used, (size_t)(capacity - used));
      if (count == 0) break;
      if (count < 0) {
        if (errno == EINTR) continue;
        used = -1;
        break;
      }
      used += (int32_t)count;
    }
  }
  close(file);
  return used;
}
#endif

#ifndef _WIN32
MOONBIT_FFI_EXPORT int32_t msd_windows_path_state(const char *path) {
  (void)path;
  return -2;
}

MOONBIT_FFI_EXPORT int32_t msd_windows_path_access(const char *path, int32_t mode) {
  (void)path;
  (void)mode;
  return 0;
}
#endif

MOONBIT_FFI_EXPORT int32_t msd_read_rooted_file(
    const uint8_t *root, const uint8_t *relative, uint8_t *buffer,
    int32_t capacity) {
  return read_rooted((const char *)root, (const char *)relative,
    buffer, capacity);
}
