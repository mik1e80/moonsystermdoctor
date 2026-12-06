/* Copyright 2026 MoonSystemDoctor contributors. SPDX-License-Identifier: Apache-2.0 */
#if defined(__linux__)
#define _GNU_SOURCE
#elif defined(__APPLE__)
#define _DARWIN_C_SOURCE
#endif
#include <moonbit.h>
#include <stdint.h>
#include <stdlib.h>

#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <wchar.h>

typedef struct {
  HANDLE job;
  HANDLE process;
  HANDLE output;
} VersionProcess;

static void stop_process(VersionProcess *probe) {
  if (probe->job) {
    CloseHandle(probe->job);
    probe->job = NULL;
  }
}

MOONBIT_FFI_EXPORT VersionProcess *msd_version_start(
    const char *path, const char *option, const char *cwd) {
  enum { capacity = 32768 };
  wchar_t program[capacity], directory[capacity], command[capacity];
  int path_size = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS,
    path, -1, program, capacity);
  if (!path_size || path_size > capacity - 4 ||
      !MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS,
        cwd, -1, directory, capacity)) return NULL;
  command[0] = L'"';
  wmemcpy(command + 1, program, path_size - 1);
  command[path_size] = L'"';
  command[path_size + 1] = L' ';
  if (!MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS,
        option, -1, command + path_size + 2, capacity - path_size - 2))
    return NULL;

  VersionProcess *probe = calloc(1, sizeof(*probe));
  if (!probe) return NULL;
  HANDLE writer = NULL;
  HANDLE input = INVALID_HANDLE_VALUE;
  LPPROC_THREAD_ATTRIBUTE_LIST attributes = NULL;
  int initialized = 0;
  PROCESS_INFORMATION child = {0};
  SECURITY_ATTRIBUTES inherit = {sizeof(inherit), NULL, TRUE};
  JOBOBJECT_EXTENDED_LIMIT_INFORMATION limits = {0};
  limits.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
  probe->job = CreateJobObjectW(NULL, NULL);
  if (!probe->job ||
      !SetInformationJobObject(probe->job, JobObjectExtendedLimitInformation,
        &limits, sizeof(limits)) ||
      !CreatePipe(&probe->output, &writer, &inherit, 0) ||
      !SetHandleInformation(probe->output, HANDLE_FLAG_INHERIT, 0))
    goto done;
  input = CreateFileW(L"NUL", GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE,
    &inherit, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, NULL);
  if (input == INVALID_HANDLE_VALUE) goto done;

  SIZE_T size = 0;
  InitializeProcThreadAttributeList(NULL, 1, 0, &size);
  attributes = malloc(size);
  if (!attributes ||
      !InitializeProcThreadAttributeList(attributes, 1, 0, &size)) goto done;
  initialized = 1;
  HANDLE inherited[] = {input, writer};
  if (!UpdateProcThreadAttribute(attributes, 0, PROC_THREAD_ATTRIBUTE_HANDLE_LIST,
        inherited, sizeof(inherited), NULL, NULL)) goto done;
  STARTUPINFOEXW startup = {0};
  startup.StartupInfo.cb = sizeof(startup);
  startup.StartupInfo.dwFlags = STARTF_USESTDHANDLES;
  startup.StartupInfo.hStdInput = input;
  startup.StartupInfo.hStdOutput = writer;
  startup.StartupInfo.hStdError = writer;
  startup.lpAttributeList = attributes;
  if (!CreateProcessW(program, command, NULL, NULL, TRUE,
        CREATE_NO_WINDOW | CREATE_SUSPENDED | EXTENDED_STARTUPINFO_PRESENT,
        NULL, directory, &startup.StartupInfo, &child)) goto done;
  if (!AssignProcessToJobObject(probe->job, child.hProcess) ||
      ResumeThread(child.hThread) == (DWORD)-1) {
    TerminateProcess(child.hProcess, 1);
    CloseHandle(child.hProcess);
    goto done;
  }
  probe->process = child.hProcess;
done:
  if (child.hThread) CloseHandle(child.hThread);
  if (initialized) DeleteProcThreadAttributeList(attributes);
  free(attributes);
  if (input != INVALID_HANDLE_VALUE) CloseHandle(input);
  if (writer) CloseHandle(writer);
  if (!probe->process) {
    stop_process(probe);
    if (probe->output) CloseHandle(probe->output);
    free(probe);
    return NULL;
  }
  return probe;
}

MOONBIT_FFI_EXPORT int32_t msd_version_read(VersionProcess *probe,
    uint8_t *buffer, int32_t offset, int32_t capacity) {
  DWORD available, used;
  if (!PeekNamedPipe(probe->output, NULL, 0, NULL, &available, NULL))
    return GetLastError() == ERROR_BROKEN_PIPE ? 0 : -1;
  if (!available) return 0;
  DWORD remaining = (DWORD)(capacity - offset);
  if (available > remaining) available = remaining;
  if (!ReadFile(probe->output, buffer + offset, available, &used, NULL))
    return GetLastError() == ERROR_BROKEN_PIPE ? 0 : -1;
  return (int32_t)used;
}

MOONBIT_FFI_EXPORT int32_t msd_version_status(VersionProcess *probe) {
  DWORD status = WaitForSingleObject(probe->process, 0);
  if (status == WAIT_TIMEOUT) return -1;
  DWORD code;
  if (status != WAIT_OBJECT_0 || !GetExitCodeProcess(probe->process, &code))
    return -2;
  stop_process(probe);
  return code ? 1 : 0;
}

