import ApplicationServices
import Darwin

/// The only place AraUtils touches undocumented macOS functions.
///
/// Each symbol is looked up at run time and exposed as an optional, so a symbol that disappears
/// in a future macOS disables one capability instead of preventing launch. Callers must handle nil.
public enum PrivateSymbols {
    /// `_AXUIElementGetWindow`: the WindowServer id of the window an accessibility element belongs to.
    public typealias AXGetWindow = @convention(c) (AXUIElement, UnsafeMutablePointer<CGWindowID>) -> AXError
    /// `GetProcessForPID`: the legacy process serial number for a pid (needed by the SkyLight calls).
    public typealias GetProcessForPID = @convention(c) (pid_t, UnsafeMutablePointer<ProcessSerialNumber>) -> OSStatus
    /// `_SLPSSetFrontProcessWithOptions`: bring a process to the front, raising only one window.
    public typealias SetFrontProcess = @convention(c) (UnsafeMutablePointer<ProcessSerialNumber>, CGWindowID, UInt32) -> CGError
    /// `SLPSPostEventRecordTo`: deliver a raw event record to a process.
    public typealias PostEventRecord = @convention(c) (UnsafeMutablePointer<ProcessSerialNumber>, UnsafeMutablePointer<UInt8>) -> CGError
    /// `responsibility_get_pid_responsible_for_pid`: the process whose permissions apply to a pid.
    public typealias ResponsiblePID = @convention(c) (pid_t) -> pid_t

    /// `_AXUIElementCreateWithRemoteToken`: an accessibility element from its process and element id.
    public typealias AXCreateWithToken = @convention(c) (CFData) -> Unmanaged<AXUIElement>?
    /// `CGSMainConnectionID`: this process's connection to the WindowServer.
    public typealias MainConnection = @convention(c) () -> Int32
    /// `CGSCopyManagedDisplaySpaces`: the Spaces of every display.
    public typealias CopyDisplaySpaces = @convention(c) (Int32) -> Unmanaged<CFArray>?
    /// `CGSCopyWindowsWithOptionsAndTags`: the windows on some Spaces, filtered by options.
    public typealias CopyWindows = @convention(c) (
        Int32, UInt32, CFArray, UInt32, UnsafeMutablePointer<UInt64>, UnsafeMutablePointer<UInt64>
    ) -> Unmanaged<CFArray>?

    /// `CGSSetConnectionProperty`: a property of a connection to the WindowServer.
    public typealias SetConnectionProperty = @convention(c) (Int32, Int32, CFString, CFTypeRef) -> Int32

    /// `CGSGetSymbolicHotKeyValue`: character, key code and modifiers of a numbered macOS shortcut.
    public typealias GetSystemShortcut = @convention(c) (
        Int32, UnsafeMutablePointer<UInt16>?, UnsafeMutablePointer<UInt16>?, UnsafeMutablePointer<UInt32>?
    ) -> Int32
    /// `CGSIsSymbolicHotKeyEnabled`
    public typealias IsSystemShortcutEnabled = @convention(c) (Int32) -> Bool
    /// `CGSSetSymbolicHotKeyEnabled`: lasts beyond the end of this process.
    public typealias SetSystemShortcutEnabled = @convention(c) (Int32, Bool) -> Int32

    public static let axGetWindow: AXGetWindow? = lookup("_AXUIElementGetWindow")
    public static let getProcessForPID: GetProcessForPID? = lookup("GetProcessForPID")
    public static let setFrontProcess: SetFrontProcess? = lookup("_SLPSSetFrontProcessWithOptions")
    public static let postEventRecord: PostEventRecord? = lookup("SLPSPostEventRecordTo")
    public static let responsiblePID: ResponsiblePID? = lookup("responsibility_get_pid_responsible_for_pid")

    public static let axCreateWithToken: AXCreateWithToken? = lookup("_AXUIElementCreateWithRemoteToken")
    public static let mainConnection: MainConnection? = lookup("CGSMainConnectionID")
    public static let copyDisplaySpaces: CopyDisplaySpaces? = lookup("CGSCopyManagedDisplaySpaces")
    public static let copyWindows: CopyWindows? = lookup("CGSCopyWindowsWithOptionsAndTags")

    public static let setConnectionProperty: SetConnectionProperty? = lookup("CGSSetConnectionProperty")

    public static let getSystemShortcut: GetSystemShortcut? = lookup("CGSGetSymbolicHotKeyValue")
    public static let isSystemShortcutEnabled: IsSystemShortcutEnabled? = lookup("CGSIsSymbolicHotKeyEnabled")
    public static let setSystemShortcutEnabled: SetSystemShortcutEnabled? = lookup("CGSSetSymbolicHotKeyEnabled")

    /// Lets this process set the pointer while another app is active, as an overlay must. Without
    /// the symbol the pointer stays as it is.
    @discardableResult
    public static func allowPointerInBackground() -> Int32? {
        guard let connection = mainConnection?(), let set = setConnectionProperty else { return nil }
        return set(connection, connection, "SetsCursorInBackground" as CFString, kCFBooleanTrue)
    }

    /// `_SLPSSetFrontProcessWithOptions` mode: the request comes from the user.
    public static let frontProcessUserGenerated: UInt32 = 0x200

    /// Name and availability of every private symbol, for diagnostics.
    public static var report: [(name: String, available: Bool)] {
        [
            ("_AXUIElementGetWindow", axGetWindow != nil),
            ("GetProcessForPID", getProcessForPID != nil),
            ("_SLPSSetFrontProcessWithOptions", setFrontProcess != nil),
            ("SLPSPostEventRecordTo", postEventRecord != nil),
            ("responsibility_get_pid_responsible_for_pid", responsiblePID != nil),
            ("_AXUIElementCreateWithRemoteToken", axCreateWithToken != nil),
            ("CGSMainConnectionID", mainConnection != nil),
            ("CGSCopyManagedDisplaySpaces", copyDisplaySpaces != nil),
            ("CGSCopyWindowsWithOptionsAndTags", copyWindows != nil),
            ("CGSSetConnectionProperty", setConnectionProperty != nil),
            ("CGSGetSymbolicHotKeyValue", getSystemShortcut != nil),
            ("CGSIsSymbolicHotKeyEnabled", isSystemShortcutEnabled != nil),
            ("CGSSetSymbolicHotKeyEnabled", setSystemShortcutEnabled != nil),
        ]
    }

    private static func lookup<T>(_ name: String) -> T? {
        // RTLD_DEFAULT: search every image already loaded into the process.
        guard let pointer = dlsym(UnsafeMutableRawPointer(bitPattern: -2), name) else { return nil }
        return unsafeBitCast(pointer, to: T.self)
    }
}
