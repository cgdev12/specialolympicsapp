import Foundation
import Combine
import UserNotifications

enum MemberRole: String, CaseIterable, Identifiable, Hashable, Codable {
    case athlete = "Athlete"
    case volunteer = "Volunteer"
    case admin = "Admin / Head Coach"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .athlete: "figure.run"
        case .volunteer: "heart.fill"
        case .admin: "person.badge.key.fill"
        }
    }
}

enum Sport: String, CaseIterable, Identifiable, Hashable {
    case floorball = "Floorball"
    case basketball = "Basketball"
    case golf = "Golf"
    case bowling = "Bowling"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .floorball: "figure.hockey"
        case .basketball: "basketball.fill"
        case .golf: "figure.golf"
        case .bowling: "figure.bowling"
        }
    }

    /// What a coach fills in after a game. Floorball and floor hockey share one sheet.
    var kinds: [StatKind] {
        switch self {
        case .floorball:
            return [
                StatKind(key: "goals", label: "Goals", min: 0, max: 20),
                StatKind(key: "assists", label: "Assists", min: 0, max: 20),
                StatKind(key: "shots", label: "Shots on goal", min: 0, max: 40),
                StatKind(key: "saves", label: "Saves", min: 0, max: 50),
                StatKind(key: "penalties", label: "Penalty minutes", min: 0, max: 20)
            ]
        case .basketball:
            return [
                StatKind(key: "points", label: "Points", min: 0, max: 100),
                StatKind(key: "rebounds", label: "Rebounds", min: 0, max: 40),
                StatKind(key: "assists", label: "Assists", min: 0, max: 30),
                StatKind(key: "steals", label: "Steals", min: 0, max: 15),
                StatKind(key: "blocks", label: "Blocks", min: 0, max: 15)
            ]
        case .golf:
            return [
                StatKind(key: "score", label: "Score", min: 1, max: 200),
                StatKind(key: "putts", label: "Putts", min: 0, max: 80),
                StatKind(key: "pars", label: "Pars", min: 0, max: 18)
            ]
        case .bowling:
            return [
                StatKind(key: "game_1", label: "Game 1", min: 0, max: 300),
                StatKind(key: "game_2", label: "Game 2", min: 0, max: 300),
                StatKind(key: "total", label: "Total", min: 0, max: 600)
            ]
        }
    }

    var sheetNote: String {
        switch self {
        case .floorball:
            "Floorball and hockey use this same match sheet: goals, assists, shots on goal, saves, and penalty minutes."
        case .basketball:
            "Basketball box score: points, rebounds, assists, steals, and blocks."
        case .golf:
            "Golf scorecard: total strokes, putts, and pars. A lower score means fewer strokes."
        case .bowling:
            "Bowling score sheet: Game 1, Game 2, and Total only."
        }
    }
}

struct StatKind: Identifiable, Hashable {
    var key: String
    var label: String
    var min: Int
    var max: Int
    var id: String { key }
}

enum ApplicationStatus: String, Hashable {
    case pending = "Waiting for coach"
    case approved = "Approved"
    case declined = "Not approved"
}

struct TeamApplication: Identifiable, Hashable {
    let id: UUID
    var sport: Sport
    var status: ApplicationStatus
}

struct Person: Identifiable, Hashable {
    let id: UUID
    var name: String
    var role: MemberRole
    var age: Int
    var contact: String
    var organization: String
    var applications: [TeamApplication]
    var email: String = ""
}

struct Event: Identifiable, Hashable {
    let id: UUID
    var title: String
    var date: Date
    var location: String
    var sport: Sport?
    var reminderMinutes: Int
    var attendeeIDs: [UUID]
    var declinedIDs: [UUID] = []

    /// Which stat sheet this event uses. Main events use the main sheet.
    var group: EventGroup { EventGroup(sport: sport) }
}

enum EventResponse: Equatable {
    case coming
    case notComing
}

enum UpdateAudience: String, CaseIterable, Identifiable, Codable {
    case everyone = "all"
    case coaches = "coaches"
    case coachesAndVolunteers = "coaches_volunteers"

    var id: String { rawValue }
    var label: String {
        switch self {
        case .everyone: "Everyone"
        case .coaches: "Head Coaches only"
        case .coachesAndVolunteers: "Head Coaches and Volunteers"
        }
    }

    func includes(_ role: MemberRole) -> Bool {
        switch self {
        case .everyone: true
        case .coaches: role == .admin
        case .coachesAndVolunteers: role == .admin || role == .volunteer
        }
    }
}

struct CommunityMessage: Identifiable, Hashable {
    let id: UUID
    var title: String
    var body: String
    var date: Date
    var sport: Sport?
    var audience: UpdateAudience = .everyone
}

struct BowlingImportRow: Hashable {
    let athleteName: String
    let game1: Int
    let game2: Int
    let total: Int
}

struct StatLine: Identifiable, Hashable {
    let id: UUID
    var athleteID: UUID
    var eventID: UUID
    var group: EventGroup
    var date: Date
    var values: [String: Int]
}

struct StatError: Error {
    let message: String
    init(_ message: String) { self.message = message }
}

struct Notice: Identifiable, Hashable {
    let id: UUID
    var personID: UUID
    var title: String
    var body: String
    var date: Date
}

struct ApplicationRow: Identifiable, Hashable {
    var personID: UUID
    var name: String
    var sport: Sport
    var status: ApplicationStatus
    var id: String { "\(personID.uuidString)-\(sport.rawValue)" }
}

