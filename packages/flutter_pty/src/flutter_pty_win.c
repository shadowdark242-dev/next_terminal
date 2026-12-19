#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <wchar.h>
#include <Windows.h>

#include "flutter_pty.h"

#include "include/dart_api.h"
#include "include/dart_api_dl.h"
#include "include/dart_native_api.h"

// --- next_terminal patch -------------------------------------------------
// The upstream implementation widened every byte to a WCHAR, which corrupted
// any non-ASCII text (e.g. a Cyrillic user name in USERPROFILE or in the
// working directory). It also passed argv[0] twice on the command line.
// These helpers convert UTF-8 properly and quote arguments the way
// CommandLineToArgvW expects.

static LPWSTR utf8_to_wide(const char *text)
{
    if (text == NULL)
    {
        return NULL;
    }

    int length = MultiByteToWideChar(CP_UTF8, 0, text, -1, NULL, 0);

    if (length <= 0)
    {
        return NULL;
    }

    LPWSTR result = malloc(length * sizeof(WCHAR));

    if (result == NULL)
    {
        return NULL;
    }

    MultiByteToWideChar(CP_UTF8, 0, text, -1, result, length);

    return result;
}

// Appends `arg` to `out` (if not NULL) quoted per Windows rules and returns
// the number of WCHARs written / needed.
static int append_quoted(LPWSTR out, LPCWSTR arg)
{
    int n = 0;
    int needs_quotes = arg[0] == 0 || wcspbrk(arg, L" \t\n\v\"") != NULL;

    if (!needs_quotes)
    {
        for (const WCHAR *p = arg; *p; p++)
        {
            if (out) out[n] = *p;
            n++;
        }
        return n;
    }

    if (out) out[n] = L'"';
    n++;

    for (const WCHAR *p = arg;; p++)
    {
        int backslashes = 0;

        while (*p == L'\\')
        {
            backslashes++;
            p++;
        }

        int repeat;

        if (*p == 0)
        {
            repeat = backslashes * 2;
        }
        else if (*p == L'"')
        {
            repeat = backslashes * 2 + 1;
        }
        else
        {
            repeat = backslashes;
        }

        for (int i = 0; i < repeat; i++)
        {
            if (out) out[n] = L'\\';
            n++;
        }

        if (*p == 0)
        {
            break;
        }

        if (out) out[n] = *p;
        n++;
    }

    if (out) out[n] = L'"';
    n++;

    return n;
}

static LPWSTR build_command(char *executable, char **arguments)
{
    // `arguments` already starts with argv[0] (the executable).
    int count = 0;

    if (arguments != NULL)
    {
        while (arguments[count] != NULL)
        {
            count++;
        }
    }

    char *fallback[2] = {executable, NULL};

    if (count == 0)
    {
        arguments = fallback;
        count = executable != NULL ? 1 : 0;
    }

    LPWSTR *wide = calloc(count + 1, sizeof(LPWSTR));

    if (wide == NULL)
    {
        return NULL;
    }

    int total = 1;

    for (int i = 0; i < count; i++)
    {
        wide[i] = utf8_to_wide(arguments[i]);

        if (wide[i] == NULL)
        {
            wide[i] = _wcsdup(L"");
        }

        total += append_quoted(NULL, wide[i]) + 1;
    }

    LPWSTR command = malloc(total * sizeof(WCHAR));

    if (command != NULL)
    {
        int n = 0;

        for (int i = 0; i < count; i++)
        {
            if (i > 0)
            {
                command[n++] = L' ';
            }

            n += append_quoted(command + n, wide[i]);
        }

        command[n] = 0;
    }

    for (int i = 0; i < count; i++)
    {
        free(wide[i]);
    }

    free(wide);

    return command;
}

static LPWSTR build_environment(char **environment)
{
    int total = 1;
    int count = 0;

    if (environment != NULL)
    {
        while (environment[count] != NULL)
        {
            int length = MultiByteToWideChar(CP_UTF8, 0, environment[count], -1, NULL, 0);
            total += length > 0 ? length : 1;
            count++;
        }
    }

    LPWSTR block = malloc(total * sizeof(WCHAR));

    if (block == NULL)
    {
        return NULL;
    }

    int n = 0;

    for (int i = 0; i < count; i++)
    {
        int length = MultiByteToWideChar(CP_UTF8, 0, environment[i], -1, block + n, total - n);

        if (length <= 0)
        {
            block[n] = 0;
            length = 1;
        }

        n += length; // includes the terminating NUL of this entry
    }

    block[n] = 0;

    return block;
}

static LPWSTR build_working_directory(char *working_directory)
{
    return utf8_to_wide(working_directory);
}
// --- end of next_terminal patch -------------------------------------------

typedef struct ReadLoopOptions
{
    HANDLE fd;

    Dart_Port port;

    HANDLE hMutex;

    BOOL ackRead;

} ReadLoopOptions;

