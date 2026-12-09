import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Hyprland
import Quickshell.Wayland

Item {
  id: root

  property var shell: null
  readonly property string home: Quickshell.env("HOME")
  readonly property string configPath: home + "/.config/omarchy/dim-it.json"
  readonly property string barForegroundScript: home + "/.config/omarchy/plugins/io.github.zmata535-dev.dim-it-omarchy/bar-foreground.py"
  readonly property string focusSnapshotScript: home + "/.config/omarchy/plugins/io.github.zmata535-dev.dim-it-omarchy/focus-snapshot.py"
  readonly property string stayAwakePath: home + "/.local/state/omarchy/indicators/stay-awake"
  property bool popupCardOpen: false
  property int displayDimSeconds: 60
  property int barDimSeconds: 60
  property string foregroundMode: "very-dark"
  property bool blinkClockEnabled: false
  property int blinkClockMode: 7
  property int blinkClockPhaseSeconds: 1
  property bool clockBlinkOwned: false
  property bool clockBlinkDurationFallback: false
  property int pendingClockBlinkMode: -1
  property int clockBlinkCommandMode: -1
  property bool barGrayTestActive: false
  property int barGrayTestMode: -1
  property int screensaverSeconds: 150
  property int monitorOffSeconds: 0
  property int lockSeconds: 300
  property bool actionIdle: false
  property bool screensaverStartedThisCycle: false
  property var screensaverWindows: ({})
  property int screensaverWindowCount: 0
  property int dimPercentage: 25
  property bool enabled: true
  property bool barColorDuringPlayback: false
  property double barWidgetStatusRevision: 0
  property bool stayAwake: false
  property int savedBrightness: 0
  property int queuedBrightnessPercent: -1
  property bool isDimmed: false
  property bool monitorWasTurnedOff: false
  property bool lockStartedThisCycle: false
  property bool omarchyIdleEnabled: false
  property bool omarchyIdleStatusLoaded: false
  property bool restartingIdleMonitors: false
  property string idleWindowAddress: ""
  property int idlePointerX: -1
  property int idlePointerY: -1
  property bool idleFocusSnapshotReady: false
  property bool focusRestorePending: false

  function restartIdleMonitors() {
    if (root.restartingIdleMonitors) return
    root.restartingIdleMonitors = true
    Qt.callLater(function() {
      root.restartingIdleMonitors = false
      if (actionIdleMonitor.enabled && actionIdleMonitor.isIdle && !root.actionIdle)
        root.beginActionIdle()
      else if (actionIdleMonitor.enabled && !actionIdleMonitor.isIdle && root.actionIdle)
        root.handleActionMonitorActive()
      root.notifyBarGrayState()
    })
  }

  function setPopupCardOpen(open) {
    root.popupCardOpen = open === true
    if (root.popupCardOpen) {
      root.checkOmarchyIdleStatus()
    }
    root.notifyBarWidgetStatus()
  }

  readonly property bool stayAwakeActive: stayAwake && omarchyIdleEnabled
  readonly property bool monitorShouldBeActive: enabled && !stayAwakeActive && omarchyIdleStatusLoaded
  readonly property int firstActionTimeoutSeconds: {
    var delays = [displayDimSeconds, barDimSeconds, monitorOffSeconds]
    if (!omarchyIdleEnabled) delays.push(screensaverSeconds, lockSeconds)
    var first = Infinity
    for (var i = 0; i < delays.length; i++)
      if (delays[i] > 0 && delays[i] < first) first = delays[i]
    return isFinite(first) ? first : 0
  }
  readonly property var mediaPlayers: Mpris.players ? Mpris.players.values : []
  readonly property bool playbackActive: {
    var players = root.mediaPlayers
    for (var i = 0; i < players.length; i++)
      if (players[i] && players[i].isPlaying) return true
    return false
  }
  readonly property bool barPlaybackOverrideActive: root.barColorDuringPlayback && root.playbackActive && root.monitorShouldBeActive
  readonly property bool barPlaybackIdle: playbackIdleMonitor.isIdle
  // Keep bar text and indicators readable while any bar popup is open.
  readonly property bool barGrayActive: root.barGrayTestActive || (!root.popupCardOpen
    && (root.barPlaybackIdle || barColorIdleMonitor.isIdle))

  function startBarGrayTest(mode) {
    if (!root.monitorShouldBeActive || root.barGrayTestActive) return
    var selectedMode = Math.round(Number(mode))
    root.barGrayTestMode = selectedMode >= 1 && selectedMode <= 15
      ? selectedMode : root.blinkClockMode
    root.barGrayTestActive = true
    root.notifyBarWidgetStatus()
  }

  function stopBarGrayTest() {
    if (!root.barGrayTestActive) return
    root.barGrayTestActive = false
    root.barGrayTestMode = -1
    root.notifyBarWidgetStatus()
  }

  function setBarGrayTestMode(mode) {
    var selectedMode = Math.round(Number(mode))
    if (!root.barGrayTestActive || selectedMode < 1 || selectedMode > 15
        || selectedMode === root.barGrayTestMode) return
    root.barGrayTestMode = selectedMode
    root.notifyBarGrayState()
  }

  function setBarGrayTestDuration(seconds) {
    var selectedDuration = Math.round(Number(seconds))
    if (!root.barGrayTestActive || selectedDuration < 1 || selectedDuration > 10
        || selectedDuration === root.blinkClockPhaseSeconds) return
    root.blinkClockPhaseSeconds = selectedDuration
  }

  function applyConfig(raw) {
    var parsed = null
    try { parsed = JSON.parse(String(raw || "")) } catch (e) { parsed = null }
    if (!parsed || typeof parsed !== "object") return
    var previousDimPercentage = dimPercentage
    displayDimSeconds = typeof parsed.displayDimSeconds === "number" && parsed.displayDimSeconds >= 5 && parsed.displayDimSeconds <= 18000
      ? Math.round(parsed.displayDimSeconds)
      : typeof parsed.dimSeconds === "number" && parsed.dimSeconds >= 5 && parsed.dimSeconds <= 3600
        ? Math.round(parsed.dimSeconds) : 60
    barDimSeconds = typeof parsed.barDimSeconds === "number" && parsed.barDimSeconds >= 1 && parsed.barDimSeconds <= 18000
      ? Math.round(parsed.barDimSeconds)
      : typeof parsed.dimSeconds === "number" && parsed.dimSeconds >= 1 && parsed.dimSeconds <= 3600
        ? Math.round(parsed.dimSeconds) : 60
    if (typeof parsed.foregroundMode === "string")
      foregroundMode = ["very-dark", "black"].indexOf(parsed.foregroundMode) >= 0
        ? parsed.foregroundMode : "very-dark"
    if (typeof parsed.blinkClockEnabled === "boolean") blinkClockEnabled = parsed.blinkClockEnabled
    if (typeof parsed.blinkClockMode === "number" && parsed.blinkClockMode >= 1 && parsed.blinkClockMode <= 15)
      blinkClockMode = Math.round(parsed.blinkClockMode)
    if (typeof parsed.blinkClockPhaseSeconds === "number" && parsed.blinkClockPhaseSeconds >= 1 && parsed.blinkClockPhaseSeconds <= 10)
      blinkClockPhaseSeconds = Math.round(parsed.blinkClockPhaseSeconds)
    screensaverSeconds = typeof parsed.screensaverSeconds === "number" && parsed.screensaverSeconds >= 0
      ? Math.round(parsed.screensaverSeconds) : screensaverSeconds
    screensaverSeconds = Math.min(1800, screensaverSeconds)
    monitorOffSeconds = typeof parsed.monitorOffSeconds === "number" && parsed.monitorOffSeconds >= 0
      ? Math.min(3600, Math.round(parsed.monitorOffSeconds)) : 0
    lockSeconds = typeof parsed.lockSeconds === "number" && parsed.lockSeconds >= 0
      ? Math.min(10800, Math.round(parsed.lockSeconds)) : lockSeconds
    if (typeof parsed.dimPercentage === "number" && parsed.dimPercentage >= 1 && parsed.dimPercentage <= 100)
      dimPercentage = Math.round(parsed.dimPercentage)
    if (typeof parsed.enabled === "boolean") enabled = parsed.enabled
    if (typeof parsed.barColorDuringPlayback === "boolean") barColorDuringPlayback = parsed.barColorDuringPlayback
    else if (typeof parsed.playbackTimerEnabled === "boolean") barColorDuringPlayback = parsed.playbackTimerEnabled
    if (root.isDimmed && root.savedBrightness > 0 && dimPercentage !== previousDimPercentage) {
      var target = Math.max(1, Math.round(root.savedBrightness * root.dimPercentage / 100))
      root.setDisplayBrightness(target)
    }
    if (root.isDimmed && displayDimSeconds <= 0) root.handleActive()
    if (root.monitorWasTurnedOff && monitorOffSeconds <= 0) root.restoreMonitor()
  }

  property FileView configFile: FileView {
    path: root.configPath
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      root.applyConfig(text())
      root.restartIdleMonitors()
    }
  }

  FileView {
    id: stayAwakeFile
    path: root.stayAwakePath
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.stayAwake = true
    onLoadFailed: root.stayAwake = false
  }

  function applyPluginStatus(raw) {
    var plugins = null
    try { plugins = JSON.parse(String(raw)) } catch (e) { plugins = null }
    if (!Array.isArray(plugins)) {
      omarchyIdleStatusLoaded = false
      return
    }
    for (var i = 0; i < plugins.length; i++) {
      if (plugins[i] && plugins[i].id === "omarchy.idle") {
        omarchyIdleEnabled = plugins[i].enabled === true
        omarchyIdleStatusLoaded = true
        return
      }
    }
    omarchyIdleStatusLoaded = false
  }

  function checkOmarchyIdleStatus() {
    if (!pluginStatusProcess.running) pluginStatusProcess.running = true
  }

  Process {
    id: pluginStatusProcess
    command: ["omarchy-shell", "shell", "listPlugins"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyPluginStatus(String(text || ""))
    }
    onExited: function(exitCode) {
      if (exitCode !== 0) root.omarchyIdleStatusLoaded = false
    }
  }

  function handleDimIdle() {
    if (!root.enabled || root.stayAwakeActive || root.isDimmed) return
    readBrightness.running = true
  }

  function handleActive() {
    if (!root.isDimmed || root.savedBrightness <= 0) return
    var restoreValue = root.savedBrightness
    root.isDimmed = false
    root.savedBrightness = 0
    root.setDisplayBrightness(restoreValue)
  }

  function setDisplayBrightness(percent) {
    var value = Math.max(1, Math.round(Number(percent) || 0))
    if (displayBrightnessProcess.running) {
      root.queuedBrightnessPercent = value
      return
    }
    displayBrightnessProcess.command = ["omarchy-brightness-display", "--no-osd", value + "%"]
    displayBrightnessProcess.running = true
  }

  function resetScreensaverWindows() {
    root.screensaverWindows = ({})
    root.screensaverWindowCount = 0
  }

  function beginActionIdle() {
    if (root.actionIdle || root.firstActionTimeoutSeconds <= 0) return
    root.idleFocusSnapshotReady = false
    root.idleWindowAddress = ""
    root.idlePointerX = -1
    root.idlePointerY = -1
    idleFocusSnapshotProcess.running = true
    root.actionIdle = true
    root.screensaverStartedThisCycle = false
    root.monitorWasTurnedOff = false
    root.lockStartedThisCycle = false
    root.resetScreensaverWindows()
  }

  function endActionIdle(reason) {
    var hadActionState = root.actionIdle || root.screensaverStartedThisCycle
    root.actionIdle = false
    root.screensaverStartedThisCycle = false
    root.lockStartedThisCycle = false
    root.resetScreensaverWindows()
    if (hadActionState) root.handleActive()
    root.restoreMonitor()
    if (reason === "activity" || reason === "screensaver-dismissed") {
      root.focusRestorePending = true
      root.maybeRestoreAppFocus()
    }
    // Idle monitors can report activity in different orders, so publish the
    // restored state directly as well as through the bar-color state change.
    if (reason === "activity" || reason === "screensaver-dismissed")
      root.notifyWakeStatus()
  }

  function restoreAppFocus() {
    if (!root.idleFocusSnapshotReady || !root.idleWindowAddress) return
    pointerFocusRestoreProcess.command = ["hyprctl", "dispatch", "movecursor",
      String(root.idlePointerX), String(root.idlePointerY)]
    pointerFocusRestoreProcess.running = true
  }

  function maybeRestoreAppFocus() {
    if (!root.focusRestorePending || !root.idleFocusSnapshotReady || monitorRestoreProcess.running) return
    root.focusRestorePending = false
    root.restoreAppFocus()
  }

  function handleActionMonitorActive() {
    if (!root.actionIdle) return
    if (root.screensaverStartedThisCycle && root.screensaverWindowCount > 0) return
    root.endActionIdle("activity")
  }

  function restoreMonitor() {
    if (!root.monitorWasTurnedOff) return false
    root.monitorWasTurnedOff = false
    monitorRestoreProcess.command = ["hyprctl", "dispatch", 'hl.dsp.dpms({ action = "enable" })']
    monitorRestoreProcess.running = true
    return true
  }

  function setScreensaverWindow(address, visible) {
    var key = String(address || "")
    if (!key) return
    var next = ({})
    var count = 0
    for (var existing in root.screensaverWindows) {
      if (existing !== key && root.screensaverWindows[existing]) {
        next[existing] = true
        count++
      }
    }
    if (visible) {
      next[key] = true
      count++
    }
    root.screensaverWindows = next
    root.screensaverWindowCount = count
  }

  function handleHyprlandEvent(event) {
    var name = String(event && event.name ? event.name : "")
    var parts = []
    try { parts = event && event.parse ? event.parse(name === "openwindow" ? 4 : 1) : [] } catch (e) {}
    if (name === "openwindow" && String(parts[2] || "") === "org.omarchy.screensaver") {
      root.setScreensaverWindow(String(parts[0] || ""), true)
      root.screensaverStartedThisCycle = true
    } else if (name === "closewindow") {
      var address = String(parts[0] || "")
      if (root.screensaverWindows[address]) {
        root.setScreensaverWindow(address, false)
        if (root.actionIdle && root.screensaverStartedThisCycle && root.screensaverWindowCount === 0)
          root.endActionIdle("screensaver-dismissed")
      }
    }
  }

  function restoreIdleEffects() {
    root.stopBarGrayTest()
    root.endActionIdle("disabled")
    root.handleActive()
  }

  onOmarchyIdleEnabledChanged: {
    if (omarchyIdleEnabled) root.screensaverStartedThisCycle = false
  }

  function launchScreensaver() {
    if (!root.monitorShouldBeActive || root.omarchyIdleEnabled || root.screensaverStartedThisCycle
        || root.lockStartedThisCycle
        || (root.lockSeconds > 0 && root.lockSeconds <= root.screensaverSeconds)) return
    root.screensaverStartedThisCycle = true
    Quickshell.execDetached(["omarchy-launch-screensaver"])
  }

  function startMonitorOff() {
    if (!root.monitorShouldBeActive || root.monitorWasTurnedOff) return
    root.monitorWasTurnedOff = true
    Quickshell.execDetached(["hyprctl", "dispatch", 'hl.dsp.dpms({ action = "disable" })'])
  }

  function startLock() {
    if (!root.monitorShouldBeActive || root.omarchyIdleEnabled || root.lockStartedThisCycle) return
    root.lockStartedThisCycle = true
    root.screensaverStartedThisCycle = false
    lockStatusProcess.command = ["omarchy-shell", "lock", "isLocked"]
    lockStatusProcess.running = true
  }

  function startDisplayDim() {
    if (!root.monitorShouldBeActive || root.displayDimSeconds <= 0 || root.isDimmed) return
    root.handleDimIdle()
  }

  IdleMonitor {
    id: actionIdleMonitor
    enabled: root.monitorShouldBeActive && !root.restartingIdleMonitors
      && root.firstActionTimeoutSeconds > 0
    timeout: root.firstActionTimeoutSeconds
    respectInhibitors: true
    onIsIdleChanged: {
      if (root.restartingIdleMonitors) return
      if (isIdle) root.beginActionIdle()
      else root.handleActionMonitorActive()
    }
    Component.onCompleted: if (isIdle && !root.restartingIdleMonitors) root.beginActionIdle()
  }

  Process {
    id: idleFocusSnapshotProcess
    command: ["python3", root.focusSnapshotScript]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var snapshot = null
        try { snapshot = JSON.parse(String(text || "")) } catch (e) { snapshot = null }
        var address = String(snapshot ? snapshot.address : "")
        var x = Number(snapshot ? snapshot.x : -1)
        var y = Number(snapshot ? snapshot.y : -1)
        if (!/^0x[0-9a-f]+$/i.test(address) || !Number.isInteger(x) || !Number.isInteger(y)) {
          root.idleFocusSnapshotReady = false
          root.focusRestorePending = false
          return
        }
        root.idleWindowAddress = address
        root.idlePointerX = x
        root.idlePointerY = y
        root.idleFocusSnapshotReady = true
        root.maybeRestoreAppFocus()
      }
    }
    onExited: function(exitCode) {
      if (exitCode !== 0) {
        root.idleFocusSnapshotReady = false
        root.focusRestorePending = false
      }
    }
  }

  Process {
    id: monitorRestoreProcess
    command: []
    onExited: function(exitCode) {
      if (exitCode !== 0) console.warn("Dim-It: could not re-enable the display after wake")
      root.maybeRestoreAppFocus()
    }
  }

  Process {
    id: pointerFocusRestoreProcess
    command: []
    onExited: function(exitCode) {
      if (exitCode !== 0) {
        console.warn("Dim-It: could not restore pointer position after wake")
        return
      }
      keyboardFocusRestoreProcess.command = ["hyprctl", "dispatch", "focuswindow",
        "address:" + root.idleWindowAddress]
      keyboardFocusRestoreProcess.running = true
    }
  }

  Process {
    id: keyboardFocusRestoreProcess
    command: []
    onExited: function(exitCode) {
      if (exitCode !== 0)
        console.warn("Dim-It: could not restore application keyboard focus after wake")
      root.idleFocusSnapshotReady = false
    }
  }

  IdleMonitor {
    id: barColorIdleMonitor
    enabled: root.monitorShouldBeActive && !root.restartingIdleMonitors
      && root.barDimSeconds > 0
    timeout: root.barDimSeconds
    respectInhibitors: true
  }

  IdleMonitor {
    id: displayDimMonitor
    enabled: root.monitorShouldBeActive && !root.restartingIdleMonitors
      && root.displayDimSeconds > 0
    timeout: root.displayDimSeconds
    respectInhibitors: true
    onIsIdleChanged: if (isIdle && !root.restartingIdleMonitors) root.startDisplayDim()
    Component.onCompleted: if (isIdle && !root.restartingIdleMonitors) root.startDisplayDim()
  }

  IdleMonitor {
    id: screensaverIdleMonitor
    enabled: root.monitorShouldBeActive && !root.restartingIdleMonitors && !root.omarchyIdleEnabled
      && root.screensaverSeconds > 0
    timeout: root.screensaverSeconds
    respectInhibitors: true
    onIsIdleChanged: if (isIdle && !root.restartingIdleMonitors) root.launchScreensaver()
    Component.onCompleted: if (isIdle && !root.restartingIdleMonitors) root.launchScreensaver()
  }

  IdleMonitor {
    id: monitorOffIdleMonitor
    enabled: root.monitorShouldBeActive && !root.restartingIdleMonitors
      && root.monitorOffSeconds > 0
    timeout: root.monitorOffSeconds
    respectInhibitors: true
    onIsIdleChanged: if (isIdle && !root.restartingIdleMonitors) root.startMonitorOff()
    Component.onCompleted: if (isIdle && !root.restartingIdleMonitors) root.startMonitorOff()
  }

  IdleMonitor {
    id: lockIdleMonitor
    enabled: root.monitorShouldBeActive && !root.restartingIdleMonitors && !root.omarchyIdleEnabled
      && root.lockSeconds > 0
    timeout: root.lockSeconds
    respectInhibitors: true
    onIsIdleChanged: if (isIdle && !root.restartingIdleMonitors) root.startLock()
    Component.onCompleted: if (isIdle && !root.restartingIdleMonitors) root.startLock()
  }

  IdleMonitor {
    id: playbackIdleMonitor
    enabled: root.barPlaybackOverrideActive && !root.restartingIdleMonitors
      && root.barDimSeconds > 0
    timeout: root.barDimSeconds
    respectInhibitors: false
    Component.onCompleted: if (isIdle && root.barPlaybackOverrideActive) root.notifyBarWidgetStatus()
  }

  Connections {
    target: Hyprland
    function onRawEvent(event) { root.handleHyprlandEvent(event) }
  }

  Process {
    id: readBrightness
    command: ["omarchy-brightness-display"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var current = parseInt(String(text || "").trim(), 10)
        if (isNaN(current) || current <= 1 || !root.isIdle) return
        root.savedBrightness = current
        root.isDimmed = true
        var target = Math.max(1, Math.round(current * root.dimPercentage / 100))
        root.setDisplayBrightness(target)
      }
    }
  }

  Process {
    id: displayBrightnessProcess
    command: []
    onExited: function(exitCode) {
      if (exitCode !== 0)
        console.warn("Dim-It: display brightness command failed with exit code " + exitCode)
      if (root.queuedBrightnessPercent >= 0) {
        var nextValue = root.queuedBrightnessPercent
        root.queuedBrightnessPercent = -1
        root.setDisplayBrightness(nextValue)
      }
    }
  }

  Process {
    id: lockStatusProcess
    command: []
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        if (String(text || "").trim() === "true") return
        if (!root.monitorShouldBeActive || !root.actionIdle || !root.lockStartedThisCycle) return
        lockProcess.command = ["omarchy-system-lock"]
        lockProcess.running = true
      }
    }
  }

  Process {
    id: lockProcess
    command: []
    onExited: function(exitCode, exitStatus) {
      if (exitCode !== 0) console.warn("Dim-It: native lock command failed with exit code " + exitCode)
    }
  }

  readonly property bool isIdle: root.actionIdle

  onMonitorShouldBeActiveChanged: {
    if (!monitorShouldBeActive) root.restoreIdleEffects()
  }

  function notifyBarGrayState() {
    var desiredMode = root.barGrayTestActive ? root.barGrayTestMode
      : root.barGrayActive && root.blinkClockEnabled ? root.blinkClockMode : 0
    if (clockBlinkProcess.running) {
      root.pendingClockBlinkMode = desiredMode
      return
    }
    if (desiredMode > 0 || root.clockBlinkOwned) {
      root.startClockBlinkCommand(desiredMode)
      return
    }
    root.publishBarGrayState()
  }

  function startClockBlinkCommand(mode) {
    root.clockBlinkCommandMode = mode
    root.clockBlinkDurationFallback = false
    clockBlinkProcess.command = mode > 0
      ? ["omarchy-shell", "zm.clock", "setBlinkModeWithDuration", String(mode), String(root.blinkClockPhaseSeconds)]
      : ["omarchy-shell", "zm.clock", "setBlinkMode", "0"]
    clockBlinkProcess.running = true
  }

  function publishBarGrayState() {
    if (root.barGrayActive) {
      root.notifyBarWidgetStatus()
    } else {
      root.notifyBarWidgetWake()
      root.restoreBarForeground()
    }
  }

  Process {
    id: clockBlinkProcess
    command: []
    onExited: function(exitCode) {
      var completedMode = root.clockBlinkCommandMode
      root.clockBlinkCommandMode = -1
      if (exitCode !== 0 && completedMode > 0 && !root.clockBlinkDurationFallback) {
        root.clockBlinkDurationFallback = true
        root.clockBlinkCommandMode = completedMode
        console.warn("Dim-It: clock duration IPC unavailable; using one-second phases")
        clockBlinkProcess.command = ["omarchy-shell", "zm.clock", "setBlinkMode", String(completedMode)]
        clockBlinkProcess.running = true
        return
      }
      root.clockBlinkDurationFallback = false
      if (exitCode === 0) root.clockBlinkOwned = completedMode > 0
      else console.warn("Dim-It: zm.clock blink command failed with exit code " + exitCode)
      if (root.pendingClockBlinkMode >= 0) {
        var nextMode = root.pendingClockBlinkMode
        root.pendingClockBlinkMode = -1
        if (nextMode > 0 || root.clockBlinkOwned) {
          root.startClockBlinkCommand(nextMode)
          return
        }
      }
      root.publishBarGrayState()
    }
  }

  onBlinkClockEnabledChanged: if (root.barGrayActive || root.clockBlinkOwned) notifyBarGrayState()
  onBlinkClockModeChanged: if (root.barGrayActive
    && (root.blinkClockEnabled || root.barGrayTestActive)) notifyBarGrayState()
  onBlinkClockPhaseSecondsChanged: if (root.barGrayActive) notifyBarGrayState()

  function notifyBarWidgetStatus() {
    root.barWidgetStatusRevision = Math.max(Date.now(), root.barWidgetStatusRevision + 1)
    Quickshell.execDetached(["omarchy-shell", "-q", "io.github.zmata535-dev.dim-it-omarchy", "setServiceStatus", JSON.stringify({
      isIdle: root.actionIdle && !root.popupCardOpen,
      barGrayTestActive: root.barGrayTestActive,
      barColorIdle: root.barGrayActive,
      statusRevision: root.barWidgetStatusRevision
    })])
  }

  function notifyBarWidgetWake() {
    root.barWidgetStatusRevision = Math.max(Date.now(), root.barWidgetStatusRevision + 1)
    Quickshell.execDetached(["omarchy-shell", "-q", "io.github.zmata535-dev.dim-it-omarchy", "setServiceStatus", JSON.stringify({
      isIdle: false,
      barGrayTestActive: false,
      barColorIdle: false,
      statusRevision: root.barWidgetStatusRevision
    })])
  }

  function notifyWakeStatus() {
    root.notifyBarGrayState()
  }

  function restoreBarForeground() {
    if (!root.barGrayActive && !barForegroundWakeRestoreProcess.running)
      barForegroundWakeRestoreProcess.running = true
  }

  Process {
    id: barForegroundWakeRestoreProcess
    command: ["python3", root.barForegroundScript, "restore"]
    onExited: function(exitCode) {
      if (exitCode !== 0)
        console.warn("Dim-It: final theme foreground restore failed with exit code " + exitCode)
    }
  }

  onActionIdleChanged: notifyBarWidgetStatus()
  onBarGrayActiveChanged: {
    if (restartingIdleMonitors) return
    notifyBarGrayState()
  }
  Component.onCompleted: {
    checkOmarchyIdleStatus()
    notifyBarGrayState()
    notifyBarWidgetStatus()
    restoreBarForeground()
  }

  IpcHandler {
    target: "dim-it.service"
    function reloadSettings(): void { root.configFile.reload() }
    function checkOmarchyIdle(): string {
      root.checkOmarchyIdleStatus()
      return "checking"
    }
    function setPopupCardOpen(value: string): string {
      root.setPopupCardOpen(value === "true")
      return root.popupCardOpen ? "open" : "closed"
    }
    function status(): string {
      return JSON.stringify({ enabled: root.enabled, stayAwake: root.stayAwakeActive,
        barGrayTestActive: root.barGrayTestActive,
        omarchyIdleEnabled: root.omarchyIdleEnabled,
        omarchyIdleStatusLoaded: root.omarchyIdleStatusLoaded,
        monitorShouldBeActive: root.monitorShouldBeActive,
        monitorWasTurnedOff: root.monitorWasTurnedOff,
        displayDimSeconds: root.displayDimSeconds, barDimSeconds: root.barDimSeconds,
        blinkClockEnabled: root.blinkClockEnabled, blinkClockMode: root.blinkClockMode,
        barGrayTestMode: root.barGrayTestMode,
        monitorOffSeconds: root.monitorOffSeconds, barColorDuringPlayback: root.barColorDuringPlayback,
        screensaverSeconds: root.screensaverSeconds,
        lockSeconds: root.lockSeconds,
        lockStartedThisCycle: root.lockStartedThisCycle,
        playbackActive: root.playbackActive,
        dimPercentage: root.dimPercentage,
        isDimmed: root.isDimmed,
        isIdle: root.isIdle && !root.popupCardOpen,
        barGrayActive: root.barGrayActive,
        firstActionTimeoutSeconds: root.firstActionTimeoutSeconds,
        actionIdleMonitorEnabled: actionIdleMonitor.enabled,
        actionIdleMonitorIsIdle: actionIdleMonitor.isIdle,
        barColorIdleMonitorEnabled: barColorIdleMonitor.enabled,
        barColorIdleMonitorIsIdle: barColorIdleMonitor.isIdle,
        displayDimMonitorEnabled: displayDimMonitor.enabled,
        displayDimMonitorIsIdle: displayDimMonitor.isIdle,
        screensaverIdleMonitorEnabled: screensaverIdleMonitor.enabled,
        screensaverIdleMonitorIsIdle: screensaverIdleMonitor.isIdle,
        monitorOffIdleMonitorEnabled: monitorOffIdleMonitor.enabled,
        monitorOffIdleMonitorIsIdle: monitorOffIdleMonitor.isIdle,
        lockIdleMonitorEnabled: lockIdleMonitor.enabled,
        lockIdleMonitorIsIdle: lockIdleMonitor.isIdle,
        playbackIdleMonitorEnabled: playbackIdleMonitor.enabled,
        playbackIdleMonitorIsIdle: playbackIdleMonitor.isIdle,
        statusRevision: root.barWidgetStatusRevision,
        barColorIdle: root.barGrayActive })
    }
    function startBarGrayTest(mode: int): void { root.startBarGrayTest(mode) }
    function stopBarGrayTest(): void { root.stopBarGrayTest() }
    function setBarGrayTestMode(mode: int): void { root.setBarGrayTestMode(mode) }
    function setBarGrayTestDuration(seconds: int): void { root.setBarGrayTestDuration(seconds) }
  }

  Component.onDestruction: {
    if (root.clockBlinkOwned || root.clockBlinkCommandMode > 0 || root.pendingClockBlinkMode > 0)
      Quickshell.execDetached(["omarchy-shell", "zm.clock", "setBlinkMode", "0"])
    root.restoreIdleEffects()
  }
}