enum EventGroup: String, CaseIterable, Identifiable {
    case main = "Main"
    case floorball = "Floorball"
    case basketball = "Basketball"
    case golf = "Golf"
    case bowling = "Bowling"

    var id: String { rawValue }

    init(sport: Sport?) {
        self = sport.flatMap { EventGroup(rawValue: $0.rawValue) } ?? .main
    }

    var sport: Sport? {
        Sport(rawValue: rawValue)
    }

    /// Name used in sentences, like "main event stats" or "Bowling stats".
    var displayName: String {
        sport?.rawValue ?? "Main event"
    }

    /// Every group has a stat sheet. Main events use a general sheet that works for any activity.
    var kinds: [StatKind] {
        sport?.kinds ?? [
            StatKind(key: "score", label: "Score", min: 0, max: 300),
            StatKind(key: "minutes", label: "Minutes active", min: 0, max: 300),
            StatKind(key: "bests", label: "Personal bests", min: 0, max: 10)
        ]
    }

    var sheetNote: String {
        sport?.sheetNote ?? "Main event sheet: score, minutes active, and personal bests. Every athlete can have a sheet for a main event."
    }
}

enum ReminderLead: Int, CaseIterable, Identifiable {
    case atTime = 0
    case fifteen = 15
    case hour = 60
    case day = 1440

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .atTime: "At time of event"
        case .fifteen: "15 minutes before"
        case .hour: "1 hour before"
        case .day: "1 day before"
        }
    }
}

enum InputCheck {
    static func nameIssue(_ value: String) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return nil }
        if trimmed.contains("@") { return "Enter your name, not an email." }
        if trimmed.allSatisfy({ $0.isNumber || $0 == " " }) { return "Enter your name, not an age." }
        if trimmed.contains(where: \.isNumber) { return "Enter your name, not a number." }
        return trimmed.range(of: #"^[\p{L}][\p{L} .'\-]*$"#, options: .regularExpression) == nil ? "Use letters for your name." : nil
    }

    static func ageIssue(_ value: String) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return nil }
        if trimmed.contains("@") { return "Enter your age, not an email." }
        if trimmed.contains(where: \.isLetter) { return "Enter your age as a number, not letters." }
        guard trimmed.allSatisfy(\.isNumber), let years = Int(trimmed) else { return "Enter your full age as a number." }
        guard (1...1000).contains(years) else { return "Enter an age from 1 to 1,000." }
        return nil
    }

    static func contactIssue(_ value: String) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return nil }
        if isEmail(trimmed) || isPhone(trimmed) { return nil }
        let digits = trimmed.filter(\.isNumber)
        let hasLetter = trimmed.contains(where: \.isLetter)
        if trimmed.contains("@") { return "Enter a full email, like name123@email.com." }
        if !hasLetter, let years = Int(digits), digits.count <= 4, (1...1000).contains(years) {
            return "Enter a full phone number or email, not an age."
        }
        if hasLetter, digits.isEmpty { return "Enter a full email or phone number, not a name." }
        return "Enter a full email or phone number."
    }

    static func wholeNumberIssue(_ value: String, label: String, min: Int, max: Int) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "Enter \(label) as a number." }
        if trimmed.contains(where: \.isLetter) { return "Enter \(label) as a number, not letters." }
        if trimmed.contains(where: { !$0.isNumber }) { return "Enter \(label) as a whole number, not letters or symbols." }
        guard let number = Int(trimmed) else { return "Enter \(label) as a whole number." }
        if number < min || number > max { return "Enter \(label) from \(min) to \(max)." }
        return nil
    }

    static func isEmail(_ value: String) -> Bool {
        let parts = value.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2 else { return false }
        let local = String(parts[0])
        let domain = String(parts[1])
        let labels = domain.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        guard labels.count >= 2, let tld = labels.last, tld.count >= 2, tld.allSatisfy(\.isLetter) else { return false }
        let localOK = local.contains(where: { $0.isLetter || $0.isNumber }) && local.unicodeScalars.allSatisfy {
            CharacterSet.alphanumerics.union(.init(charactersIn: "._%+-")).contains($0)
        }
        let domainOK = labels.dropLast().allSatisfy { label in
            label.count >= 2 && label.unicodeScalars.allSatisfy {
                CharacterSet.alphanumerics.union(.init(charactersIn: "-")).contains($0)
            }
        }
        return localOK && domainOK
    }

    static func isPhone(_ value: String) -> Bool {
        let allowed = CharacterSet(charactersIn: "0123456789+()- .")
        let digits = value.filter(\.isNumber)
        return value.unicodeScalars.allSatisfy { allowed.contains($0) } && (10...15).contains(digits.count)
    }

    static func sameContact(_ first: String, _ second: String) -> Bool {
        let left = first.trimmingCharacters(in: .whitespacesAndNewlines)
        let right = second.trimmingCharacters(in: .whitespacesAndNewlines)
        if isEmail(left) || isEmail(right) { return left.lowercased() == right.lowercased() }
        let leftDigits = left.filter(\.isNumber)
        let rightDigits = right.filter(\.isNumber)
        return !leftDigits.isEmpty && leftDigits == rightDigits
    }
}

enum SeedID {
    static let maya = UUID(uuidString: "A0000001-0000-0000-0000-000000000001")!
    static let kai = UUID(uuidString: "A0000001-0000-0000-0000-000000000002")!
    static let sam = UUID(uuidString: "A0000001-0000-0000-0000-000000000003")!
    static let jordan = UUID(uuidString: "A0000001-0000-0000-0000-000000000004")!
}

