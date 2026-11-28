import Foundation

public enum MenuBarQuota {
    public static func window(for account: Account?) -> QuotaWindow? {
        let windows = quotaWindows(for: account)
        return windows.fiveHours ?? windows.weekly
    }

    public static func ringWindows(for account: Account?) -> [QuotaWindow?] {
        guard account?.plan?.lowercased() == "plus" else { return [window(for: account)] }
        let windows = quotaWindows(for: account)
        return [windows.fiveHours, windows.weekly]
    }

    public static func title(for account: Account?, now: Date = Date()) -> String {
        percentage(for: window(for: account))
    }

    public static func percentage(for window: QuotaWindow?) -> String {
        guard let window else { return "—" }
        return "\(Int(window.remaining.rounded()))%"
    }

    public static func summary(for account: Account?, now: Date = Date()) -> String {
        guard let account else { return L("暂无额度数据") }
        let rings = ringWindows(for: account)
        guard let window = rings.compactMap({ $0 }).first else {
            return account.availability(at: now).text
        }
        let quota: String
        if rings.count == 2 {
            let fiveHourLabel = L("\(5)小时")
            let weeklyLabel = L("每周")
            let fiveHours = L("\(fiveHourLabel)剩余 \(percentage(for: rings[0]))")
            let weekly = L("\(weeklyLabel)剩余 \(percentage(for: rings[1]))")
            quota = [fiveHours, weekly].joined(separator: " · ")
        } else {
            quota = L("\(window.localizedLabel)剩余 \(percentage(for: window))")
        }
        switch account.availability(at: now) {
        case .available, .limited: return quota
        default: return quota + " · " + L("上次数据") + " · " + account.availabilitySummary(at: now)
        }
    }

    private static func quotaWindows(for account: Account?) -> (fiveHours: QuotaWindow?, weekly: QuotaWindow?) {
        let windows = account?.usage?.displayWindows ?? []
        return (windows.first { $0.windowMinutes == 300 }, windows.first { $0.windowMinutes == 10080 })
    }
}
