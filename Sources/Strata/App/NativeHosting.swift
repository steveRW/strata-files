#if NATIVE_MODULE
import AppKit
@_exported import StrataAI
@_exported import StrataDev
@_exported import StrataFiles
@_exported import StrataQueue
@_exported import StrataSearch
@_exported import StrataIndex
@_exported import StrataModel
@_exported import StrataPreviews
@_exported import StrataSupport
@_exported import StrataTheme

@MainActor
@objc(NativeStrataModule)
public final class NativeStrataModule: NSObject {
    private var delegate: AppDelegate?
    private var menu: NSMenu?
    private var deferredWindowRestore = false

    private func initialize(present: Bool) {
        if delegate == nil {
            SecureStorage.useApplicationStorage()
            Prefs.useApplicationPreferences()
            Sounds.useApplicationSounds()
            UserThemes.shared.useApplicationFolder()
            UserThemes.shared.rememberChoice(in: Prefs.shared.defaults)
            CloudStore.shared.foldersShown = BrowserWindowController.foldersShown
            let owner = AppDelegate(browserServices: .shared)
            delegate = owner
            AppDelegate.hostedDelegate = owner
            let previous = NSApp.mainMenu
            let notification = Notification(name: NSApplication.didFinishLaunchingNotification, object: NSApp)
            owner.applicationWillFinishLaunching(notification)
            menu = NSApp.mainMenu
            func mark(_ items: [NSMenuItem], target: NSMenu?, role: String) {
                guard let target else { return }
                for item in items {
                    if item.submenu === target { item.identifier = NSUserInterfaceItemIdentifier("native." + role) }
                    if let submenu = item.submenu { mark(submenu.items, target: target, role: role) }
                }
            }
            mark(menu?.items ?? [], target: NSApp.windowsMenu, role: "windows")
            mark(menu?.items ?? [], target: NSApp.helpMenu, role: "help")
            mark(menu?.items ?? [], target: NSApp.servicesMenu, role: "services")
            NSApp.mainMenu = previous
            deferredWindowRestore = !present
            owner.finishLaunching(openWindows: present)
        } else if present {
            if deferredWindowRestore {
                deferredWindowRestore = false
                delegate?.presentHostedSession()
            } else {
                _ = delegate?.frontController()
            }
        }
    }

    @objc public func show() {
        initialize(present: true)
        if let menu { NSApp.mainMenu = menu }
        NSApp.activate()
    }

    @objc public func listLayoutWorkspaces() -> NSArray {
        initialize(present: false)
        return (delegate?.browserServices.workspaces.listLayoutWorkspaces() ?? []) as NSArray
    }

    @objc public func captureLayoutWorkspace(_ name: NSString) -> NSDictionary? {
        guard let delegate, let window = BrowserWindows.native.controllers().first(where: {
            $0.window?.isKeyWindow == true
        })?.window ?? BrowserWindows.native.controllers().first?.window else { return nil }
        return delegate.browserServices.workspaces.captureLayoutWorkspace(named: name as String, from: window) as NSDictionary?
    }

    @objc public func activateLayoutWorkspace(_ identifier: NSString) -> NSNumber {
        guard let id = UUID(uuidString: identifier as String) else { return false }
        initialize(present: false)
        return NSNumber(value: delegate?.browserServices.workspaces.activateLayoutWorkspace(id) ?? false)
    }

    @objc public func cancelLayoutActivation() {
        delegate?.browserServices.workspaces.cancelLayoutActivation()
    }

    @objc public func newWindow() {
        delegate?.newWindow(nil)
        NSApp.activate()
    }

    @objc public func openURL(_ url: URL) {
        var destination = url
        if url.scheme == (Bundle.main.object(forInfoDictionaryKey: "NativeFilesURLScheme") as? String),
           var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) {
            parts.scheme = "strata"
            if let translated = parts.url { destination = translated }
        }
        delegate?.application(NSApp, open: [destination])
    }

    @objc public func revealURLs(_ urls: [URL]) {
        delegate?.revealInStrata(urls)
    }

    @objc public func ownsWindow(_ window: NSWindow) -> NSNumber {
        NSNumber(value: window.windowController is BrowserWindowController || window.windowController is SettingsWindowController)
    }

    @objc public func moduleMenu() -> NSMenu? { menu }

    @objc public func prepareTermination(_ completion: NSObject) -> NSNumber {
        guard let delegate else {
            return NSNumber(value: NSApplication.TerminateReply.terminateNow.rawValue)
        }
        let reply = delegate.browserServices.transfers.prepareTermination { approved in
            completion.perform(NSSelectorFromString("resolve:"), with: NSNumber(value: approved))
        }
        return NSNumber(value: reply.rawValue)
    }

    @objc public func validateTermination() -> NSNumber {
        NSNumber(value: delegate?.browserServices.transfers.terminationReady ?? true)
    }

    @objc public func commitTermination() {}

    // An already authorized transfer cancellation is irreversible; the
    // host discards any late completion if another participant refuses.
    @objc public func cancelTermination() {}

    @objc public func terminate() {
        delegate?.applicationWillTerminate(Notification(name: NSApplication.willTerminateNotification, object: NSApp))
    }

    @objc public func diagnostics() -> NSDictionary {
        ["preferences": Prefs.shared.domainName,
         "storage": SecureStorage.Context.shared.directory.path,
         "indexing": delegate?.browserServices.index.isOn ?? false,
         "windows": BrowserWindows.native.controllers().count,
         "windowNumbers": BrowserWindows.native.controllers().compactMap { $0.window?.windowNumber },
         "locations": BrowserWindows.native.controllers().map { $0.location.path },
         "archiveService": Bundle(url: Bundle.main.bundleURL.appending(path: "Contents/XPCServices/StrataArchiveService.xpc"))?.bundleIdentifier ?? "missing"]
    }
}
#endif
