import Quickshell
import Quickshell.Io
import "components"
import "panels"

ShellRoot {
    Variants {
        model: Quickshell.screens
        Wallpaper { modelData: modelData }
    }

    Variants {
        model: Quickshell.screens
        Bar {
            modelData: modelData
            onToggleControl: (side, section) => cc.toggle(side, section)
        }
    }

    ControlCenter { id: cc }
    Launcher { id: launcher }
    Osd {
        suppressed: cc.open
        onBrightnessChanged: cc.syncBrightness(brightness)
    }

    IpcHandler {
        target: "athena"

        function toggleControl(): void { cc.toggle(); }
        function openControl(): void { cc.show(); }
        function closeControl(): void { cc.close(); }
        function openStudy(): void { cc.show("right", "study"); }
        function toggleStudyTimer(): void { StudyStore.toggle(); }
        function toggleKeepAwake(): void { KeepAwake.toggle(); }
        function toggleLauncher(): void { launcher.toggle(); }
        function openLauncher(): void { launcher.show(); }
        function closeLauncher(): void { launcher.close(); }
        function nextTheme(): void {
            Quickshell.execDetached([Theme.repo + "/scripts/theme.sh", "cycle"]);
        }
    }
}
