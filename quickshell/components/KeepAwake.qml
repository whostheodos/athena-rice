pragma Singleton
import Quickshell

// "Stay awake" switch. While on, each Bar holds a Wayland idle inhibitor, so
// hypridle neither blanks, locks nor suspends. Locking or suspending by hand
// still works. Survives a config reload, but always starts off after login.
Singleton {
    property alias on: saved.on
    function toggle() { saved.on = !saved.on; }

    PersistentProperties {
        id: saved
        reloadableId: "athenaKeepAwake"
        property bool on: false
    }
}
