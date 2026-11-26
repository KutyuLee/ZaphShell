import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import ".."

Item {
    id: mgr

    required property var shellState

    property bool audioStreamPlaying: false
    readonly property bool mediaBlocksIdle: mgr.shellState.isAnyMprisPlaying || mgr.audioStreamPlaying

    onMediaBlocksIdleChanged: {
        if (mediaBlocksIdle) mgr.cancelIdleFade();
    }

    Process {
        id: audioProbeProc
        command: ["sh", "-c", "LC_ALL=C pactl list sink-inputs 2>/dev/null | awk '/^Sink Input/{if(u&&!m)f=1; u=0; m=0} /Corked: no/{u=1} /Mute: yes/{m=1} END{if(u&&!m)f=1; print f?1:0}'"]
        stdout: SplitParser {
            onRead: data => {
                mgr.audioStreamPlaying = String(data).trim() === "1";
            }
        }
    }

    Timer {
        id: audioProbeTimer
        interval: 3000
        repeat: true
        triggeredOnStart: true
        running: !mgr.shellState.awakeActive && !mgr.shellState.isScreenOff && (mgr.shellState.screenOffTimeoutMin > 0 || mgr.shellState.sleepTimeoutMin > 0)
        onTriggered: {
            if (!audioProbeProc.running) audioProbeProc.running = true;
        }
    }

    function cancelIdleFade() {
        screenOffCommitTimer.stop();
        mgr.shellState.idleFadeActive = false;
    }

    Connections {
        target: mgr.shellState
        function onAwakeActiveChanged() {
            if (mgr.shellState.awakeActive) mgr.cancelIdleFade();
        }
        function onScreenOffTimeoutMinChanged() {
            if (mgr.shellState.screenOffTimeoutMin <= 0) mgr.cancelIdleFade();
        }
    }

    Timer {
        id: screenOffCommitTimer
        interval: 5000
        repeat: false
        onTriggered: {
            if (!screenOffIdleMonitor.isIdle || mgr.shellState.awakeActive || mgr.mediaBlocksIdle || mgr.shellState.screenOffTimeoutMin <= 0) {
                mgr.shellState.idleFadeActive = false;
                return;
            }
            mgr.shellState.isScreenOff = true;
            if (mgr.shellState.lockOnScreenOff && !mgr.shellState.locked) {
                mgr.shellState.lockScreen();
            }
            Quickshell.execDetached([mgr.shellState.script("power-action.sh"), "dpms-off"]);
        }
    }

    IdleMonitor {
        id: screenOffIdleMonitor
        timeout: Math.max(5, mgr.shellState.screenOffTimeoutMin * 60 - 5)
        respectInhibitors: true
        enabled: !mgr.shellState.awakeActive && !mgr.mediaBlocksIdle && mgr.shellState.screenOffTimeoutMin > 0

        onIsIdleChanged: {
            if (isIdle) {
                if (!audioProbeProc.running) audioProbeProc.running = true;
                if (!mgr.shellState.awakeActive && !mgr.mediaBlocksIdle && !mgr.shellState.isScreenOff) {
                    mgr.shellState.idleFadeActive = true;
                    screenOffCommitTimer.restart();
                }
            } else {
                mgr.cancelIdleFade();
                if (mgr.shellState.isScreenOff) {
                    mgr.shellState.isScreenOff = false;
                    Quickshell.execDetached([mgr.shellState.script("power-action.sh"), "dpms-on"]);
                }
            }
        }
    }

    IdleMonitor {
        id: sleepIdleMonitor
        timeout: Math.max(30, mgr.shellState.sleepTimeoutMin * 60)
        respectInhibitors: true
        enabled: !mgr.shellState.awakeActive && !mgr.mediaBlocksIdle && mgr.shellState.sleepTimeoutMin > 0

        onIsIdleChanged: {
            if (isIdle && !mgr.shellState.awakeActive && !mgr.mediaBlocksIdle) {
                if (!mgr.shellState.locked) {
                    mgr.shellState.lockScreen();
                }
                Quickshell.execDetached([mgr.shellState.script("power-action.sh"), "suspend"]);
            }
        }
    }
}