MOONBIT_FFI_EXPORT void msd_version_close(VersionProcess *probe) {
  stop_process(probe);
  CloseHandle(probe->process);
  CloseHandle(probe->output);
  free(probe);
}

#else
#include <errno.h>
#include <fcntl.h>
#include <pthread.h>
#include <signal.h>
#include <spawn.h>
#include <sys/wait.h>
#include <unistd.h>

#if defined(__APPLE__)
#include <crt_externs.h>
#define PROCESS_ENVIRONMENT (*_NSGetEnviron())
#else
extern char **environ;
#define PROCESS_ENVIRONMENT environ
#endif

typedef struct {
  pid_t pid;
  int output;
  int stopped;
} VersionProcess;

static void stop_process(VersionProcess *probe) {
  if (probe->stopped) return;
  // The leader remains unreaped until close, so the process group ID is
  // still reserved even if the tool exited before its descendants.
  kill(-probe->pid, SIGKILL);
  probe->stopped = 1;
}

MOONBIT_FFI_EXPORT VersionProcess *msd_version_start(
    const char *path, const char *option, const char *cwd) {
  int pipe_fds[2];
  VersionProcess *probe = calloc(1, sizeof(*probe));
  if (!probe) return NULL;
#if defined(__linux__)
  int pipe_result = pipe2(pipe_fds, O_CLOEXEC);
#else
  int pipe_result = pipe(pipe_fds);
#endif
  if (pipe_result != 0) {
    free(probe);
    return NULL;
  }
  // Move both ends above stderr and mark them close-on-exec.
  int reader = fcntl(pipe_fds[0], F_DUPFD_CLOEXEC, 3);
  int writer = fcntl(pipe_fds[1], F_DUPFD_CLOEXEC, 3);
  close(pipe_fds[0]);
  close(pipe_fds[1]);
  posix_spawn_file_actions_t files;
  posix_spawnattr_t attributes;
  if (reader < 0 || writer < 0 || fcntl(reader, F_SETFL, O_NONBLOCK) < 0 ||
      posix_spawn_file_actions_init(&files)) goto done;
  if (posix_spawnattr_init(&attributes)) goto free_files;
  sigset_t mask, defaults;
  sigemptyset(&mask);
  sigemptyset(&defaults);
  sigaddset(&defaults, SIGPIPE);
  char *const argv[] = {(char *)path, (char *)option, NULL};
  if (!posix_spawnattr_setpgroup(&attributes, 0) &&
      !posix_spawnattr_setsigmask(&attributes, &mask) &&
      !posix_spawnattr_setsigdefault(&attributes, &defaults) &&
      !posix_spawnattr_setflags(&attributes,
        POSIX_SPAWN_SETPGROUP | POSIX_SPAWN_SETSIGMASK | POSIX_SPAWN_SETSIGDEF) &&
      !posix_spawn_file_actions_addopen(&files, STDIN_FILENO, "/dev/null",
        O_RDONLY, 0) &&
      !posix_spawn_file_actions_adddup2(&files, writer, STDOUT_FILENO) &&
      !posix_spawn_file_actions_adddup2(&files, writer, STDERR_FILENO) &&
      !posix_spawn_file_actions_addchdir_np(&files, cwd)) {
    pid_t pid;
    if (posix_spawn(&pid, path, &files, &attributes, argv, PROCESS_ENVIRONMENT) == 0)
      probe->pid = pid;
  }
  posix_spawnattr_destroy(&attributes);
free_files:
  posix_spawn_file_actions_destroy(&files);
done:
  if (writer >= 0) close(writer);
  if (!probe->pid) {
    if (reader >= 0) close(reader);
    free(probe);
    return NULL;
  }
  probe->output = reader;
  return probe;
}

MOONBIT_FFI_EXPORT int32_t msd_version_read(VersionProcess *probe,
    uint8_t *buffer, int32_t offset, int32_t capacity) {
  ssize_t used;
  do {
    used = read(probe->output, buffer + offset, (size_t)(capacity - offset));
  } while (used < 0 && errno == EINTR);
  if (used < 0 && (errno == EAGAIN || errno == EWOULDBLOCK)) return 0;
  return (int32_t)used;
}

MOONBIT_FFI_EXPORT int32_t msd_version_status(VersionProcess *probe) {
  siginfo_t observed = {0};
  int result;
  do {
    result = waitid(P_PID, (id_t)probe->pid, &observed, WEXITED | WNOHANG | WNOWAIT);
  } while (result < 0 && errno == EINTR);
  if (result < 0) return -2;
  if (!observed.si_pid) return -1;
  stop_process(probe);
  return observed.si_code == CLD_EXITED && observed.si_status == 0 ? 0 : 1;
}

static void *reap_process(void *data) {
  VersionProcess *probe = data;
  while (waitpid(probe->pid, NULL, 0) < 0 && errno == EINTR) {}
  free(probe);
  return NULL;
}

MOONBIT_FFI_EXPORT void msd_version_close(VersionProcess *probe) {
  stop_process(probe);
  close(probe->output);
  pid_t reaped;
  do {
    reaped = waitpid(probe->pid, NULL, WNOHANG);
  } while (reaped < 0 && errno == EINTR);
  if (reaped != 0) {
    free(probe);
    return;
  }
  // Termination has already been requested. A slow kernel exit should not
  // keep the MoonBit scheduler from applying the next rule's deadline.
  pthread_t reaper;
  if (pthread_create(&reaper, NULL, reap_process, probe) == 0)
    pthread_detach(reaper);
  else
    reap_process(probe);
}
#endif

MOONBIT_FFI_EXPORT int32_t msd_version_valid(VersionProcess *probe) {
  return probe != NULL;
}