@MainActor
final class AppModel: ObservableObject {
    @Published var sessionPersonID: UUID?
    @Published var people: [Person]
    @Published var events: [Event]
    @Published var messages: [CommunityMessage]
    @Published var statLines: [StatLine]
    @Published var notices: [Notice]
    @Published var showThankYou = false
    /// A server write must never fail invisibly. This is presented by the app
    /// shell and explains why a post was not shared with other devices.
    @Published var syncError: String?
    private var syncTask: Task<Void, Never>?
    private struct PendingRSVP { let requestID: UUID; let response: EventResponse }
    private var pendingRSVPs: [UUID: PendingRSVP] = [:]

    init() {
        let seeded = SeedData.make()
        people = seeded.people
        events = seeded.events
        messages = seeded.messages
        statLines = seeded.statLines
        notices = []
    }

    var currentUser: Person? {
        guard let sessionPersonID else { return nil }
        return people.first { $0.id == sessionPersonID }
    }

    var athletes: [Person] {
        people.filter { $0.role == .athlete }.sorted { $0.name < $1.name }
    }

    var applicationRows: [ApplicationRow] {
        people.filter { $0.role == .athlete }.flatMap { person in
            person.applications.map {
                ApplicationRow(personID: person.id, name: person.name, sport: $0.sport, status: $0.status)
            }
        }
        .sorted { left, right in
            let rank: (ApplicationStatus) -> Int = { status in
                switch status {
                case .pending: 0
                case .approved: 1
                case .declined: 2
                }
            }
            if rank(left.status) != rank(right.status) { return rank(left.status) < rank(right.status) }
            if left.name != right.name { return left.name < right.name }
            return left.sport.rawValue < right.sport.rawValue
        }
    }

    /// Only pending requests belong in the approval inbox. Approved or
    /// declined rows are roster history, not choices a coach must repeat.
    var pendingApplicationRows: [ApplicationRow] {
        applicationRows.filter { $0.status == .pending }
    }

    func groupMembers(for sport: Sport) -> [Person] {
        let athletesOnTeam = approvedAthletes(for: sport)
        let staff = people.filter { $0.role == .volunteer || $0.role == .admin }
        return athletesOnTeam + staff
    }

    func completeSignup(role: MemberRole, name: String, age: Int, contact: String, organization: String, sports: Set<Sport>) {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedContact = contact.trimmingCharacters(in: .whitespacesAndNewlines)
        if let index = people.firstIndex(where: { $0.role == role && $0.name.caseInsensitiveCompare(trimmedName) == .orderedSame }) {
            people[index].age = age
            people[index].contact = trimmedContact
            people[index].organization = organization.trimmingCharacters(in: .whitespacesAndNewlines)
            if role == .athlete {
                for sport in sports where !people[index].applications.contains(where: { $0.sport == sport }) {
                    people[index].applications.append(TeamApplication(id: UUID(), sport: sport, status: .pending))
                }
            }
            sessionPersonID = people[index].id
        } else {
            let applications = sports.map { TeamApplication(id: UUID(), sport: $0, status: .pending) }
            let person = Person(
                id: UUID(),
                name: trimmedName,
                role: role,
                age: age,
                contact: trimmedContact,
                organization: organization.trimmingCharacters(in: .whitespacesAndNewlines),
                applications: role == .athlete ? applications : []
            )
            people.append(person)
            sessionPersonID = person.id
        }
        refreshReminders()
    }

    func signOut() {
        syncTask?.cancel()
        syncTask = nil
        sessionPersonID = nil
        showThankYou = false
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }

    /// Starts the shared-data session after the existing 212so account has
    /// authenticated. Events, updates, and RSVP results are read from the
    /// same service on every signed-in device.
    func beginSharedSession(profile: SharedProfile) {
        // Demo data must never be treated as a real roster after sign-in.
        // In particular, seed athlete IDs do not exist in FastAPI and caused
        // coach approvals to fail with "Athlete profile not found".
        events = []
        messages = []
        people = []
        statLines = []
        notices = []
        sessionPersonID = profile.id
        upsert(profile: profile)
        Task { await refreshSharedData() }
        syncTask?.cancel()
        syncTask = Task { [weak self] in
            while !Task.isCancelled {
                // Foreground devices converge quickly without relying on a
                // local cache, so a coach's post reaches other open phones in
                // roughly two seconds.
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                guard !Task.isCancelled else { return }
                await self?.refreshSharedData()
            }
        }
    }

