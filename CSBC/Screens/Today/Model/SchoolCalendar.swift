//
//  SchoolCalendar.swift
//  CSBC
//
//  Created by Luke Redmore on 2/27/19.
//  Copyright © 2019 Catholic Schools of Broome County. All rights reserved.
//

import Foundation
import Firebase

class SchoolCalendar {
    private static let datesDefaultsKey = "schoolDates"

    private static var storedDates: [String: Any] {
        return UserDefaults.standard.dictionary(forKey: datesDefaultsKey) ?? [:]
    }

    private static var dateStringFormatter: DateFormatter {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        return fmt
    }

    static func retrieveFromFirebase() {
        UserDefaults.standard.removeObject(forKey: "daySchedule")
        Database.database().reference().child("Dates").observe(.value) { (snapshot) in
            guard let dates = snapshot.value as? [String: Any] else { return }
            var sanitized: [String: Any] = [:]
            if let startDate = dates["startDate"] as? String {
                sanitized["startDate"] = startDate
            }
            if let endDate = dates["endDate"] as? String {
                sanitized["endDate"] = endDate
            }
            for key in ["noSchoolDays", "noHighSchoolDays", "noElementarySchoolDays", "snowDays"] {
                if let list = extractDateList(from: dates[key]) {
                    sanitized[key] = list
                }
            }
            UserDefaults.standard.set(sanitized, forKey: datesDefaultsKey)
            DailyNotificationScheduler.reschedule()
        }
    }

    /// Returns true if the given date is a Monday–Friday school day for the specified school (excluding weekends, holidays, snow days, and dates outside the school year).
    static func isSchoolDay(on dateOptional: Date?, for schoolOptional: Schools?) -> Bool {
        guard let school = schoolOptional, let date = dateOptional else { return false }

        let weekday = Calendar.current.component(.weekday, from: date)
        // Sunday == 1, Saturday == 7
        guard weekday != 1 && weekday != 7 else { return false }

        let dateString = dateStringFormatter.string(from: date)
        let dates = storedDates

        if let startDate = dates["startDate"] as? String, !startDate.isEmpty, dateString < startDate {
            return false
        }
        if let endDate = dates["endDate"] as? String, !endDate.isEmpty, dateString > endDate {
            return false
        }

        if dateList(forKey: "noSchoolDays", in: dates).contains(dateString) {
            return false
        }
        if dateList(forKey: "snowDays", in: dates).contains(dateString) {
            return false
        }

        switch school {
        case .james, .john, .saints:
            if dateList(forKey: "noElementarySchoolDays", in: dates).contains(dateString) {
                return false
            }
        case .seton:
            if dateList(forKey: "noHighSchoolDays", in: dates).contains(dateString) {
                return false
            }
        }

        return true
    }

    private static func dateList(forKey key: String, in dict: [String: Any]) -> [String] {
        return dict[key] as? [String] ?? []
    }

    private static func extractDateList(from value: Any?) -> [String]? {
        if let array = value as? [String] {
            return array
        }
        if let dict = value as? [String: String] {
            return Array(dict.values)
        }
        return nil
    }
}