static DWORD WINAPI read_loop(LPVOID arg)
{
    ReadLoopOptions *options = (ReadLoopOptions *)arg;

    char buffer[1024];

    while (1)
    {
        DWORD readlen = 0;

        if (options->ackRead)
        {
            WaitForSingleObject(options->hMutex, INFINITE);
        }

        BOOL ok = ReadFile(options->fd, buffer, sizeof(buffer), &readlen, NULL);

        if (!ok)
        {
            break;
        }

        if (readlen <= 0)
        {
            break;
        }

        Dart_CObject result;
        result.type = Dart_CObject_kTypedData;
        result.value.as_typed_data.type = Dart_TypedData_kUint8;
        result.value.as_typed_data.length = readlen;
        result.value.as_typed_data.values = (uint8_t *)buffer;

        Dart_PostCObject_DL(options->port, &result);
    }

    return 0;
}

static void start_read_thread(HANDLE fd, Dart_Port port, HANDLE mutex, BOOL ackRead)
{
    ReadLoopOptions *options = malloc(sizeof(ReadLoopOptions));

    options->fd = fd;
    options->port = port;
    options->hMutex = mutex;
    options->ackRead = ackRead;

    DWORD thread_id;

    HANDLE thread = CreateThread(NULL, 0, read_loop, options, 0, &thread_id);

    if (thread == NULL)
    {
        free(options);
    }
}

typedef struct WaitExitOptions
{
    HANDLE pid;

    Dart_Port port;

    HANDLE hMutex;
} WaitExitOptions;

static DWORD WINAPI wait_exit_thread(LPVOID arg)
{
    WaitExitOptions *options = (WaitExitOptions *)arg;

    DWORD exit_code = 0;

    WaitForSingleObject(options->pid, INFINITE);

    GetExitCodeProcess(options->pid, &exit_code);

    CloseHandle(options->pid);
    CloseHandle(options->hMutex);

    Dart_PostInteger_DL(options->port, exit_code);

    return 0;
}

static void start_wait_exit_thread(HANDLE pid, Dart_Port port, HANDLE mutex)
{
    WaitExitOptions *options = malloc(sizeof(WaitExitOptions));

    options->pid = pid;
    options->port = port;
    options->hMutex = mutex;

    DWORD thread_id;

    HANDLE thread = CreateThread(NULL, 0, wait_exit_thread, options, 0, &thread_id);

    if (thread == NULL)
    {
        free(options);
    }
}

typedef struct PtyHandle
{
    PHANDLE inputWriteSide;

    PHANDLE outputReadSide;

    HPCON hPty;

    DWORD dwProcessId;

    BOOL ackRead;

    HANDLE hMutex;

} PtyHandle;

char *error_message = NULL;

#ifndef PSEUDOCONSOLE_PASSTHROUGH_MODE
#define PSEUDOCONSOLE_PASSTHROUGH_MODE 0x8
#endif

// next_terminal patch: how the last pseudo console was created.
// 0 = classic ConPTY, 1 = pass-through mode, 2 = pass-through was requested
// but the system refused it, so classic mode is used.
static int g_conpty_mode = 0;

FFI_PLUGIN_EXPORT int pty_conpty_mode(void)
{
    return g_conpty_mode;
}

// True when the environment block handed in by the app contains
// NT_CONPTY_PASSTHROUGH=1.
static BOOL wants_passthrough(char **environment)
{
    if (environment == NULL)
    {
        return FALSE;
    }

    for (int i = 0; environment[i] != NULL; i++)
    {
        if (strcmp(environment[i], "NT_CONPTY_PASSTHROUGH=1") == 0)
        {
            return TRUE;
        }
    }

    return FALSE;
}