    func refreshSharedData() async {
        async let remoteEvents = SharedDataSync.shared.loadEvents()
        async let remoteUpdates = SharedDataSync.shared.loadUpdates()
        async let remoteResponses = SharedDataSync.shared.loadResponses()
        async let remoteProfiles = SharedDataSync.shared.loadProfiles()
        async let remoteApplications = SharedDataSync.shared.loadTeamApplications()
        async let remoteStats = SharedDataSync.shared.loadStats()

        var failures: [String] = []
        var loadedResponses: [SharedResponse] = []
        var loadedApplications: [SharedTeamApplication] = []
        var loadedStats: [SharedStatLine] = []

        do { loadedResponses = try await remoteResponses }
        catch { failures.append("attendance") }
        do { loadedApplications = try await remoteApplications }
        catch { failures.append("team approvals") }
        do { loadedStats = try await remoteStats }
        catch { failures.append("stats") }
        do {
            let loadedEvents = try await remoteEvents
            let responseMap = Dictionary(grouping: loadedResponses, by: \.eventID)
            events = loadedEvents.map { remote in
                let answers = responseMap[remote.id] ?? []
                var event = Event(id: remote.id, title: remote.title, date: remote.startsAt,
                             location: remote.location, sport: remote.sport.flatMap(Sport.init(rawValue:)),
                             reminderMinutes: remote.reminderMinutes,
                             attendeeIDs: answers.filter { $0.response == "coming" }.map(\.userID),
                             declinedIDs: answers.filter { $0.response == "not_coming" }.map(\.userID))
                // Do not let a polling response that began before the tap
                // overwrite the choice the person just made. Clear the local
                // pending flag only after the server echoes that same answer.
                if let pending = pendingRSVPs[event.id], let me = sessionPersonID {
                    let confirmed = pending.response == .coming ? event.attendeeIDs.contains(me) : event.declinedIDs.contains(me)
                    if confirmed {
                        pendingRSVPs.removeValue(forKey: event.id)
                    } else {
                        event.attendeeIDs.removeAll { $0 == me }
                        event.declinedIDs.removeAll { $0 == me }
                        if pending.response == .coming { event.attendeeIDs.append(me) } else { event.declinedIDs.append(me) }
                    }
                }
                return event
            }
        } catch { failures.append("events") }
        do {
            let loadedUpdates = try await remoteUpdates
            messages = loadedUpdates.map {
                CommunityMessage(id: $0.id, title: $0.title, body: $0.body, date: $0.createdAt,
                                 sport: $0.sport.flatMap(Sport.init(rawValue:)),
                                 audience: UpdateAudience(rawValue: $0.audience) ?? .everyone)
            }
        } catch { failures.append("updates") }
        do {
            let loadedProfiles = try await remoteProfiles
            let applicationsByUser = Dictionary(grouping: loadedApplications, by: \.userID)
            people = loadedProfiles.map { profile in
                Person(id: profile.id, name: profile.displayName, role: profile.memberRole,
                       age: profile.age, contact: profile.phone, organization: "",
                       applications: (applicationsByUser[profile.id] ?? []).compactMap { item in
                           guard let sport = Sport(rawValue: item.sport),
                                 let status = applicationStatus(from: item.status) else { return nil }
                           return TeamApplication(id: UUID(), sport: sport, status: status)
                       }, email: profile.email)
            }
        } catch { failures.append("profiles") }
        statLines = loadedStats.compactMap { remote in
            guard let group = EventGroup(rawValue: remote.group) else { return nil }
            return StatLine(id: remote.id, athleteID: remote.athleteID, eventID: remote.eventID,
                            group: group, date: remote.date, values: remote.values)
        }

        if failures.isEmpty {
            syncError = nil
            refreshReminders()
        } else {
            syncError = "Could not refresh \(failures.joined(separator: ", ")). Pull down or try again shortly."
        }
    }

    private func upsert(profile: SharedProfile) {
        let person = Person(
            id: profile.id,
            name: profile.displayName,
            role: profile.memberRole,
            age: profile.age,
            contact: profile.phone,
            organization: "",
            applications: [], email: profile.email
        )
        if let index = people.firstIndex(where: { $0.id == profile.id }) {
            people[index] = person
        } else {
            people.append(person)
        }
    }

    private func applicationStatus(from serverValue: String) -> ApplicationStatus? {
        switch serverValue.lowercased() {
        case "pending": return .pending
        case "approved": return .approved
        case "declined": return .declined
        default: return nil
        }
    }

    func apply(to sport: Sport) {
        guard let me = currentUser, me.role == .athlete else { return }
        guard let index = people.firstIndex(where: { $0.id == me.id }) else { return }
        guard !people[index].applications.contains(where: { $0.sport == sport }) else { return }
        Task {
            do {
                try await SharedDataSync.shared.saveTeamApplication(sport: sport)
                await refreshSharedData()
            } catch {
                syncError = "Your team request was not saved. \(error.localizedDescription)"
            }
        }
    }

    func setApplication(personID: UUID, sport: Sport, status: ApplicationStatus) {
        guard currentUser?.role == .admin else { return }
        Task {
            do {
                try await SharedDataSync.shared.saveTeamApplication(userID: personID, sport: sport, status: status)
                await refreshSharedData()
            } catch {
                syncError = "The team decision was not saved. \(error.localizedDescription)"
            }
        }
    }

    func status(for sport: Sport, personID: UUID) -> ApplicationStatus? {
        people.first { $0.id == personID }?.applications.first { $0.sport == sport }?.status
    }

    func canSeeEvent(_ event: Event, person: Person) -> Bool {
        if person.role != .athlete { return true }
        guard let sport = event.sport else { return true }
        return status(for: sport, personID: person.id) == .approved
    }

    func canSeeMessage(_ message: CommunityMessage, person: Person) -> Bool {
        guard message.audience.includes(person.role) else { return false }
        if person.role != .athlete { return true }
        guard let sport = message.sport else { return true }
        return status(for: sport, personID: person.id) == .approved
    }

    func calendarEvents(for person: Person) -> [Event] {
        if person.role == .athlete {
            return events.filter { canSeeEvent($0, person: person) }
        }
        return events
    }

    func addEvent(_ event: Event) {
        guard currentUser?.role == .admin else { return }
        Task {
            do {
                try await SharedDataSync.shared.createEvent(event)
                await refreshSharedData()
            } catch {
                syncError = "The event was not posted. \(error.localizedDescription)"
            }
        }
    }

