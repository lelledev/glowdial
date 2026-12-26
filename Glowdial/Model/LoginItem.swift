import ServiceManagement

/// Opens the app at login, only if the person turns it on. They can also change this in System Settings.
enum LoginItem {
    static var status: SMAppService.Status { SMAppService.mainApp.status }

    static func setEnabled(_ isEnabled: Bool) throws {
        try isEnabled ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
    }
}
