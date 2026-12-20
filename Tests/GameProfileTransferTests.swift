import Foundation

@main enum GameProfileTransferTests {
    static func profile(_ name: String, selected: Bool = false) -> OSCProfile {
        let result: OSCProfile = OSCProfile(name: name, buttonStates: NSMutableArray(), isSelected: selected)
        result.pressureCurvePoints = [0, 0, 1, 1]
        result.brushShortcut = "B"
        result.eraserShortcut = "E"
        result.squeezeStartShortcut = ""
        result.squeezeEndShortcut = ""
        result.touchMode = 2
        result.gyroSensitivityYaw = 1.75
        return result
    }
    static func file(_ profiles: [OSCProfile], compressed: Bool = true) throws -> Data {
        let entries = NSMutableArray()
        for profile in profiles { entries.add(try NSKeyedArchiver.archivedData(withRootObject: profile, requiringSecureCoding: true)) }
        let data = try NSKeyedArchiver.archivedData(withRootObject: entries, requiringSecureCoding: true)
        return compressed ? ProfileFileContainer.packedData(from: data) : data
    }
    static func main() throws {
        let defaults = UserDefaults.standard
        let previousStatus = defaults.object(forKey: "voidlink.alwaysHideStatusBar")
        let previous = defaults.object(forKey: "OSCProfiles")
        let templateKey = "widgetProfileUpdated-20260801"
        let oldTemplateFlag = defaults.object(forKey: templateKey)
        defer {
            defaults.set(previousStatus, forKey: "voidlink.alwaysHideStatusBar")
            defaults.set(previous, forKey: "OSCProfiles")
            defaults.set(oldTemplateFlag, forKey: templateKey)
            ApplicationProfileStore.shared.setProfileIdentifier(nil, forHostUUID: "profile-test", appID: "42")
        }
        defaults.set(true, forKey: templateKey)
        let manager = OSCProfilesManager.sharedManager(.zero)
        let original = profile("Legacy", selected: true)
        original.profileIdentifier = nil
        manager.persistProfileOrder(NSMutableArray(array: [profile("Default"), original]))
        let migrated = manager.getSelectedProfile()
        let identifier = migrated.profileIdentifier!
        precondition(manager.getSelectedProfile().profileIdentifier == identifier, "Legacy identity must be persisted once")
        ApplicationProfileStore.shared.setProfileIdentifier(identifier, forHostUUID: "profile-test", appID: "42")
        let edited = migrated.mutableCopy() as! OSCProfile
        edited.name = "Renamed"
        edited.gyroSensitivityYaw = 2.25
        let controls = edited.controls
        precondition(controls !== migrated.controls && controls == migrated.controls)
        controls.enablePinch = false
        controls.passthroughGestures = true
        controls.holdTouchpadEnabled = false
        controls.alwaysHideStatusBar = false
        controls.scrollSensitivity = 0
        controls.twoFingerSlideSensitivity = 1.5
        controls.rotationSensitivity = 2.5
        controls.doubleTapDragAction = "MOUSE_RIGHT"
        controls.twoFingerTapAction = "MOUSE_MIDDLE"
        controls.swipeAction = "MOUSE_LEFT"
        controls.pinchInAction = "-"
        controls.pinchOutAction = "+"
        controls.rotationAction = "Q"
        let menu = PinchModeTestMenu()
        menu.profileControls = controls
        menu.switchPinchMode()
        menu.itemRegistry.ctrlDownForPinch.value = true
        menu.itemRegistry.pinchSensitivity.value = 0.5
        menu.itemRegistry.touchMode.value = 2
        menu.switchPinchMode()
        precondition(!menu.itemRegistry.ctrlDownForPinch.value && menu.itemRegistry.pinchSensitivity.value == 1)
        menu.itemRegistry.pinchSensitivity.value = 2
        menu.itemRegistry.touchMode.value = 1
        menu.switchPinchMode()
        menu.itemRegistry.touchMode.value = 0
        menu.switchPinchMode()
        precondition(menu.itemRegistry.ctrlDownForPinch.value && menu.itemRegistry.pinchSensitivity.value == 0.5)
        let snapshot = TemporarySettings()
        edited.touchMode = 0
        snapshot.applyControls(from: edited)
        precondition(snapshot.ctrlDownForPinch && snapshot.pinchSensitivity.doubleValue == 0.5 && !snapshot.enablePinch)
        edited.touchMode = 2
        snapshot.applyControls(from: edited)
        precondition(!snapshot.ctrlDownForPinch && snapshot.pinchSensitivity.doubleValue == 2 && snapshot.rotationAction == "Q")
        manager.replaceProfile(migrated, withProfile: edited)
        precondition(manager.getSelectedProfile().profileIdentifier == identifier, "Rename/edit must retain identity")
        manager.duplicateSelectedProfile(withName: "Duplicate")
        let duplicateID = manager.getSelectedProfile().profileIdentifier!
        precondition(duplicateID != identifier, "Duplicate must have a fresh identity")
        let duplicate = manager.getSelectedProfile()
        precondition(duplicate.controls == controls)
        duplicate.controls.alwaysHideStatusBar = true
        duplicate.controls.swipeAction = "NONE"
        manager.replaceSelectedProfile(with: duplicate, overwriteDefault: false)
        precondition(StatusBarPreferences.shared.alwaysHideStatusBar)
        manager.activateAssignedProfile(hostUUID: "profile-test", appID: "42")
        precondition(manager.getSelectedProfile().name == "Renamed" && manager.getSelectedProfile().gyroSensitivityYaw == 2.25, "Activate the live existing profile, including later edits")
        precondition(manager.getSelectedProfile().controls == controls && !StatusBarPreferences.shared.alwaysHideStatusBar)
        let reordered = manager.getAllProfiles()
        reordered.exchangeObject(at: 1, withObjectAt: 2)
        manager.persistProfileOrder(reordered)
        manager.setProfileToSelected(0)
        manager.activateAssignedProfile(hostUUID: "profile-test", appID: "42")
        precondition(manager.getSelectedProfile().profileIdentifier == identifier, "Reordering must not change app assignments")
        for compressed in [false, true] {
            let importedID = try GameProfileTransfer.importFile(file([edited], compressed: compressed))
            precondition(importedID != identifier && manager.getSelectedProfile().profileIdentifier == importedID, "Raw/VLPR import has a fresh identity")
            precondition(manager.getSelectedProfile().controls == controls, "All controls must survive raw and VLPR import")
            precondition(manager.getSelectedProfile().touchMode == 2 && manager.getSelectedProfile().gyroSensitivityYaw == 2.25, "Existing profile fields must survive import")
        }
        let selected = profile("Bundle selection", selected: true)
        let bundleID = try GameProfileTransfer.importFile(file([profile("Bundle first"), selected]))
        precondition(manager.getAllProfiles().contains { ($0 as? OSCProfile)?.name == selected.name && ($0 as? OSCProfile)?.profileIdentifier == bundleID }, "Multi-profile export assigns the exported selection")
        let before = defaults.data(forKey: "OSCProfiles")!
        for invalid in [Data(), Data("garbage".utf8), Data("VLPR".utf8), Data([86,76,80,82,1,2] + Array(repeating: 255, count: 8))] {
            do { _ = try GameProfileTransfer.importFile(invalid); preconditionFailure("Reject malformed files") }
            catch { precondition(defaults.data(forKey: "OSCProfiles") == before, "A failed import cannot modify profiles") }
        }
        manager.activateAssignedProfile(hostUUID: "profile-test", appID: "42")
        manager.deleteCurrentSelectedProfile()
        let fallback = manager.getSelectedProfile().profileIdentifier
        manager.activateAssignedProfile(hostUUID: "profile-test", appID: "42")
        precondition(manager.getSelectedProfile().profileIdentifier == fallback, "Deleted profile falls back to current selection")
        precondition(ApplicationProfileStore.shared.profileIdentifier(forHostUUID: "profile-test", appID: "42") == nil, "Remove stale assignment")
        for path in CommandLine.arguments.dropFirst() {
            let data = try Data(contentsOf: URL(fileURLWithPath: path))
            let entries = try GameProfileTransfer.decodedArchive(data)
            let originals = try entries.map { try NSKeyedUnarchiver.unarchivedObject(ofClass: OSCProfile.self, from: $0 as! Data)! }
            let source = originals.first(where: { $0.isSelected }) ?? originals[0]
            precondition(source.needsControlsMigration)
            let old = DataManager.legacy
            old.ctrlDownForPinch = true
            old.pinchSensitivity = 1.75
            old.rotationAction = "R"
            old.scrollSensitivity = 0
            StatusBarPreferences.shared.alwaysHideStatusBar = true
            defaults.removeObject(forKey: "OSCProfiles")
            let id = try GameProfileTransfer.importFile(data)
            let imported = manager.getAllProfiles().compactMap { $0 as? OSCProfile }.first { $0.profileIdentifier == id }!
            precondition(!imported.needsControlsMigration && imported.name == source.name && imported.touchMode == source.touchMode)
            precondition(imported.buttonStatesEncoded.isEqual(source.buttonStatesEncoded))
            let restored = imported.controls
            precondition(restored.touchpadCtrlDownForPinch && restored.singlePointCtrlDownForPinch)
            precondition(restored.touchpadPinchSensitivity == 1.75 && restored.singlePointPinchSensitivity == 1.75)
            precondition(restored.scrollSensitivity == 0 && restored.rotationAction == "R" && restored.alwaysHideStatusBar)
            let exported = try file([imported])
            old.pinchSensitivity = 0.25
            let newID = try GameProfileTransfer.importFile(exported)
            let roundTrip = manager.getAllProfiles().compactMap { $0 as? OSCProfile }.first { $0.profileIdentifier == newID }!
            precondition(roundTrip.controls == restored, "Reimport must preserve migrated settings")
            defaults.set(try NSKeyedArchiver.archivedData(withRootObject: entries, requiringSecureCoding: true), forKey: "OSCProfiles")
            _ = manager.getAllProfiles()
            old.pinchSensitivity = 3
            let local = manager.getAllProfiles().compactMap { $0 as? OSCProfile }
            precondition(local.count == originals.count && local.allSatisfy { !$0.needsControlsMigration && $0.controls.touchpadPinchSensitivity == 0.25 })
            print("Legacy import, re-export and one-time local migration passed for \(path)")
        }
        print("Game profiles: legacy migration, rename/edit/reorder, duplicate, app activation, raw/VLPR import, invalid files and deleted-profile fallback passed")
    }
}
