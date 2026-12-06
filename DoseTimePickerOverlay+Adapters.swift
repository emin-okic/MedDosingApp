import SwiftUI

public extension DoseTimePickerOverlay {
    /// Convenience initializer that binds directly to an Array<[DoseTime]>, preserving a stable display order.
    init(
        isPresented: Binding<Bool>,
        selectionArray: Binding<[DoseTime]>,
        title: String = "Time of day to take dose",
        subtitle: String? = "Select all that apply",
        onChange: (([DoseTime]) -> Void)? = nil
    ) {
        // Bridge an Array binding to the overlay's Set binding while keeping a stable order.
        let setBinding = Binding<Set<DoseTime>>(
            get: { Set(selectionArray.wrappedValue) },
            set: { newSet in
                let ordered = DoseTimePickerOverlayAdapters.sortForDisplay(Array(newSet))
                selectionArray.wrappedValue = ordered
                onChange?(ordered)
            }
        )
        self.init(isPresented: isPresented, selection: setBinding, title: title, subtitle: subtitle) { set in
            let ordered = DoseTimePickerOverlayAdapters.sortForDisplay(Array(set))
            onChange?(ordered)
        }
    }
}

enum DoseTimePickerOverlayAdapters {
    /// Orders dose times for display using a conventional Morning → Afternoon → Evening → Night sequence.
    static func sortForDisplay(_ times: [DoseTime]) -> [DoseTime] {
        let order: [String: Int] = [
            "morning": 0,
            "afternoon": 1, "noon": 1, "midday": 1,
            "evening": 2,
            "night": 3, "bedtime": 3
        ]
        return times.sorted { a, b in
            let ak = canonicalKey(a)
            let bk = canonicalKey(b)
            let ai = order[ak] ?? 99
            let bi = order[bk] ?? 99
            if ai != bi { return ai < bi }
            // fallback to allCases index for stability
            let all = Array(DoseTime.allCases)
            let ia = all.firstIndex(where: { String(describing: $0) == String(describing: a) }) ?? 0
            let ib = all.firstIndex(where: { String(describing: $0) == String(describing: b) }) ?? 0
            return ia < ib
        }
    }

    private static func canonicalKey(_ t: DoseTime) -> String {
        let raw = String(describing: t).lowercased()
        if raw.contains("morning") { return "morning" }
        if raw.contains("afternoon") { return "afternoon" }
        if raw.contains("noon") { return "noon" }
        if raw.contains("midday") { return "midday" }
        if raw.contains("evening") { return "evening" }
        if raw.contains("night") { return "night" }
        if raw.contains("bedtime") { return "bedtime" }
        return raw
    }
}