    func addMessage(_ message: CommunityMessage) {
        guard currentUser?.role == .admin else { return }
        Task {
            do {
                try await SharedDataSync.shared.createUpdate(message)
                await refreshSharedData()
                let audience = message.audience.label
                let body = "\(message.title): \(message.body)"
                for person in people where canSeeMessage(message, person: person) {
                    postNotice(personID: person.id, title: "Update for \(audience)", body: body)
                }
                notify(title: "Update posted", body: "Sent to \(audience). \(message.title)")
            } catch {
                syncError = "The update was not posted. \(error.localizedDescription)"
            }
        }
    }

    func updateEvent(_ event: Event) {
        guard currentUser?.role == .admin else { return }
        Task {
            do {
                try await SharedDataSync.shared.updateEvent(event)
                await refreshSharedData()
            } catch {
                syncError = "The event was not updated. \(error.localizedDescription)"
            }
        }
    }

    func deleteEvent(_ event: Event) {
        guard currentUser?.role == .admin else { return }
        Task {
            do {
                try await SharedDataSync.shared.deleteEvent(id: event.id)
                await refreshSharedData()
            } catch {
                syncError = "The event was not deleted. \(error.localizedDescription)"
            }
        }
    }

    func updateMessage(_ message: CommunityMessage) {
        guard currentUser?.role == .admin else { return }
        Task {
            do {
                try await SharedDataSync.shared.updateUpdate(message)
                await refreshSharedData()
            } catch {
                syncError = "The update was not edited. \(error.localizedDescription)"
            }
        }
    }

    func deleteMessage(_ message: CommunityMessage) {
        guard currentUser?.role == .admin else { return }
        Task {
            do {
                try await SharedDataSync.shared.deleteUpdate(id: message.id)
                await refreshSharedData()
            } catch {
                syncError = "The update was not deleted. \(error.localizedDescription)"
            }
        }
    }

    func setComing(_ coming: Bool, eventID: UUID) {
        guard let me = currentUser else { return }
        guard let index = events.firstIndex(where: { $0.id == eventID }) else { return }
        if me.role == .athlete && !canSeeEvent(events[index], person: me) { return }
        // Change the visible RSVP straight away. Waiting for a full refresh of
        // every shared feed made the buttons look unresponsive even when the
        // server had accepted the answer.
        let previousEvent = events[index]
        let requestID = UUID()
        let intendedResponse: EventResponse = coming ? .coming : .notComing
        pendingRSVPs[eventID] = PendingRSVP(requestID: requestID, response: intendedResponse)
        events[index].attendeeIDs.removeAll { $0 == me.id }
        events[index].declinedIDs.removeAll { $0 == me.id }
        if coming {
            events[index].attendeeIDs.append(me.id)
        } else {
            events[index].declinedIDs.append(me.id)
        }
        Task {
            do {
                try await SharedDataSync.shared.setResponse(eventID: eventID, response: coming ? "coming" : "not_coming")
                await refreshSharedData()
            } catch {
                // Do not leave a successful-looking answer onscreen if the
                // server rejected it; restore the last confirmed state.
                if pendingRSVPs[eventID]?.requestID == requestID, let latestIndex = events.firstIndex(where: { $0.id == eventID }) {
                    pendingRSVPs.removeValue(forKey: eventID)
                    events[latestIndex] = previousEvent
                }
                syncError = "Your RSVP was not saved. \(error.localizedDescription)"
            }
        }
    }

    /// What the signed-in person answered for this event, if anything.
    func response(for eventID: UUID) -> EventResponse? {
        guard let me = currentUser, let event = events.first(where: { $0.id == eventID }) else { return nil }
        if event.attendeeIDs.contains(me.id) { return .coming }
        if event.declinedIDs.contains(me.id) { return .notComing }
        return nil
    }

    func approvedAthletes(for sport: Sport) -> [Person] {
        athletes.filter { status(for: sport, personID: $0.id) == .approved }
    }

    /// Athletes who can have a stat sheet in this group. Main events are open to every athlete.
    func eligibleAthletes(for group: EventGroup) -> [Person] {
        guard let sport = group.sport else { return athletes }
        return approvedAthletes(for: sport)
    }

    func statLine(eventID: UUID, athleteID: UUID) -> StatLine? {
        statLines.first { $0.eventID == eventID && $0.athleteID == athleteID }
    }

    /// Only the admin / head coach can add or change stat sheets.
    var canEditStats: Bool {
        currentUser?.role == .admin
    }

