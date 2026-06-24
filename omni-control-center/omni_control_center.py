#!/usr/bin/env python3
from __future__ import annotations

import getpass # getpass is used for the username on the Home page, and it is a standard library module that should be available in all Python environments. It does not require any special permissions to import or use, so it is safe to include in the Control Center without additional checks.
import os # os is used for checking the effective user ID and for reading environment variables. It is a standard library module that should be available in all Python environments. The Control Center checks if the user is root at startup and advises against running with sudo, so it is safe to use os in this context without additional permission checks.
import platform # platform is used for detecting the operating system and architecture. It is a standard library module that should be available in all Python environments. The Control Center uses platform to display system information on the Home page, and it does not perform any privileged operations with it, so it is safe to include without additional permission checks.
import re # re (regex) is used for parsing the output of systemd-analyze to extract the boot time. It is a standard library module that should be available in all Python environments. The Control Center uses re to find the total boot time in the output, and it does not perform any privileged operations with it, so it is safe to include without additional permission checks.
import shlex # shlex is used for safely quoting command-line arguments when launching terminals or running commands. It is a standard library module that should be available in all Python environments. The Control Center uses shlex.quote to ensure that commands are properly escaped when passed to the terminal, and it does not perform any privileged operations with it, so it is safe to include without additional permission checks.
import shutil # shutil is used for checking if commands are available in the system PATH and for getting disk usage information. It is a standard library module that should be available in all Python environments. The Control Center uses shutil.which to check for the presence of commands like "omni" and "nmcli", and it uses shutil.disk_usage to get information about disk space. These operations do not require special permissions, so it is safe to include shutil without additional checks.
import socket # socket is used for getting the hostname of the device to display on the Home page. It is a standard library module that should be available in all Python environments. The Control Center uses socket.gethostname() to retrieve the device name, and it does not perform any privileged operations with it, so it is safe to include without additional permission checks.
import sys # sys is used for accessing command-line arguments and for exiting the application with a status code. It is a standard library module that should be available in all Python environments. The Control Center uses sys.argv to pass arguments to the QApplication and uses sys.exit to return an exit code from the main function. These operations do not require special permissions, so it is safe to include sys without additional checks.
import traceback # traceback is used for capturing and logging exceptions that occur during the execution of the Control Center. It is a standard library module that should be available in all Python environments. The Control Center uses traceback.format_exc() to get a string representation of the current exception when logging crashes or import errors, and it does not perform any privileged operations with it, so it is safe to include traceback without additional permission checks.
from pathlib import Path # pathlib is used for handling file paths in a more convenient and cross-platform way. It is a standard library module that should be available in all Python environments. The Control Center uses pathlib.Path to define paths for the application directory, log file, and UI file. These operations do not require special permissions, so it is safe to include pathlib without additional checks.

# .resolve() is used to get the absolute path of the current file, and .parent is used to get the directory containing the file. This allows the Control Center to locate its resources (like the log file and UI file) relative to its own location, which is important for portability and ease of deployment. The log file is used for recording crashes and errors, while the UI file is used for defining the layout of the application using Qt Designer. Both of these files are essential for the proper functioning of the Control Center, and using pathlib makes it easier to manage these paths in a clean and readable way.
APP_DIR = Path(__file__).resolve().parent
LOG_FILE = APP_DIR / "omni_control_center.log"
UI_FILE = APP_DIR / "omni_control_center.ui"
ICON_FILE = APP_DIR / "app_icon.svg"
EMBLEM_FILE = APP_DIR / "omni-o-emblem-burgundy.svg"


try:
    from PyQt5 import QtCore, QtGui, QtWidgets, uic
except Exception:
    LOG_FILE.write_text("Failed to import PyQt5.\n\n" + traceback.format_exc(), encoding="utf-8")
    # Re-raise the same error after logging it, so the app fails loudly instead of hiding the problem.
    raise

APP_ROWS = [
    # (display_name, command_name, role)
    ("NetSurf GTK", "netsurf-gtk", "Browser"),
    ("Thunar", "thunar", "File manager"),
    ("Mousepad", "mousepad", "Text editor"),
    ("Ristretto", "ristretto", "Image viewer"),
    ("Atril", "atril", "PDF viewer"),
    ("Xarchiver", "xarchiver", "Archive manager"),
]

