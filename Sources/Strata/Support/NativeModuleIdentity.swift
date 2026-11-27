import Foundation

package nonisolated enum NativeModuleIdentity {
    package static let hosted: Bool = {
        #if NATIVE_MODULE
        true
        #else
        false
        #endif
    }()
    package static let namespace = hosted ? (Bundle.main.bundleIdentifier ?? "native.host") + ".files" : "dev.strata.app"
    package static let storageFolder = hosted ? namespace : "Strata"
}