    func importBowlingScores(eventID: UUID, rows: [BowlingImportRow]) async -> String? {
        guard canEditStats else { return "Only a Head Coach can import scores." }
        guard let event = events.first(where: { $0.id == eventID }), event.group == .bowling else {
            return "Choose a Bowling event before importing scores."
        }
        var imported: [StatLine] = []
        for row in rows {
            guard row.total == row.game1 + row.game2 else {
                return "\(row.athleteName): Total must equal Game 1 plus Game 2."
            }
            let matches = eligibleAthletes(for: .bowling).filter { $0.name.caseInsensitiveCompare(row.athleteName.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame }
            guard matches.count <= 1 else { return "Multiple athletes match \(row.athleteName). Please resolve duplicate names before importing." }
            guard let athlete = matches.first else {
                return "\(row.athleteName) is not an approved Bowling athlete."
            }
            let values = ["game_1": row.game1, "game_2": row.game2, "total": row.total]
            guard case .success = cleanValues(values, group: .bowling) else {
                return "\(row.athleteName) has an invalid Bowling score."
            }
            let line = StatLine(id: statLine(eventID: eventID, athleteID: athlete.id)?.id ?? UUID(), athleteID: athlete.id,
                                eventID: eventID, group: .bowling, date: event.date, values: values)
            guard !imported.contains(where: { $0.athleteID == athlete.id }) else { return "Duplicate athlete: \(row.athleteName)." }
            imported.append(line)
        }
        var saved = 0
        do {
            for line in imported { try await SharedDataSync.shared.saveStat(line); saved += 1 }
            await refreshSharedData()
        } catch {
            await refreshSharedData()
            return "Saved \(saved) of \(imported.count) scores. The remaining scores were not saved: \(error.localizedDescription)"
        }
        return nil
    }

    func emailMembers(_ people: [Person], subject: String, body: String) {
        guard currentUser?.role == .admin else { return }
        Task {
            do {
                let sent = try await SharedDataSync.shared.sendEmail(recipientIDs: people.map(\.id), subject: subject, body: body)
                notify(title: "Email sent", body: "Sent to \(sent) member\(sent == 1 ? "" : "s").")
            } catch { syncError = "The email was not sent. \(error.localizedDescription)" }
        }
    }

    private func cleanValues(_ values: [String: Int], group: EventGroup) -> Result<[String: Int], StatError> {
        var clean: [String: Int] = [:]
        for kind in group.kinds {
            guard let number = values[kind.key] else { return .failure(StatError("Enter \(kind.label) as a number.")) }
            if let issue = InputCheck.wholeNumberIssue(String(number), label: kind.label, min: kind.min, max: kind.max) {
                return .failure(StatError(issue))
            }
            clean[kind.key] = number
        }
        return .success(clean)
    }

    func saveStatLine(eventID: UUID, athleteID: UUID, values: [String: Int]) -> String? {
        guard canEditStats else { return "Only a coach can enter stats." }
        guard let event = events.first(where: { $0.id == eventID }) else { return "That event is missing." }
        let group = event.group
        guard eligibleAthletes(for: group).contains(where: { $0.id == athleteID }) else {
            if let sport = group.sport {
                return "Approve this athlete for \(sport.rawValue) before entering stats."
            }
            return "This athlete is not on the roster."
        }
        let clean: [String: Int]
        switch cleanValues(values, group: group) {
        case .success(let ok): clean = ok
        case .failure(let error): return error.message
        }
        let savedLine: StatLine
        if let index = statLines.firstIndex(where: { $0.eventID == eventID && $0.athleteID == athleteID }) {
            statLines[index].values = clean
            statLines[index].group = group
            savedLine = statLines[index]
        } else {
            let line = StatLine(id: UUID(), athleteID: athleteID, eventID: eventID, group: group, date: event.date, values: clean)
            statLines.append(line)
            savedLine = line
        }
        Task { do { try await SharedDataSync.shared.saveStat(savedLine) } catch { syncError = "The stat sheet was not saved. \(error.localizedDescription)" } }
        let athleteName = people.first { $0.id == athleteID }?.name ?? "Athlete"
        let summary = group.kinds.map { "\($0.label) \(clean[$0.key] ?? 0)" }.joined(separator: ", ")
        let body = "\(athleteName), \(event.title): \(summary)"
        postNotice(personID: athleteID, title: "Your coach entered stats", body: body)
        if let adminID = sessionPersonID {
            postNotice(personID: adminID, title: "Stats confirmed", body: body)
        }
        notify(title: "Stats confirmed", body: body)
        return nil
    }

    /// Lets the coach change the date or any number on a saved stat sheet, at any time.
    func updateStatLine(lineID: UUID, date: Date, values: [String: Int]) -> String? {
        guard canEditStats else { return "Only a coach can change stats." }
        guard let index = statLines.firstIndex(where: { $0.id == lineID }) else { return "That stat sheet is missing." }
        let group = statLines[index].group
        let clean: [String: Int]
        switch cleanValues(values, group: group) {
        case .success(let ok): clean = ok
        case .failure(let error): return error.message
        }
        statLines[index].date = date
        statLines[index].values = clean
        let line = statLines[index]
        Task { do { try await SharedDataSync.shared.saveStat(line) } catch { syncError = "The stat sheet was not saved. \(error.localizedDescription)" } }
        let athleteName = people.first { $0.id == line.athleteID }?.name ?? "Athlete"
        let summary = group.kinds.map { "\($0.label) \(clean[$0.key] ?? 0)" }.joined(separator: ", ")
        let body = "\(athleteName), \(eventTitle(line.eventID)) on \(date.formatted(date: .abbreviated, time: .omitted)): \(summary)"
        postNotice(personID: line.athleteID, title: "Your coach updated stats", body: body)
        if let adminID = sessionPersonID {
            postNotice(personID: adminID, title: "Stats updated", body: body)
        }
        notify(title: "Stats updated", body: body)
        return nil
    }

    func lines(for athleteID: UUID, group: EventGroup) -> [StatLine] {
        statLines.filter { $0.athleteID == athleteID && $0.group == group }.sorted { $0.date < $1.date }
    }

    func eventTitle(_ id: UUID) -> String {
        events.first { $0.id == id }?.title ?? "Event"
    }

    func people(ids: [UUID]) -> [Person] {
        ids.compactMap { id in people.first { $0.id == id } }
    }

    func people(ids: [UUID], role: MemberRole) -> [Person] {
        people(ids: ids).filter { $0.role == role }
    }

    /// Head coaches are part of the volunteer side of event attendance.
    func volunteersAndAdmins(ids: [UUID]) -> [Person] {
        people(ids: ids).filter { $0.role == .volunteer || $0.role == .admin }
    }

    func postNotice(personID: UUID, title: String, body: String) {
        notices.insert(Notice(id: UUID(), personID: personID, title: title, body: body, date: Date()), at: 0)
    }

    func refreshReminders() {
        if let me = currentUser, me.role == .volunteer {
            scheduleVolunteerThanks(for: me)
        }
        guard let me = currentUser, me.role == .athlete else { return }
        let mine = calendarEvents(for: me).filter { $0.date > Date() }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            guard granted else { return }
            let center = UNUserNotificationCenter.current()
            let identifiers = mine.map { "event-\($0.id.uuidString)-\(me.id.uuidString)" }
            center.removePendingNotificationRequests(withIdentifiers: identifiers)
            for event in mine {
                var fire = event.date.addingTimeInterval(TimeInterval(-event.reminderMinutes * 60))
                if fire < Date() { fire = Date().addingTimeInterval(3) }
                let content = UNMutableNotificationContent()
                content.title = event.sport?.rawValue ?? "Main event"
                content.body = "\(event.title) at \(event.location)"
                content.sound = .default
                let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: fire)
                let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
                let request = UNNotificationRequest(
                    identifier: "event-\(event.id.uuidString)-\(me.id.uuidString)",
                    content: content,
                    trigger: trigger
                )
                center.add(request)
            }
        }
    }

    private func scheduleVolunteerThanks(for person: Person) {
        let upcoming = events.filter { $0.attendeeIDs.contains(person.id) && $0.date.addingTimeInterval(24 * 60 * 60) > Date() }
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            guard granted else { return }
            center.getPendingNotificationRequests { pending in
                let prefix = "volunteer-thanks-\(person.id.uuidString)-"
                center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(prefix) })
                for event in upcoming {
                    let content = UNMutableNotificationContent()
                    content.title = "Thank you for volunteering"
                    content.body = "Thank you for signing up to help at \(event.title). Your support means a lot!"
                    content.sound = .default
                    let date = event.date.addingTimeInterval(24 * 60 * 60)
                    let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
                    center.add(UNNotificationRequest(identifier: prefix + event.id.uuidString, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
                }
            }
        }
    }

    func sendConfirmation(contact: String, code: String) {
        let title = contact.contains("@") ? "Confirm your email" : "Confirm your phone number"
        notify(title: title, body: "Your Special Olympics code is \(code).")
    }

    func notify(title: String, body: String) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default
            let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
            UNUserNotificationCenter.current().add(request)
        }
    }
}

