//
//  DailyNotificationScheduler.swift
//  CSBC
//
//  Copyright © 2026 Catholic Schools of Broome County. All rights reserved.
//

import Foundation
import UserNotifications

/// Schedules local daily notifications at the user's chosen time, strictly on school days,
/// announcing the day/date and whether or not there are any special events scheduled that day.
class DailyNotificationScheduler {
    private static let identifierPrefix = "dailySchoolNotification-"
    private static let maxScheduledNotifications = 45
    private static let maxLookaheadDays = 120

    private static var cachedEvents: Set<EventsModel> {
        guard let data = UserDefaults.standard.value(forKey: "eventsArray") as? Data else { return [] }
        return (try? PropertyListDecoder().decode(Set<EventsModel>.self, from: data)) ?? []
    }

    static func reschedule(settings: NotificationSettings = NotificationController.notificationSettings) {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { pending in
            let idsToRemove = pending
                .map { $0.identifier }
                .filter { $0.hasPrefix(identifierPrefix) || $0.hasPrefix("familyCheckInNotif") }
            if !idsToRemove.isEmpty {
                center.removePendingNotificationRequests(withIdentifiers: idsToRemove)
            }

            guard settings.shouldDeliver else {
                print("Daily notifications disabled; cleared \(idsToRemove.count) pending daily notifications.")
                return
            }

            scheduleUpcomingSchoolDays(using: center, settings: settings)
        }
    }

    private static func scheduleUpcomingSchoolDays(using center: UNUserNotificationCenter, settings: NotificationSettings) {
        let calendar = Calendar.current
        let now = Date()
        let hour = settings.resolvedHour
        let minute = settings.resolvedMinute

        let allSchools: [Schools] = [.seton, .john, .saints, .james]
        let selectedSchools = allSchools.filter {
            $0.rawValue < settings.schools.count && settings.schools[$0.rawValue]
        }
        // Keep daily notifications independent of admin push toggles: if all school push switches are off,
        // still evaluate school days across all CSBC schools.
        let activeSchools = selectedSchools.isEmpty ? allSchools : selectedSchools
        let includesHighSchool = activeSchools.contains(.seton)
        let includesElementary = activeSchools.contains { $0 != .seton }

        let events = cachedEvents
        let dayDateFormatter = DateFormatter()
        dayDateFormatter.dateFormat = "EEEE, MMMM d"

        let idDateFormatter = DateFormatter()
        idDateFormatter.dateFormat = "yyyy-MM-dd"

        guard let startOfToday = calendar.date(bySettingHour: 0, minute: 0, second: 0, of: now) else { return }

        var scheduledCount = 0
        for offset in 0..<maxLookaheadDays {
            if scheduledCount >= maxScheduledNotifications { break }
            guard let candidateDay = calendar.date(byAdding: .day, value: offset, to: startOfToday) else { continue }

            var fireComponents = calendar.dateComponents([.year, .month, .day], from: candidateDay)
            fireComponents.hour = hour
            fireComponents.minute = minute
            fireComponents.second = 0

            guard let fireDate = calendar.date(from: fireComponents), fireDate > now else { continue }

            let openSchools = activeSchools.filter { SchoolCalendar.isSchoolDay(on: candidateDay, for: $0) }
            guard !openSchools.isEmpty else { continue }

            let hsOpen = openSchools.contains(.seton)
            let esOpen = openSchools.contains { $0 != .seton }

            let matchingEvents = eventsFor(date: candidateDay, schools: openSchools, from: events)
            let dayLabel = dayDateFormatter.string(from: candidateDay)

            var body = "Today is \(dayLabel)."
            if includesHighSchool && includesElementary {
                if hsOpen && !esOpen {
                    body += " No school at the elementary schools today."
                } else if !hsOpen && esOpen {
                    body += " No school at Seton today."
                }
            }
            body += eventsSummary(for: matchingEvents)

            let content = UNMutableNotificationContent()
            content.title = greetingTitle(forHour: hour)
            content.body = body
            content.sound = .default

            let trigger = UNCalendarNotificationTrigger(dateMatching: fireComponents, repeats: false)
            let identifier = "\(identifierPrefix)\(idDateFormatter.string(from: candidateDay))"
            let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)

            center.add(request) { error in
                if let error = error {
                    print("Error scheduling daily notification (\(identifier)): \(error.localizedDescription)")
                }
            }
            scheduledCount += 1
        }

        print("Scheduled \(scheduledCount) daily school-day notifications for \(String(format: "%02d:%02d", hour, minute)).")
    }

    private static func greetingTitle(forHour hour: Int) -> String {
        if hour < 12 {
            return "Good Morning!"
        } else if hour < 17 {
            return "Good Afternoon!"
        } else {
            return "Good Evening!"
        }
    }

    private static func eventsFor(date: Date, schools: [Schools], from allEvents: Set<EventsModel>) -> [EventsModel] {
        let components = Calendar.current.dateComponents([.day, .month, .year], from: date)
        let schoolNames = schools.map { $0.shortName.lowercased() }

        return allEvents
            .filter { event in
                guard event.date == components else { return false }
                guard let eventSchools = event.schools?.trimmingCharacters(in: .whitespacesAndNewlines),
                      !eventSchools.isEmpty else {
                    return true
                }
                let lowerEventSchools = eventSchools.lowercased()
                return schoolNames.contains { lowerEventSchools.contains($0) }
            }
            .sorted()
    }

    private static func eventsSummary(for events: [EventsModel]) -> String {
        var uniqueDescriptions: [String] = []
        var seenTitles: Set<String> = []

        for event in events {
            let trimmedTitle = event.event.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedTitle.isEmpty, !seenTitles.contains(trimmedTitle) else { continue }
            seenTitles.insert(trimmedTitle)

            if let time = event.time?.trimmingCharacters(in: .whitespacesAndNewlines),
               !time.isEmpty,
               !time.lowercased().contains("all day") {
                uniqueDescriptions.append("\(trimmedTitle) (\(time))")
            } else {
                uniqueDescriptions.append(trimmedTitle)
            }
        }

        if uniqueDescriptions.isEmpty {
            return " There are no special events scheduled today."
        } else if uniqueDescriptions.count == 1 {
            return " Special event today: \(uniqueDescriptions[0])."
        } else if uniqueDescriptions.count <= 3 {
            return " Special events today: \(uniqueDescriptions.joined(separator: ", "))."
        } else {
            let remaining = uniqueDescriptions.count - 3
            return " Special events today: \(uniqueDescriptions.prefix(3).joined(separator: ", ")), and \(remaining) more."
        }
    }
}
