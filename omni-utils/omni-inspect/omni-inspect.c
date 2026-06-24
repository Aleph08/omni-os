#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>
#include <unistd.h>
#include <pwd.h>

/*
 * Classify the executable path into a simple origin category.
 * This is not a full security check. It only gives a first indication
 * based on where the executable is located in the filesystem.
 */
const char *classify_executable_path(const char *path) {
    if (strncmp(path, "/usr/bin/", 9) == 0 ||
        strncmp(path, "/usr/sbin/", 10) == 0 ||
        strncmp(path, "/bin/", 5) == 0 ||
        strncmp(path, "/sbin/", 6) == 0 ||
        strncmp(path, "/usr/lib/", 9) == 0) {
        return "system path";
    }

    if (strncmp(path, "/home/", 6) == 0) {
        return "user home path";
    }

    if (strncmp(path, "/tmp/", 5) == 0 ||
        strncmp(path, "/var/tmp/", 9) == 0) {
        return "temporary path; inspect carefully";
    }

    return "unknown path type";
}

int main(int argc, char *argv[]) {

    /*
     * Print the report header.
     * This makes the command output easier to read and identifies the tool.
     */
    printf("Omni Inspect - Process Report\n");
    printf("=============================\n\n");

    /*
     * Validate command-line usage.
     * The program expects one argument: the PID to inspect.
     */
    if (argc < 2) {
        printf("Usage: %s <pid>\n", argv[0]);
        return 1;
    }

    /*
     * Convert the PID argument from text to a numeric value.
     * strtol() allows proper validation, unlike atoi().
     */
    char *endptr;
    long pid = strtol(argv[1], &endptr, 10);

    /*
     * Reject invalid PID values.
     * A valid PID must be a positive number with no extra characters.
     */
    if (*endptr != '\0' || pid <= 0) {
        printf("Error: PID must be a positive number.\n");
        return 1;
    }

    /*
     * Build the path to /proc/<pid>/status.
     * snprintf() is used to prevent buffer overflow.
     */
    char path[256];
    snprintf(path, sizeof(path), "/proc/%ld/status", pid);

    /*
     * Print the selected target process and the source file used.
     */
    printf("Target\n");
    printf("  PID    : %ld\n", pid);
    printf("  Source : %s\n\n", path);

    /*
     * Open the process status file.
     * This file contains general process information.
     */
    FILE *file = fopen(path, "r");

    /*
     * If the status file cannot be opened, show the system error.
     * This usually means the process does not exist or access is denied.
     */
    if (file == NULL) {
        printf("Error: could not open %s\n", path);
        printf("Reason: %s\n", strerror(errno));
        return 1;
    }

    /*
     * Prepare variables used while reading the status file.
     * ppid and uid start at -1 to represent an unknown value.
     */
    char line[256];
    long ppid = -1;
    long uid = -1;

    printf("Process status\n");
    printf("--------------\n");

    /*
     * Read /proc/<pid>/status line by line.
     * Extract PPid and Uid for later sections.
     * Print only selected useful fields instead of the entire file.
     */
    while (fgets(line, sizeof(line), file) != NULL) {
        if (strncmp(line, "PPid:", 5) == 0) {
            sscanf(line, "PPid:%ld", &ppid);
        }

        if (strncmp(line, "Uid:", 4) == 0) {
            sscanf(line, "Uid:%ld", &uid);
        }

        if (strncmp(line, "Name:", 5) == 0 ||
            strncmp(line, "State:", 6) == 0 ||
            strncmp(line, "Pid:", 4) == 0 ||
            strncmp(line, "PPid:", 5) == 0 ||
            strncmp(line, "Uid:", 4) == 0 ||
            strncmp(line, "VmRSS:", 6) == 0) {
            printf("%s", line);
        }
    }

    /*
     * Close the status file after reading it.
     */
    fclose(file);

    /*
     * Started by section.
     * Use the extracted parent PID to identify the process that launched
     * the target process.
     */
    printf("\nStarted by\n");
    printf("----------\n");

    /*
     * PPID 0 means there is no normal parent process in user space.
     */
    if (ppid == 0) {
        printf("  Parent PID  : 0\n");
        printf("  Parent name : none (root of user-space process tree)\n");

    /*
     * If the parent PID is valid, read /proc/<ppid>/comm to get the
     * short name of the parent process.
     */
    } else if (ppid > 0) {
        char parent_path[256];
        char parent_name[256];

        snprintf(parent_path, sizeof(parent_path), "/proc/%ld/comm", ppid);

        FILE *parent_file = fopen(parent_path, "r");

        /*
         * If the parent process file cannot be opened, the parent may have
         * already exited or access may be restricted.
         */
        if (parent_file == NULL) {
            printf("  Parent PID  : %ld\n", ppid);
            printf("  Parent name : unavailable\n");
            printf("  Reason      : %s\n", strerror(errno));
        } else {
            /*
             * Read the parent process name and remove the trailing newline.
             */
            if (fgets(parent_name, sizeof(parent_name), parent_file) != NULL) {
                parent_name[strcspn(parent_name, "\n")] = '\0';

                printf("  Parent PID  : %ld\n", ppid);
                printf("  Parent name : %s\n", parent_name);
            } else {
                printf("  Parent PID  : %ld\n", ppid);
                printf("  Parent name : unreadable\n");
            }

            fclose(parent_file);
        }

    /*
     * If PPID was not found in the status file, report it as unknown.
     */
    } else {
        printf("  Parent PID  : unknown\n");
        printf("  Parent name : unknown\n");
    }

    /*
     * User section.
     * Convert the numeric UID into a readable username.
     */
    printf("\nUser\n");
    printf("----\n");

    if (uid >= 0) {
        struct passwd *pw = getpwuid((uid_t)uid);

        printf("  UID      : %ld\n", uid);

        if (pw != NULL) {
            printf("  Username : %s\n", pw->pw_name);
        } else {
            printf("  Username : unknown\n");
        }
    } else {
        printf("  UID      : unknown\n");
        printf("  Username : unknown\n");
    }

    /*
     * Executable section.
     * /proc/<pid>/exe is a symbolic link to the executable file used
     * by the process.
     */
    printf("\nExecutable\n");
    printf("----------\n");

    char exe_link[256];
    char exe_path[512];

    snprintf(exe_link, sizeof(exe_link), "/proc/%ld/exe", pid);

    /*
     * Read the target of the /proc/<pid>/exe symbolic link.
     */
    ssize_t exe_len = readlink(exe_link, exe_path, sizeof(exe_path) - 1);

    /*
     * If the executable path cannot be read, print the reason.
     * This can happen because of permissions, process exit, or special
     * process types.
     */
    if (exe_len == -1) {
        printf("  Path   : unavailable\n");
        printf("  Reason : %s\n", strerror(errno));
        printf("  Trust  : cannot assess without executable path\n");
    } else {
        /*
         * readlink() does not append a null terminator.
         * Add it manually before printing the path as a C string.
         */
        exe_path[exe_len] = '\0';

        printf("  Path   : %s\n", exe_path);
        printf("  Trust  : %s\n", classify_executable_path(exe_path));
    }

    /*
     * Command line section.
     * /proc/<pid>/cmdline contains the command and arguments used to
     * launch the process.
     */
    printf("\nCommand line\n");
    printf("------------\n");

    char cmdline_path[256];
    char cmdline[512];

    snprintf(cmdline_path, sizeof(cmdline_path), "/proc/%ld/cmdline", pid);

    FILE *cmdline_file = fopen(cmdline_path, "r");

    /*
     * If the command line file cannot be opened, show the reason.
     */
    if (cmdline_file == NULL) {
        printf("  Command : unavailable\n");
        printf("  Reason  : %s\n", strerror(errno));
    } else {
        /*
         * Read raw bytes from cmdline.
         * fread() is used because arguments are separated by null bytes,
         * not by normal spaces or newlines.
         */
        size_t bytes_read = fread(cmdline, 1, sizeof(cmdline) - 1, cmdline_file);
        fclose(cmdline_file);

        if (bytes_read == 0) {
            printf("  Command : empty/unavailable\n");
        } else {
            /*
             * Add a final null terminator, then replace internal null
             * separators with spaces to make the command readable.
             */
            cmdline[bytes_read] = '\0';

            for (size_t i = 0; i < bytes_read; i++) {
                if (cmdline[i] == '\0') {
                    cmdline[i] = ' ';
                }
            }

            printf("  Command : %s\n", cmdline);
        }
    }

    /*
     * Return 0 to indicate successful execution.
     */
    return 0;
}
