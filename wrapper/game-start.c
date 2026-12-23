/*
 * Starts a game with variables of its own, for Nightforge (GameStarter.swift).
 *
 * A Steam game gets its environment from Steam, and Steam reads some of the same names for itself: with "SteamDeck=1" in
 * its own environment it would turn into the Steam Deck's client. So Steam starts this program in the game's place, from
 * the game's LaunchOptions, and only the game below it sees the variables:
 *
 *   game-start.exe NAME=value [NAME=value ...] -- <the game's command line, as Steam's %command% gives it>
 *
 * The command line goes on to the letter, quotes and all. No window, no console. It waits for the game and ends with its
 * exit code, so Steam counts the time played as without it.
 *
 * Exit codes of its own: 2 for a command line it can't read, 3 when Windows doesn't start the game.
 *
 * Build: x86_64-w64-mingw32-gcc -O2 -municode -mwindows -static -o game-start.exe game-start.c
 */

#ifndef UNICODE
#define UNICODE
#endif
#ifndef _UNICODE
#define _UNICODE
#endif
#include <windows.h>
#include <wchar.h>

enum { UNREADABLE = 2, NOT_STARTED = 3, LONGEST = 256 };

static const wchar_t *past_spaces(const wchar_t *text)
{
    while (*text == L' ' || *text == L'\t') ++text;
    return text;
}

/* Behind the first word, which may stand in quotes. */
static const wchar_t *past_word(const wchar_t *text)
{
    int quoted = 0;
    for (; *text; ++text) {
        if (*text == L'"') quoted = !quoted;
        else if ((*text == L' ' || *text == L'\t') && !quoted) break;
    }
    return text;
}

int WINAPI wWinMain(HINSTANCE instance, HINSTANCE previous, PWSTR arguments, int show)
{
    (void)instance; (void)previous; (void)arguments; (void)show;

    const wchar_t *rest = past_spaces(past_word(GetCommandLineW()));  /* without this program's own path */
    for (;;) {
        const wchar_t *end = past_word(rest);
        size_t length = (size_t)(end - rest);
        if (length == 2 && rest[0] == L'-' && rest[1] == L'-') {
            rest = past_spaces(end);
            break;
        }
        wchar_t word[LONGEST];
        if (length == 0 || length >= LONGEST) return UNREADABLE;
        wmemcpy(word, rest, length);
        word[length] = 0;
        wchar_t *equals = wcschr(word, L'=');
        if (!equals || equals == word) return UNREADABLE;
        *equals = 0;
        if (!SetEnvironmentVariableW(word, equals + 1)) return UNREADABLE;
        rest = past_spaces(end);
    }
    if (!*rest) return UNREADABLE;

    /* CreateProcessW writes into the command line it gets. */
    size_t size = wcslen(rest) + 1;
    wchar_t *line = HeapAlloc(GetProcessHeap(), 0, size * sizeof(wchar_t));
    if (!line) return NOT_STARTED;
    wmemcpy(line, rest, size);

    STARTUPINFOW startup = { .cb = sizeof(startup) };
    PROCESS_INFORMATION process;
    if (!CreateProcessW(NULL, line, NULL, NULL, TRUE, 0, NULL, NULL, &startup, &process)) return NOT_STARTED;

    WaitForSingleObject(process.hProcess, INFINITE);
    DWORD code = 0;
    GetExitCodeProcess(process.hProcess, &code);
    CloseHandle(process.hThread);
    CloseHandle(process.hProcess);
    return (int)code;
}
