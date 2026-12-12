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

    public static let axGetWindow: AXGetWindow? = lookup("_AXUIElementGetWindow")
    public static let getProcessForPID: GetProcessForPID? = lookup("GetProcessForPID")
    public static let setFrontProcess: SetFrontProcess? = lookup("_SLPSSetFrontProcessWithOptions")
    public static let postEventRecord: PostEventRecord? = lookup("SLPSPostEventRecordTo")
    public static let responsiblePID: ResponsiblePID? = lookup("responsibility_get_pid_responsible_for_pid")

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
        ]
    }

    private static func lookup<T>(_ name: String) -> T? {
        // RTLD_DEFAULT: search every image already loaded into the process.
        guard let pointer = dlsym(UnsafeMutableRawPointer(bitPattern: -2), name) else { return nil }
        return unsafeBitCast(pointer, to: T.self)
    }
}