enum SeedData {
    static func make() -> (people: [Person], events: [Event], messages: [CommunityMessage], statLines: [StatLine]) {
        let people = [
            Person(id: SeedID.maya, name: "Maya Chen", role: .athlete, age: 19, contact: "maya@example.com", organization: "", applications: [
                TeamApplication(id: UUID(), sport: .bowling, status: .approved),
                TeamApplication(id: UUID(), sport: .golf, status: .pending)
            ]),
            Person(id: SeedID.kai, name: "Kai Brooks", role: .athlete, age: 22, contact: "kai@example.com", organization: "", applications: [
                TeamApplication(id: UUID(), sport: .floorball, status: .approved),
                TeamApplication(id: UUID(), sport: .basketball, status: .pending)
            ]),
            Person(id: SeedID.sam, name: "Sam Ortiz", role: .athlete, age: 17, contact: "sam@example.com", organization: "", applications: [
                TeamApplication(id: UUID(), sport: .basketball, status: .approved)
            ]),
            Person(id: SeedID.jordan, name: "Jordan Lee", role: .volunteer, age: 28, contact: "jordan@example.com", organization: "North High", applications: [])
        ]

        let floorballDates = [dayOffset(-21), dayOffset(-14), dayOffset(-7)]
        let floorballEvents = [
            makeEvent("Floorball vs East", date: floorballDates[0], location: "Ice Hall A", sport: .floorball, attendees: [SeedID.kai]),
            makeEvent("Floorball vs West", date: floorballDates[1], location: "Ice Hall A", sport: .floorball, attendees: [SeedID.kai]),
            makeEvent("Floorball practice game", date: floorballDates[2], location: "Ice Hall B", sport: .floorball, attendees: [SeedID.kai])
        ]
        let bowlingDates = [dayOffset(-20), dayOffset(-13), dayOffset(-6)]
        let bowlingEvents = [
            makeEvent("Bowling week 1", date: bowlingDates[0], location: "Sunset Lanes", sport: .bowling, attendees: [SeedID.maya]),
            makeEvent("Bowling week 2", date: bowlingDates[1], location: "Sunset Lanes", sport: .bowling, attendees: [SeedID.maya]),
            makeEvent("Bowling week 3", date: bowlingDates[2], location: "Sunset Lanes", sport: .bowling, attendees: [SeedID.maya])
        ]
        let basketballEvents = [
            makeEvent("Basketball vs Central", date: dayOffset(-16), location: "Northside Gym", sport: .basketball, attendees: [SeedID.sam]),
            makeEvent("Basketball vs Harbor", date: dayOffset(-9), location: "Northside Gym", sport: .basketball, attendees: [SeedID.sam])
        ]
        let mainEvents = [
            makeEvent("Fall kickoff picnic", date: dayOffset(-18), location: "City Park", sport: nil, attendees: [SeedID.maya, SeedID.kai, SeedID.jordan], declined: [SeedID.sam]),
            makeEvent("Community bowling night", date: dayOffset(4), location: "Sunset Lanes", sport: nil, attendees: [SeedID.jordan], declined: [SeedID.kai])
        ]
        let upcoming = [
            makeEvent("Floorball home game", date: dayOffset(6), location: "Ice Hall A", sport: .floorball, attendees: [], declined: [SeedID.maya]),
            makeEvent("Basketball skills clinic", date: dayOffset(10), location: "Northside Gym", sport: .basketball, attendees: []),
            makeEvent("Golf skills day", date: dayOffset(-5), location: "River Greens", sport: .golf, attendees: []),
            makeEvent("Golf outing", date: dayOffset(12), location: "River Greens", sport: .golf, attendees: [])
        ]
        let events = floorballEvents + bowlingEvents + basketballEvents + mainEvents + upcoming

        let kaiGoals = [1, 2, 4]
        let kaiAssists = [0, 1, 1]
        let kaiShots = [4, 6, 8]
        var lines: [StatLine] = []
        for index in floorballEvents.indices {
            lines.append(StatLine(
                id: UUID(),
                athleteID: SeedID.kai,
                eventID: floorballEvents[index].id,
                group: .floorball,
                date: floorballEvents[index].date,
                values: ["goals": kaiGoals[index], "assists": kaiAssists[index], "shots": kaiShots[index], "saves": 0, "penalties": index == 1 ? 2 : 0]
            ))
        }
        let mayaScores = [96, 112, 126]
        let mayaStrikes = [1, 2, 3]
        let mayaSpares = [3, 4, 4]
        for index in bowlingEvents.indices {
            lines.append(StatLine(
                id: UUID(),
                athleteID: SeedID.maya,
                eventID: bowlingEvents[index].id,
                group: .bowling,
                date: bowlingEvents[index].date,
                values: ["score": mayaScores[index], "strikes": mayaStrikes[index], "spares": mayaSpares[index]]
            ))
        }
        let samPoints = [6, 11]
        let samRebounds = [3, 5]
        for index in basketballEvents.indices {
            lines.append(StatLine(
                id: UUID(),
                athleteID: SeedID.sam,
                eventID: basketballEvents[index].id,
                group: .basketball,
                date: basketballEvents[index].date,
                values: ["points": samPoints[index], "rebounds": samRebounds[index], "assists": index + 1, "steals": 1, "blocks": index]
            ))
        }
        lines.append(StatLine(
            id: UUID(),
            athleteID: SeedID.maya,
            eventID: mainEvents[0].id,
            group: .main,
            date: mainEvents[0].date,
            values: ["score": 12, "minutes": 45, "bests": 1]
        ))
        lines.append(StatLine(
            id: UUID(),
            athleteID: SeedID.kai,
            eventID: mainEvents[0].id,
            group: .main,
            date: mainEvents[0].date,
            values: ["score": 9, "minutes": 40, "bests": 0]
        ))

        let messages = [
            CommunityMessage(id: UUID(), title: "Welcome to the fall season!", body: "We’re excited to see everyone at the first practice. Bring water and your uniform.", date: dayOffset(-2), sport: nil),
            CommunityMessage(id: UUID(), title: "Bring your stick", body: "Floorball and hockey athletes: this is the same team. Sticks are at the rink.", date: dayOffset(-1), sport: .floorball),
            CommunityMessage(id: UUID(), title: "Court shoes on Friday", body: "Basketball athletes, wear indoor shoes to the clinic.", date: dayOffset(-1, hour: 12), sport: .basketball),
            CommunityMessage(id: UUID(), title: "Lane assignments", body: "Bowling athletes check in 15 minutes early at Sunset Lanes.", date: dayOffset(-3), sport: .bowling),
            CommunityMessage(id: UUID(), title: "Range balls", body: "Golf athletes, clubs are provided if you do not have your own.", date: dayOffset(-4), sport: .golf)
        ]
        return (people, events, messages, lines)
    }

    private static func makeEvent(_ title: String, date: Date, location: String, sport: Sport?, attendees: [UUID], declined: [UUID] = []) -> Event {
        Event(id: UUID(), title: title, date: date, location: location, sport: sport, reminderMinutes: ReminderLead.hour.rawValue, attendeeIDs: attendees, declinedIDs: declined)
    }

    private static func dayOffset(_ days: Int, hour: Int = 18) -> Date {
        let calendar = Calendar.current
        let shifted = calendar.date(byAdding: .day, value: days, to: Date()) ?? Date()
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: shifted) ?? shifted
    }
}

func reminderPhrase(_ minutes: Int, sport: Sport?) -> String {
    let when: String
    switch minutes {
    case 0: when = "at the time of the event"
    case 15: when = "15 minutes before"
    case 60: when = "1 hour before"
    case 1440: when = "1 day before"
    default: when = "\(minutes) minutes before"
    }
    if sport == nil {
        return "Every athlete gets a reminder \(when), like a calendar alert."
    }
    return "Approved \(sport?.rawValue ?? "team") athletes get a reminder \(when), like a calendar alert."
}

final class NotificationRelay: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationRelay()

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }
}
