import CoreGraphics
import Foundation
import IOKit

/// The system functions that macOS has no public API for.
///
/// Each one is looked up at run time, so if a macOS update removes one, the app
/// falls back to dimming in software instead of failing to launch.
struct SystemSymbols: @unchecked Sendable {
    typealias CreateService = @convention(c) (CFAllocator?, io_service_t) -> Unmanaged<CFTypeRef>?
    typealias TransferI2C = @convention(c) (CFTypeRef, UInt32, UInt32, UnsafeMutableRawPointer, UInt32) -> IOReturn
    typealias CanChangeBrightness = @convention(c) (CGDirectDisplayID) -> Bool
    typealias GetBrightness = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    typealias SetBrightness = @convention(c) (CGDirectDisplayID, Float) -> Int32
    typealias CreateDisplayInfo = @convention(c) (CGDirectDisplayID) -> Unmanaged<CFDictionary>?

    static let shared = SystemSymbols()

    let createService: CreateService?
    let readI2C: TransferI2C?
    let writeI2C: TransferI2C?
    let canChangeBrightness: CanChangeBrightness?
    let getBrightness: GetBrightness?
    let setBrightness: SetBrightness?
    let createDisplayInfo: CreateDisplayInfo?

    private init() {
        let ioKit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY)
        let displayServices = dlopen(
            "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY
        )
        let coreDisplay = dlopen("/System/Library/Frameworks/CoreDisplay.framework/CoreDisplay", RTLD_LAZY)

        func symbol<T>(_ name: String, in handle: UnsafeMutableRawPointer?, as type: T.Type) -> T? {
            guard let handle, let address = dlsym(handle, name) else { return nil }
            return unsafeBitCast(address, to: type)
        }

        createService = symbol("IOAVServiceCreateWithService", in: ioKit, as: CreateService.self)
        readI2C = symbol("IOAVServiceReadI2C", in: ioKit, as: TransferI2C.self)
        writeI2C = symbol("IOAVServiceWriteI2C", in: ioKit, as: TransferI2C.self)
        canChangeBrightness = symbol(
            "DisplayServicesCanChangeBrightness", in: displayServices, as: CanChangeBrightness.self
        )
        getBrightness = symbol("DisplayServicesGetBrightness", in: displayServices, as: GetBrightness.self)
        setBrightness = symbol("DisplayServicesSetBrightness", in: displayServices, as: SetBrightness.self)
        createDisplayInfo = symbol(
            "CoreDisplay_DisplayCreateInfoDictionary", in: coreDisplay, as: CreateDisplayInfo.self
        )
    }
}