INSTALL_GROUPS = {
    "Browser": ["netsurf-gtk"],
    "Office tools": ["abiword", "gnumeric"],
    "Media player": ["parole"],
    "Code editor": ["geany"],
}

SERVICE_ROWS = [
    ("NetworkManager", "NetworkManager", "Ethernet/Wi-Fi management"),
    ("LightDM", "lightdm", "Graphical login/session"),
    ("Plymouth", "plymouth", "Boot splash"),
    ("ModemManager", "ModemManager", "Mobile broadband support"),
]


def has_command(name: str) -> bool:
    # command checks in one place so button handlers stay readable. shutil.which is a reliable way to check if a command is available in the system PATH, and it does not require executing the command or checking for specific files. This function is used throughout the Control Center to determine if certain tools (like "omni", "nmcli", or terminal emulators) are available before attempting to use them, which helps prevent errors and provides better user feedback when a command is missing.
    return shutil.which(name) is not None


class OmniControlCenter(QtWidgets.QMainWindow):
    def __init__(self):
        super().__init__()
        uic.loadUi(str(UI_FILE), self)
        self.apply_window_icon()

        #QButtonGroup is used to manage the navigation buttons in the Control Center. It ensures that only one button can be selected at a time, providing a clear and consistent user interface. By setting the group to exclusive, it automatically handles the selection state of the buttons, so when one button is clicked, any previously selected button is deselected. This simplifies the logic for managing the navigation state and keeps the UI behavior intuitive for users.
        self.nav_group = QtWidgets.QButtonGroup(self)
        self.nav_group.setExclusive(True)

        # This list keeps track of running QProcess instances for asynchronous commands. It allows the Control Center to manage these processes, such as terminating them if needed or ensuring they are properly cleaned up after completion. By maintaining this list, the Control Center can prevent orphaned processes and ensure that resources are released appropriately, which is especially important for long-running or potentially hanging commands.
        self.running_commands: list[QtCore.QProcess] = []

        # Boot time is useful, but not important enough to query at startup.
        self.boot_time_requested = False

        self.pages = [
            (self.navHomeButton, 0, "Home", "System overview and quick access"),
            (self.navApplicationsButton, 1, "Applications", "Installed tools, optional packages, and updates"),
            (self.navSystemButton, 2, "System", "Performance, boot time, and service overview"),
            (self.navInspectorButton, 3, "Inspector", "Process lookup and plain-language explanations"),
            (self.navNetworkButton, 4, "Network", "Connection status"),
            (self.navAboutButton, 5, "About", "Omni OS project information"),
        ]

        self.setup_navigation()
        self.setup_actions()
        self.setup_tables()

        # Startup stays intentionally light: only cheap /proc and /etc reads.
        # Anything that can wait for a user click is connected below instead.
        self.show_page(0)
        self.refresh_overview()
        self.prepare_slow_sections()

    def apply_window_icon(self):
        # Load the app icon from disk once the Qt window exists.
        if not ICON_FILE.exists():
            return

        icon = QtGui.QIcon(str(ICON_FILE))
        if icon.isNull():
            return

        self.setWindowIcon(icon)

        app = QtWidgets.QApplication.instance()
        if app is not None:
            app.setWindowIcon(icon)

    def setup_navigation(self):
        for button, index, title, subtitle in self.pages:
            # Add each navigation button to the QButtonGroup with its corresponding index. This allows the Control Center to manage the selection state of the buttons and ensure that only one button is active at a time. The lambda function connected to the button's clicked signal captures the index, title, and subtitle for the page, allowing the show_page method to update the main content area accordingly when a button is clicked.
            self.nav_group.addButton(button, index)
            button.clicked.connect(
                # lambda delays the page switch until the click event, and it captures the current index, title, and subtitle for that page. This way, when a user clicks a navigation button, the show_page method is called with the correct parameters to update the displayed content and section titles in the Control Center.
                lambda checked=False, page=index, t=title, s=subtitle: self.show_page(page, t, s)
            )

    def setup_actions(self):
        # These connections are the backend map for the Designer file.
        self.homeRefreshInfoButton.clicked.connect(self.refresh_overview)
        self.homeOpenInspectorButton.clicked.connect(lambda: self.show_page(3))
        self.homeOpenTerminalButton.clicked.connect(self.open_terminal)
        self.homeUpdateButton.clicked.connect(self.update_system)

        self.checkUpdatesButton.clicked.connect(self.check_updates)
        self.inspectButton.clicked.connect(self.inspect_process)
        self.inspectInputLineEdit.returnPressed.connect(self.inspect_process)
        self.networkRefreshButton.clicked.connect(self.refresh_network)
        self.searchLineEdit.returnPressed.connect(self.search_pages)
        self.systemTabs.currentChanged.connect(self.system_tab_changed)

        self.installBrowserButton.clicked.connect(lambda: self.install_group("Browser"))
        self.installOfficeButton.clicked.connect(lambda: self.install_group("Office tools"))
        self.installMediaButton.clicked.connect(lambda: self.install_group("Media player"))
        self.installCodeButton.clicked.connect(lambda: self.install_group("Code editor"))

    def system_tab_changed(self, index: int) -> None:
        # Index 1 is the Boot tab. Only query systemd when that tab is visible.
        if index == 1 and self.mainStackedWidget.currentIndex() == 2:
            self.refresh_boot_time()

    def setup_tables(self) -> None:
        for table in (self.installedAppsTable, self.servicesTable):
            table.setEditTriggers(QtWidgets.QAbstractItemView.NoEditTriggers)
            table.setSelectionBehavior(QtWidgets.QAbstractItemView.SelectRows)
            table.verticalHeader().setDefaultSectionSize(28)
            table.horizontalHeader().setStretchLastSection(True)

    def show_page(self, index: int, title: str | None = None, subtitle: str | None = None) -> None:
        button, _, default_title, default_subtitle = self.pages[index]
        self.mainStackedWidget.setCurrentIndex(index)
        self.nav_group.button(index).setChecked(True)
        self.sectionTitleLabel.setText(title or default_title)
        self.sectionSubtitleLabel.setText(subtitle or default_subtitle)
        self.statusBar().showMessage(f"{button.text()} selected", 2500)
        if index == 2 and self.systemTabs.currentIndex() == 1:
            self.refresh_boot_time()

    def refresh_all(self) -> None:
        self.refresh_overview()

    def refresh_overview(self) -> None:
        self.refresh_home()
        self.refresh_performance()

    def prepare_slow_sections(self) -> None:
        self.bootTimeValueLabel.setText("Open Boot tab to check")
        self.fill_table(
            self.installedAppsTable,
            ["Application", "Role", "Status"],
            [(name, role, self.command_status(command)) for name, command, role in APP_ROWS],
        )
        self.fill_table(
            self.servicesTable,
            ["Service", "Purpose", "Status"],
            [(name, purpose, self.service_status(service)) for name, service, purpose in SERVICE_ROWS],
        )
        self.networkBackendValueLabel.setText("NetworkManager")
        self.ethernetStatusValueLabel.setText("Click Refresh")
        self.wifiStatusValueLabel.setText("Click Refresh")
        self.activeConnectionValueLabel.setText("Click Refresh")

    def refresh_home(self) -> None:
        # Home uses local files and environment variables only.
        # That keeps the first screen responsive even on slow machines.
        os_info = self.read_os_release()
        desktop = os.environ.get("XDG_CURRENT_DESKTOP") or os.environ.get("DESKTOP_SESSION") or "XFCE"

        self.homeDeviceValueLabel.setText(socket.gethostname() or "omni")
        self.homeOSValueLabel.setText("Omni OS")
        self.homeBaseValueLabel.setText(self.base_label(os_info))
        self.homeDesktopValueLabel.setText(desktop)
        self.homeUserValueLabel.setText(getpass.getuser())
        self.homeStatusValueLabel.setText("Ready")
        self.aboutVersionValueLabel.setText("Omni CLI v0.1")
        self.aboutBaseValueLabel.setText(self.base_label(os_info, compact=True))

    def refresh_performance(self) -> None:
        # Performance values come from Linux interfaces instead of shelling out.
        # It is faster, easier to test, and less likely to freeze a small system.
        self.ramUsageValueLabel.setText(self.ram_usage())
        self.cpuUsageValueLabel.setText(self.cpu_usage())
        self.diskUsageValueLabel.setText(self.disk_usage())
        self.uptimeValueLabel.setText(self.uptime())

    def refresh_boot_time(self) -> None:
        if self.boot_time_requested:
            return
        self.boot_time_requested = True

        if not has_command("systemd-analyze"):
            self.bootTimeValueLabel.setText("systemd-analyze not found")
            return

        # systemd-analyze is a helper process, so run it asynchronously.
        # The UI should never wait on command-line tools directly.
        self.bootTimeValueLabel.setText("Checking...")
        self.run_command_async(
            ["systemd-analyze", "time"],
            self.set_boot_time,
            timeout_ms=5000,
            env={"SYSTEMD_PAGER": "", "SYSTEMD_COLORS": "0", "LC_ALL": "C"},
        )

    def set_boot_time(self, code: int, output: str) -> None:
        if code != 0 or not output:
            # Let a later tab switch retry. A failed command should not poison
            # the whole session, especially while testing in live media.
            self.boot_time_requested = False
            self.bootTimeValueLabel.setText("Not detected")
            self.statusBar().showMessage(output or "Boot time was not detected", 4000)
            return

        boot_time = self.parse_boot_time(output)
        if boot_time:
            self.bootTimeValueLabel.setText(f"{boot_time} total")
            return

        # If systemd changes the wording, show the first useful line rather than
        # hiding the command result. This makes field testing less mysterious.
        self.bootTimeValueLabel.setText(output.splitlines()[0])

    def refresh_network(self) -> None:
        # NetworkManager status is user-requested, so it can safely use nmcli.
        self.networkBackendValueLabel.setText("NetworkManager")
        self.ethernetStatusValueLabel.setText("Checking...")
        self.wifiStatusValueLabel.setText("Checking...")
        self.activeConnectionValueLabel.setText("Checking...")
        self.run_command_async(
            ["nmcli", "-t", "-f", "DEVICE,TYPE,STATE,CONNECTION", "device", "status"],
            self.set_network_status,
            timeout_ms=5000,
        )

    def set_network_status(self, code: int, output: str) -> None:
        if code != 0:
            self.ethernetStatusValueLabel.setText("Not detected")
            self.wifiStatusValueLabel.setText("Not detected")
            self.activeConnectionValueLabel.setText("Not detected")
            self.statusBar().showMessage(output, 4000)
            return

        ethernet = "Not connected"
        wifi = "Not connected"
        active = "None"

        for line in output.splitlines():
            parts = line.split(":", 3)
            if len(parts) != 4:
                continue
            device, kind, state, connection = parts
            label = f"{device}: {state}"
            if connection and connection != "--":
                label += f" ({connection})"
            if kind == "ethernet" and ethernet == "Not connected":
                ethernet = label
            if kind == "wifi" and wifi == "Not connected":
                wifi = label
            if state == "connected" and connection and connection != "--" and active == "None":
                active = connection

        self.ethernetStatusValueLabel.setText(ethernet)
        self.wifiStatusValueLabel.setText(wifi)
        self.activeConnectionValueLabel.setText(active)

    def check_updates(self) -> None:
        # apt can be slow, so update checks happen only after a button click.
        self.show_page(1)
        self.applicationsTabs.setCurrentIndex(2)
        self.updatesStatusLabel.setText("Checking...")
        self.run_command_async(["apt", "list", "--upgradable"], self.set_update_status, timeout_ms=20000)

    def set_update_status(self, code: int, output: str) -> None:
        if code != 0:
            self.updatesStatusLabel.setText("Unable to check")
            self.statusBar().showMessage(output, 5000)
            return

        packages = [
            line
            for line in output.splitlines()
            if line and not line.startswith("Listing...") and not line.startswith("WARNING:")
        ]
        count = len(packages)
        self.updatesStatusLabel.setText("Up to date" if count == 0 else f"{count} package(s) available")

    def inspect_process(self) -> None:
        # Validate the PID before calling Omni. The C inspector gives deeper
        # process details, but the GUI can catch simple input mistakes first.
        pid = self.inspectInputLineEdit.text().strip()
        if not pid:
            self.inspectOutputTextEdit.setPlainText("Usage: omni inspect <pid>")
            return
        if not pid.isdigit() or int(pid) <= 0:
            self.inspectOutputTextEdit.setPlainText("PID must be a positive number.")
            return
        if not has_command("omni"):
            self.inspectOutputTextEdit.setPlainText("Omni CLI was not found. Build or install the omni command first.")
            return

        if self.inspect_needs_admin(pid):
            # Do not pipe sudo prompts into the GUI. A real terminal is clearer
            # and matches how the Omni CLI already asks for permission.
            command = f"omni inspect {shlex.quote(pid)}"
            self.inspectOutputTextEdit.setPlainText(
                "This process belongs to another user, so Omni needs administrator permission.\n"
                "Opening a terminal for sudo..."
            )
            self.launch_terminal(command)
            return

        self.inspectOutputTextEdit.setPlainText("Inspecting...")
        self.run_command_async(["omni", "inspect", pid], self.set_inspect_output, timeout_ms=8000)

    def set_inspect_output(self, code: int, output: str) -> None:
        if code == 0:
            self.inspectOutputTextEdit.setPlainText(output)
        else:
            self.inspectOutputTextEdit.setPlainText(output or f"omni inspect exited with code {code}.")

    def run_command_async(
        self,
        command: list[str],
        callback,
        timeout_ms: int = 5000,
        env: dict[str, str] | None = None,
    ) -> None:
        # This helper is the safety rail for external commands.
        # It keeps the Qt event loop free, captures output, and enforces a timeout.
        if not command or not has_command(command[0]):
            callback(127, f"Command not found: {command[0] if command else 'unknown'}")
            return

        process = QtCore.QProcess(self)
        process.setProgram(command[0])
        process.setArguments(command[1:])
        process.setProcessChannelMode(QtCore.QProcess.MergedChannels)
        if env:
            environment = QtCore.QProcessEnvironment.systemEnvironment()
            for key, value in env.items():
                environment.insert(key, value)
            process.setProcessEnvironment(environment)

        timer = QtCore.QTimer(process)
        timer.setSingleShot(True)
        completed = False

        def stop_process() -> None:
            # A timed-out helper should not keep the UI waiting forever.
            if process.state() != QtCore.QProcess.NotRunning:
                process.kill()

        def complete(exit_code: int, output: str) -> None:
            nonlocal completed
            if completed:
                return
            completed = True
            # All exits pass through here, including failed starts and timeouts.
            timer.stop()
            if process in self.running_commands:
                self.running_commands.remove(process)
            process.deleteLater()
            callback(exit_code, output)

        def finish(exit_code: int, _status: QtCore.QProcess.ExitStatus) -> None:
            output = bytes(process.readAllStandardOutput()).decode(errors="replace").strip()
            complete(exit_code, output)

        def fail(_error: QtCore.QProcess.ProcessError) -> None:
            complete(1, process.errorString())

        timer.timeout.connect(stop_process)
        process.errorOccurred.connect(fail)
        process.finished.connect(finish)
        process.start()
        self.running_commands.append(process)
        timer.start(timeout_ms)

    def inspect_needs_admin(self, pid: str) -> bool:
        # On Linux, /proc/<pid> is owned by the same user that owns the process.
        # If it is not our UID, Omni may need sudo to inspect it fully.
        if not hasattr(os, "geteuid"):
            return False

        proc_dir = Path("/proc") / pid
        if not proc_dir.exists():
            return False

        current_uid = os.geteuid()
        if current_uid == 0:
            return False

        try:
            return proc_dir.stat().st_uid != current_uid
        except OSError:
            return False

    def update_system(self) -> None:
        # Package operations are interactive and privileged, so launch a terminal.
        if has_command("omni"):
            command = "omni update && omni upgrade"
        else:
            command = "sudo apt update && sudo apt upgrade"

        if self.confirm("Update system", f"Open a terminal and run:\n\n{command}"):
            self.launch_terminal(command)

    def install_group(self, group: str) -> None:
        # Keep package groups small and explicit so the UI stays easy to audit.
        packages = INSTALL_GROUPS[group]
        package_args = " ".join(shlex.quote(package) for package in packages)
        command = f"omni install {package_args}" if has_command("omni") else f"sudo apt install {package_args}"

        if self.confirm(f"Install {group}", f"Open a terminal and run:\n\n{command}"):
            self.launch_terminal(command)

    def open_terminal(self) -> None:
        for terminal, args in self.terminal_options():
            if has_command(terminal) and QtCore.QProcess.startDetached(terminal, args):
                return
        self.message("Terminal not found", "No supported terminal emulator was found.")

    def launch_terminal(self, command: str) -> None:
        # The terminal stays open after the command so errors are not lost.
        script = (
            "set +e; "
            f"{command}; "
            "code=$?; "
            "echo; "
            "echo Exit code: $code; "
            "echo Press Enter to close...; "
            "read _; "
            "exit $code"
        )
        for terminal, args in self.terminal_command_options(script):
            if has_command(terminal) and QtCore.QProcess.startDetached(terminal, args):
                return
        self.message("Terminal not found", f"Run this command manually:\n\n{command}")

    def search_pages(self) -> None:
        query = self.searchLineEdit.text().strip().lower()
        targets = {
            "home": (0, None),
            "overview": (0, 0),
            "quick": (0, 1),
            "applications": (1, None),
            "installed": (1, 0),
            "available": (1, 1),
            "updates": (1, 2),
            "system": (2, None),
            "performance": (2, 0),
            "boot": (2, 1),
            "services": (2, 2),
            "inspector": (3, None),
            "process": (3, 0),
            "network": (4, None),
            "about": (5, None),
            "project": (5, 1),
        }

        for word, target in targets.items():
            if query and query in word:
                self.show_page(target[0])
                if target[1] is not None:
                    [self.homeTabs, self.applicationsTabs, self.systemTabs, self.inspectorTabs, self.networkTabs, self.aboutTabs][
                        target[0]
                    ].setCurrentIndex(target[1])
                return

        self.statusBar().showMessage("No matching page found", 3000)

    def fill_table(self, table: QtWidgets.QTableWidget, headers: list[str], rows: list[tuple[str, ...]]) -> None:
        table.setRowCount(len(rows))
        table.setColumnCount(len(headers))
        table.setHorizontalHeaderLabels(headers)

        for row_index, row in enumerate(rows):
            for column_index, text in enumerate(row):
                item = QtWidgets.QTableWidgetItem(text)
                item.setFlags(item.flags() & ~QtCore.Qt.ItemIsEditable)
                table.setItem(row_index, column_index, item)

        table.resizeColumnsToContents()
        table.horizontalHeader().setStretchLastSection(True)

    def confirm(self, title: str, text: str) -> bool:
        answer = QtWidgets.QMessageBox.question(
            self,
            title,
            text,
            QtWidgets.QMessageBox.Yes | QtWidgets.QMessageBox.No,
            QtWidgets.QMessageBox.No,
        )
        return answer == QtWidgets.QMessageBox.Yes

    def message(self, title: str, text: str) -> None:
        QtWidgets.QMessageBox.information(self, title, text)

    @staticmethod
    def read_os_release() -> dict[str, str]:
        path = Path("/etc/os-release")
        if not path.exists():
            return {}

        values = {}
        for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
            if "=" in line:
                key, value = line.split("=", 1)
                values[key] = value.strip().strip('"')
        return values

    @staticmethod
    def base_label(os_info: dict[str, str], compact: bool = False) -> str:
        machine = platform.machine()
        arch = {"i686": "i386", "x86_64": "amd64"}.get(machine, machine or "unknown")

        if os_info.get("ID") == "debian":
            if os_info.get("VERSION_CODENAME") == "bookworm":
                return f"Debian 12 {arch}" if compact else f"Debian 12 Bookworm {arch}"
            return f"Debian {os_info.get('VERSION', '').strip()} {arch}".strip()

        return f"{platform.system()} {platform.release()} {machine}".strip()

    @staticmethod
    def command_status(command: str) -> str:
        # Installed application rows do not need apt. For launchable desktop
        # tools, finding the binary in PATH is enough for the Control Center.
        return "Installed" if has_command(command) else "Not installed"

    @staticmethod
    def service_status(service: str) -> str:
        # This checks whether the unit is present, not whether it is currently
        # active. That keeps the Services tab fast and avoids shelling out.
        unit_name = f"{service}.service"
        unit_dirs = (
            Path("/etc/systemd/system"),
            Path("/run/systemd/system"),
            Path("/usr/lib/systemd/system"),
            Path("/lib/systemd/system"),
        )

        for unit_dir in unit_dirs:
            if (unit_dir / unit_name).exists():
                return "Installed"
        return "Not installed"

    @staticmethod
    def parse_boot_time(output: str) -> str | None:
        # Typical systemd output:
        # Startup finished in 1.2s (kernel) + 3.4s (userspace) = 4.6s ...
        # The total appears after "=", so this parser keeps that rule obvious.
        for line in output.splitlines():
            if "=" not in line:
                continue
            total_text = line.rsplit("=", 1)[1].strip()
            match = re.match(r"((?:\d+min\s+)?\d+(?:\.\d+)?(?:ms|s))", total_text)
            if match:
                return match.group(1)
            if total_text:
                return total_text.split()[0]
        return None

    @staticmethod
    def ram_usage() -> str:
        info = OmniControlCenter.read_meminfo()
        total = info.get("MemTotal")
        available = info.get("MemAvailable")
        if not total or available is None:
            return "Not detected"

        used = total - available
        return f"{used // 1024} MB / {total // 1024} MB"

    @staticmethod
    def read_meminfo() -> dict[str, int]:
        path = Path("/proc/meminfo")
        if not path.exists():
            return {}

        values = {}
        for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
            parts = line.replace(":", "").split()
            if len(parts) >= 2 and parts[1].isdigit():
                values[parts[0]] = int(parts[1])
        return values

    @staticmethod
    def read_cpu_times() -> tuple[int, int] | None:
        path = Path("/proc/stat")
        if not path.exists():
            return None

        try:
            first_line = path.read_text(encoding="utf-8", errors="replace").splitlines()[0]
        except (OSError, IndexError):
            return None

        parts = first_line.split()
        if len(parts) < 5 or parts[0] != "cpu":
            return None

        try:
            values = [int(value) for value in parts[1:]]
        except ValueError:
            return None

        idle = values[3] + (values[4] if len(values) > 4 else 0)
        total = sum(values)
        return idle, total

    @staticmethod
    def cpu_usage() -> str:
        sample = OmniControlCenter.read_cpu_times()
        if sample is None:
            return "Not detected"

        idle, total = sample
        if total <= 0:
            return "Not detected"

        percent = (1.0 - idle / total) * 100
        return f"{percent:.0f}%"

    @staticmethod
    def disk_usage() -> str:
        try:
            usage = shutil.disk_usage("/")
        except OSError:
            return "Not detected"

        used = usage.total - usage.free
        return f"{used // (1024 ** 3)} GB / {usage.total // (1024 ** 3)} GB"

    @staticmethod
    def uptime() -> str:
        path = Path("/proc/uptime")
        if not path.exists():
            return "Not detected"

        seconds = int(float(path.read_text(encoding="utf-8", errors="replace").split()[0]))
        days, seconds = divmod(seconds, 86400)
        hours, seconds = divmod(seconds, 3600)
        minutes, _ = divmod(seconds, 60)

        if days:
            return f"{days}d {hours}h {minutes}m"
        if hours:
            return f"{hours}h {minutes}m"
        return f"{minutes}m"

    @staticmethod
    def terminal_options() -> list[tuple[str, list[str]]]:
        return [
            ("xfce4-terminal", []),
            ("x-terminal-emulator", []),
            ("xterm", []),
            ("lxterminal", []),
            ("mate-terminal", []),
            ("gnome-terminal", []),
            ("konsole", []),
        ]

    @staticmethod
    def terminal_command_options(script: str) -> list[tuple[str, list[str]]]:
        quoted = shlex.quote(script)
        return [
            ("xfce4-terminal", ["--hold", "-e", f"bash -lc {shlex.quote(script)}"]),
            ("x-terminal-emulator", ["-e", f"bash -lc {quoted}"]),
            ("xterm", ["-hold", "-e", "bash", "-lc", script]),
            ("lxterminal", ["-e", "bash", "-lc", script]),
            ("mate-terminal", ["--", "bash", "-lc", script]),
            ("gnome-terminal", ["--", "bash", "-lc", script]),
            ("konsole", ["-e", "bash", "-lc", script]),
        ]


def main() -> int:
    try:
        if hasattr(os, "geteuid") and os.geteuid() == 0:
            print("Do not run Omni Control Center with sudo.", file=sys.stderr)
            print("Run it as your normal desktop user: ./run_omni_control_center.sh", file=sys.stderr)
            return 1

        app = QtWidgets.QApplication(sys.argv)
        window = OmniControlCenter()
        window.show()
        return app.exec_()
    except Exception:
        LOG_FILE.write_text("Omni Control Center crashed.\n\n" + traceback.format_exc(), encoding="utf-8")
        print(f"Omni Control Center crashed. Details were written to: {LOG_FILE}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