FFI_PLUGIN_EXPORT PtyHandle *pty_create(PtyOptions *options)
{
    HANDLE inputReadSide = NULL;
    HANDLE inputWriteSide = NULL;

    HANDLE outputReadSide = NULL;
    HANDLE outputWriteSide = NULL;

    if (!CreatePipe(&inputReadSide, &inputWriteSide, NULL, 0))
    {
        error_message = "Failed to create input pipe";
        return NULL;
    }

    if (!CreatePipe(&outputReadSide, &outputWriteSide, NULL, 0))
    {
        error_message = "Failed to create output pipe";
        return NULL;
    }

    COORD size;

    size.X = options->cols;
    size.Y = options->rows;

    HPCON hPty;

    HRESULT result = E_FAIL;

    g_conpty_mode = 0;

    if (wants_passthrough(options->environment))
    {
        // Pass-through mode hands the program's output to us unchanged
        // instead of redrawing it from ConPTY's own screen. That keeps
        // scrollback working for programs such as Codex.
        result = CreatePseudoConsole(size, inputReadSide, outputWriteSide,
                                     PSEUDOCONSOLE_PASSTHROUGH_MODE, &hPty);
        g_conpty_mode = SUCCEEDED(result) ? 1 : 2;
    }

    if (FAILED(result))
    {
        result = CreatePseudoConsole(size, inputReadSide, outputWriteSide, 0, &hPty);
    }

    if (FAILED(result))
    {
        error_message = "Failed to create pseudo console";
        return NULL;
    }

    STARTUPINFOEX startupInfo;

    ZeroMemory(&startupInfo, sizeof(startupInfo));
    startupInfo.StartupInfo.cb = sizeof(startupInfo);

    startupInfo.StartupInfo.dwFlags = STARTF_USESTDHANDLES;
    startupInfo.StartupInfo.hStdInput = NULL;
    startupInfo.StartupInfo.hStdOutput = NULL;
    startupInfo.StartupInfo.hStdError = NULL;

    SIZE_T bytesRequired;
    InitializeProcThreadAttributeList(NULL, 1, 0, &bytesRequired);
    startupInfo.lpAttributeList = (PPROC_THREAD_ATTRIBUTE_LIST)malloc(bytesRequired);

    BOOL ok = InitializeProcThreadAttributeList(startupInfo.lpAttributeList, 1, 0, &bytesRequired);

    if (!ok)
    {
        error_message = "Failed to initialize proc thread attribute list";
        return NULL;
    }

    ok = UpdateProcThreadAttribute(startupInfo.lpAttributeList,
                                   0,
                                   PROC_THREAD_ATTRIBUTE_PSEUDOCONSOLE,
                                   hPty,
                                   sizeof(hPty),
                                   NULL,
                                   NULL);

    if (!ok)
    {
        error_message = "Failed to update proc thread attribute list";
        return NULL;
    }

    LPWSTR command = build_command(options->executable, options->arguments);

    LPWSTR environment_block = build_environment(options->environment);

    LPWSTR working_directory = build_working_directory(options->working_directory);

    PROCESS_INFORMATION processInfo;
    ZeroMemory(&processInfo, sizeof(processInfo));

    Sleep(1000);

    ok = CreateProcessW(NULL,
                        command,
                        NULL,
                        NULL,
                        FALSE,
                        EXTENDED_STARTUPINFO_PRESENT | CREATE_UNICODE_ENVIRONMENT,
                        environment_block,
                        working_directory,
                        &startupInfo.StartupInfo,
                        &processInfo);

    if (command != NULL)
    {
        free(command);
    }

    if (environment_block != NULL)
    {
        free(environment_block);
    }

    if (working_directory != NULL)
    {
        free(working_directory);
    }

    if (!ok)
    {
        error_message = "Failed to create process";
        DWORD error = GetLastError();
        printf("error no: %d\n", error);
        return NULL;
    }

    // free(startupInfo.lpAttributeList);

    // CloseHandle(processInfo.hThread);

    HANDLE mutex = CreateSemaphore(
        NULL, // default security attributes
        1,    // initial count
        1,    // maximum count
        NULL);

    start_read_thread(outputReadSide, options->stdout_port, mutex, options->ackRead);

    start_wait_exit_thread(processInfo.hProcess, options->exit_port, mutex);

    PtyHandle *pty = malloc(sizeof(PtyHandle));

    if (pty == NULL)
    {
        error_message = "Failed to allocate pty handle";
        return NULL;
    }

    pty->inputWriteSide = inputWriteSide;
    pty->outputReadSide = outputReadSide;
    pty->hPty = hPty;
    pty->dwProcessId = processInfo.dwProcessId;
    pty->ackRead = options->ackRead;
    pty->hMutex = mutex;

    return pty;
}

FFI_PLUGIN_EXPORT void pty_write(PtyHandle *handle, char *buffer, int length)
{
    // next_terminal patch: WriteFile may accept fewer bytes than requested
    // (a full pipe, a large paste). The old code ignored that and silently
    // dropped the rest of the text.
    int offset = 0;
    while (offset < length)
    {
        DWORD bytesWritten = 0;

        if (!WriteFile(handle->inputWriteSide, buffer + offset,
                       (DWORD)(length - offset), &bytesWritten, NULL))
        {
            break;
        }

        offset += (int)bytesWritten;
    }

    FlushFileBuffers(handle->inputWriteSide);

    return;
}

FFI_PLUGIN_EXPORT void pty_ack_read(PtyHandle *handle)
{
    if (handle->ackRead)
    {
        ReleaseSemaphore(handle->hMutex, 1, NULL);
    }
}

FFI_PLUGIN_EXPORT int pty_resize(PtyHandle *handle, int rows, int cols)
{
    COORD size;

    size.X = cols;
    size.Y = rows;

    return ResizePseudoConsole(handle->hPty, size);
}

FFI_PLUGIN_EXPORT int pty_getpid(PtyHandle *handle)
{
    return (int)handle->dwProcessId;
}

FFI_PLUGIN_EXPORT char *pty_error()
{
    return error_message;
}
