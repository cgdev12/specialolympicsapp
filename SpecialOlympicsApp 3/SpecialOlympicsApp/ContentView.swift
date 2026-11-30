import SwiftUI
import Charts
import UserNotifications
import UniformTypeIdentifiers

private enum JoinStep {
    case details
    case verifyContact
    case enterCode
}

struct ContentView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var authentication: Authentication
    @State private var role: MemberRole?
    @State private var name = ""
    @State private var age = ""
    @State private var contact = ""
    @State private var organization = ""
    @State private var selectedSports: Set<Sport> = []
    @State private var joinStep: JoinStep = .details
    @State private var repeatedContact = ""
    @State private var sentCode: String?
    @State private var enteredCode = ""
    @State private var confirmError: String?
    @State private var tab = 0
    @State private var eventGroup: EventGroup = .main
    @State private var updateGroup: EventGroup = .main
    @State private var selectedEvent: Event?
    @State private var statsEvent: Event?
    @State private var showNewEvent = false
    @State private var showNewMessage = false
    @State private var editingMessage: CommunityMessage?
    @State private var deletingMessage: CommunityMessage?
    @State private var showEmailMembers = false
    @State private var showEditProfile = false
    @State private var athleteSearch = ""

    init(initialRole: MemberRole? = nil) {
        _role = State(initialValue: initialRole)
    }

    var body: some View {
        Group {
            if model.currentUser == nil {
                missingProfile
            } else {
                appTabs
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .tint(.blue)
        .onAppear {
            UNUserNotificationCenter.current().delegate = NotificationRelay.shared
        }
        .sheet(item: $selectedEvent) { event in
            EventDetail(eventID: event.id)
        }
        .sheet(item: $statsEvent) { event in
            StatEntrySheet(eventID: event.id)
        }
        .sheet(isPresented: $showNewEvent) {
            NewEventView(group: eventGroup) { model.addEvent($0) }
        }
        .sheet(isPresented: $showNewMessage) {
            NewMessageView(group: updateGroup) { model.addMessage($0) }
        }
        .sheet(item: $editingMessage) { message in
            EditMessageView(message: message) { model.updateMessage($0) }
        }
        .sheet(isPresented: $showEmailMembers) { EmailMembersView() }
        .sheet(isPresented: $showEditProfile) { if let me = model.currentUser { EditPersonalProfileView(person: me) } }
        .sheet(isPresented: thankYouBinding) {
            ThankYouLetter(name: model.currentUser?.name ?? name)
        }
        .alert("Could Not Sync", isPresented: Binding(
            get: { model.syncError != nil },
            set: { if !$0 { model.syncError = nil } }
        )) {
            Button("OK", role: .cancel) { model.syncError = nil }
        } message: {
            Text(model.syncError ?? "Please try again.")
        }
        .confirmationDialog("Delete this update?", isPresented: Binding(
            get: { deletingMessage != nil }, set: { if !$0 { deletingMessage = nil } }
        ), titleVisibility: .visible) {
            Button("Delete Update", role: .destructive) {
                if let message = deletingMessage { model.deleteMessage(message) }
                deletingMessage = nil
            }
        } message: {
            Text("This cannot be undone.")
        }
    }

    private var thankYouBinding: Binding<Bool> {
        Binding(get: { model.showThankYou }, set: { model.showThankYou = $0 })
    }

    private var profileReady: Bool {
        nameIssue == nil && ageIssue == nil && contactIssue == nil &&
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !age.isEmpty &&
        !contact.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var nameIssue: String? { InputCheck.nameIssue(name) }
    private var ageIssue: String? { InputCheck.ageIssue(age) }
    private var contactIssue: String? { InputCheck.contactIssue(contact) }

    private var onboarding: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Image(systemName: "medal.fill")
                        .font(.system(size: 48))
                        .foregroundStyle(.yellow)
                    Text("Every athlete. Every volunteer. Every moment matters.")
                        .font(.title2.bold())
                    Text("Create your profile to connect with your team and receive updates.")
                        .foregroundStyle(.secondary)
                    if role == nil {
                        rolePicker
                    } else {
                        switch joinStep {
                        case .details: profileForm
                        case .verifyContact: verifyContactForm
                        case .enterCode: enterCodeForm
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Welcome")
        }
    }

    private var missingProfile: some View {
        ContentUnavailableView {
            Label("Profile unavailable", systemImage: "person.crop.circle.badge.exclamationmark")
        } description: {
            Text("This signed-in account does not have a saved 212so profile on this device.")
        } actions: {
            Button("Sign out of 212so") {
                Task {
                    await authentication.signOut()
                    model.signOut()
                }
            }
            .buttonStyle(.borderedProminent)
        }
    }

    private var rolePicker: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("I am joining as...")
                .font(.headline)
            ForEach(MemberRole.allCases) { choice in
                Button {
                    role = choice
                    joinStep = .details
                } label: {
                    HStack {
                        Image(systemName: choice.icon).font(.title2)
                        Text(choice.rawValue).font(.headline)
                        Spacer()
                        Image(systemName: "chevron.right")
                    }
                    .padding()
                    .background(.blue.opacity(0.1), in: RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var profileForm: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("Joining as \(role?.rawValue ?? "")", systemImage: role?.icon ?? "person")
                .font(.headline)
                .foregroundStyle(.blue)
            labeledField("Your name", text: $name, issue: nameIssue, contentType: .name)
            labeledField("Your age", text: $age, issue: ageIssue, keyboard: .numberPad)
            labeledField("Email or phone number for updates", text: $contact, issue: contactIssue, contentType: .emailAddress, keyboard: .emailAddress)
            if role == .volunteer {
                TextField("Company or school (optional)", text: $organization)
                    .textFieldStyle(.roundedBorder)
            }
            if role == .athlete {
                Text("Apply for teams")
                    .font(.headline)
                Text("A coach approves each team. Floorball and hockey are the same team.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                SportChips(selection: $selectedSports)
            }
            Button("Continue") {
                joinStep = .verifyContact
                repeatedContact = ""
                sentCode = nil
                enteredCode = ""
                confirmError = nil
            }
            .buttonStyle(.borderedProminent)
            .disabled(!profileReady)
            Button("Choose a different role") {
                role = nil
                joinStep = .details
            }
            .font(.footnote)
        }
    }

    private var verifyContactForm: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Confirm your email or phone")
                .font(.headline)
            Text("You entered \(contact.trimmingCharacters(in: .whitespacesAndNewlines)). Type it again so we send the confirmation to a real address or number.")
                .foregroundStyle(.secondary)
            labeledField("Type your email or phone again", text: $repeatedContact, issue: repeatedIssue, contentType: .emailAddress, keyboard: .emailAddress)
            Button("Send confirmation") {
                let code = String(format: "%06d", Int.random(in: 0...999999))
                sentCode = code
                enteredCode = ""
                confirmError = nil
                model.sendConfirmation(contact: contact.trimmingCharacters(in: .whitespacesAndNewlines), code: code)
                joinStep = .enterCode
            }
            .buttonStyle(.borderedProminent)
            .disabled(!contactsMatch)
            Button("Back") { joinStep = .details }
                .font(.footnote)
        }
    }

    private var contactsMatch: Bool {
        InputCheck.contactIssue(repeatedContact) == nil &&
        !repeatedContact.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        InputCheck.sameContact(contact, repeatedContact)
    }

    private var repeatedIssue: String? {
        if let issue = InputCheck.contactIssue(repeatedContact) { return issue }
        let trimmed = repeatedContact.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return nil }
        if !InputCheck.sameContact(contact, repeatedContact) {
            return "Type the same email or phone number you entered above."
        }
        return nil
    }

    private var enterCodeForm: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Enter the code we sent")
                .font(.headline)
            Text("A confirmation message was sent to \(contact.trimmingCharacters(in: .whitespacesAndNewlines)). Enter the 6 numbers from that message. If you allow notifications, the same code arrives in a banner.")
                .foregroundStyle(.secondary)
            if let sentCode {
                SentMessageCard(contact: contact.trimmingCharacters(in: .whitespacesAndNewlines), code: sentCode)
            }
            labeledField("6-digit code", text: codeBinding, issue: codeIssue, keyboard: .numberPad)
            if let confirmError {
                Text(confirmError)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            Button("Confirm and continue") { finishSignup() }
                .buttonStyle(.borderedProminent)
                .disabled(enteredCode.count != 6)
            Button("Send a new code") {
                let code = String(format: "%06d", Int.random(in: 0...999999))
                sentCode = code
                enteredCode = ""
                confirmError = nil
                model.sendConfirmation(contact: contact.trimmingCharacters(in: .whitespacesAndNewlines), code: code)
            }
            .font(.footnote)
            Button("Back") { joinStep = .verifyContact }
                .font(.footnote)
        }
    }

    private var codeBinding: Binding<String> {
        Binding(
            get: { enteredCode },
            set: { newValue in
                if newValue.contains(where: \.isLetter) {
                    confirmError = "Enter the code as numbers, not letters."
                } else if confirmError == "Enter the code as numbers, not letters." {
                    confirmError = nil
                }
                enteredCode = String(newValue.filter(\.isNumber).prefix(6))
            }
        )
    }

    private var codeIssue: String? {
        if enteredCode.isEmpty { return nil }
        if enteredCode.count < 6 { return "Enter all 6 numbers." }
        return nil
    }

    private func finishSignup() {
        guard enteredCode == sentCode else {
            confirmError = "That code does not match the message we sent."
            return
        }
        guard let years = Int(age.trimmingCharacters(in: .whitespacesAndNewlines)), let role else { return }
        model.completeSignup(
            role: role,
            name: name,
            age: years,
            contact: contact,
            organization: organization,
            sports: selectedSports
        )
    }

    private func resetJoinForm() {
        role = nil
        name = ""
        age = ""
        contact = ""
        organization = ""
        selectedSports = []
        joinStep = .details
        repeatedContact = ""
        sentCode = nil
        enteredCode = ""
        confirmError = nil
    }

    private func labeledField(
        _ title: String,
        text: Binding<String>,
        issue: String?,
        contentType: UITextContentType? = nil,
        keyboard: UIKeyboardType = .default
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            TextField(title, text: text)
                .textContentType(contentType)
                .keyboardType(keyboard)
                .textInputAutocapitalization(keyboard == .emailAddress ? .never : .words)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
            if let issue {
                Text(issue)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
    }

    private var appTabs: some View {
        TabView(selection: $tab) {
            NavigationStack { eventsPage }
                .tabItem { Label("Events", systemImage: "calendar.badge.clock") }
                .tag(0)
            NavigationStack { calendarPage }
                .tabItem { Label("Calendar", systemImage: "calendar") }
                .tag(1)
            NavigationStack { communityPage }
                .tabItem { Label("Updates", systemImage: "megaphone.fill") }
                .tag(2)
            NavigationStack { profilePage }
                .tabItem { Label("Profile", systemImage: "person.crop.circle") }
                .tag(3)
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: model.currentUser?.role.icon ?? "person")
                .font(.title2)
                .foregroundStyle(.blue)
            VStack(alignment: .leading) {
                Text("Hi, \(model.currentUser?.name ?? "")")
                    .font(.headline)
                Text(model.currentUser?.role.rawValue ?? "")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var eventsPage: some View {
        VStack(spacing: 0) {
            GroupTabs(selection: $eventGroup)
                .padding(.horizontal)
                .padding(.bottom, 8)
            List {
                Section { header }
                if let reason = lockReason(for: eventGroup) {
                    Section { Text(reason).foregroundStyle(.secondary) }
                } else {
                    let upcoming = groupedEvents(eventGroup).filter { $0.date > Date() }
                    Section(eventGroup == .main ? "Main events" : "\(eventGroup.rawValue) events") {
                        if upcoming.isEmpty {
                            Text("No upcoming events in this group yet.")
                                .foregroundStyle(.secondary)
                        }
                        ForEach(upcoming) { event in
                            Button { selectedEvent = event } label: {
                                EventRow(event: event, declinedNames: model.people(ids: event.declinedIDs).map(\.name))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    if model.canEditStats {
                        let all = groupedEvents(eventGroup)
                        Section("Stat sheets") {
                            Text("Enter or change stats for any event, at any time.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                            if all.isEmpty {
                                Text("Post an event, then enter its stat sheet.")
                                    .foregroundStyle(.secondary)
                            }
                            ForEach(all) { event in
                                Button { statsEvent = event } label: {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(event.title).font(.headline)
                                        Text(event.date.formatted(date: .abbreviated, time: .shortened))
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)
                                        Text("Enter or edit stats")
                                            .font(.caption)
                                            .foregroundStyle(.blue)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Special Olympics")
        .toolbar {
            if model.currentUser?.role == .admin {
                ToolbarItem(placement: .automatic) {
                    Button { showNewEvent = true } label: { Label("Post event", systemImage: "plus") }
                }
            }
        }
    }

    private var calendarPage: some View {
        let visible = currentCalendarEvents
        return ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Team events land here with a reminder, the same way a calendar alert does.")
                    .foregroundStyle(.secondary)
                    .padding(.horizontal)
                EventCalendar(events: visible) { selectedEvent = $0 }
                    .padding(.horizontal)
                VStack(alignment: .leading, spacing: 10) {
                    Text("On your calendar")
                        .font(.headline)
                    let upcoming = visible.filter { $0.date > Date().addingTimeInterval(-3600) }.sorted { $0.date < $1.date }
                    if upcoming.isEmpty {
                        Text("Nothing on your calendar yet. Main events show up for every athlete. Team events show up after a coach approves you.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(upcoming) { event in
                        Button { selectedEvent = event } label: {
                            EventRow(event: event, declinedNames: model.people(ids: event.declinedIDs).map(\.name))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding()
            }
        }
        .navigationTitle("Calendar")
    }

    private var communityPage: some View {
        VStack(spacing: 0) {
            GroupTabs(selection: $updateGroup)
                .padding(.horizontal)
                .padding(.bottom, 8)
            List {
                if let me = model.currentUser {
                    let mine = model.notices.filter { $0.personID == me.id }
                    if !mine.isEmpty {
                        Section("Messages for you") {
                            ForEach(mine) { notice in
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(notice.title).font(.headline)
                                    Text(notice.body)
                                    Text(notice.date, style: .date)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    }
                }
                if let reason = lockReason(for: updateGroup) {
                    Section { Text(reason).foregroundStyle(.secondary) }
                } else {
                    let posts = model.messages
                        .filter { $0.sport == updateGroup.sport && ($0.audience.includes(model.currentUser?.role ?? .athlete)) }
                        .sorted { $0.date > $1.date }
                    Section(updateGroup == .main ? "Main updates" : "\(updateGroup.rawValue) updates") {
                        if posts.isEmpty {
                            Text("No updates for this group yet.")
                                .foregroundStyle(.secondary)
                        }
                        ForEach(posts) { message in
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(message.title).font(.headline)
                                    Text(message.body)
                                    Text(message.date, style: .date)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if model.currentUser?.role == .admin {
                                    Menu {
                                        Button("Edit", systemImage: "pencil") { editingMessage = message }
                                        Button("Delete", systemImage: "trash", role: .destructive) { deletingMessage = message }
                                    } label: {
                                        Image(systemName: "ellipsis.circle")
                                    }
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
            }
        }
        .navigationTitle("Updates")
        .toolbar {
            if model.currentUser?.role == .admin {
                ToolbarItem(placement: .automatic) {
                    Button { showNewMessage = true } label: { Label("Post update", systemImage: "square.and.pencil") }
                }
                ToolbarItem(placement: .automatic) {
                    Button { showEmailMembers = true } label: { Label("Email members", systemImage: "envelope") }
                }
            }
        }
    }

    private var profilePage: some View {
        List {
            Section("Your profile") {
                header
                Button("Edit personal information and role") { showEditProfile = true }
                if let me = model.currentUser {
                    Text("Age: \(me.age)")
                    Text("Phone: \(formattedPhone(me.contact))")
                    if !me.organization.isEmpty {
                        Text(me.organization)
                    }
                }
            }
            if model.currentUser?.role == .admin {
                Section("Approve athletes for each team") {
                    if model.pendingApplicationRows.isEmpty {
                        Text("No applications yet.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(model.pendingApplicationRows) { row in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(row.name).font(.headline)
                            Text("\(row.sport.rawValue) · \(row.status.rawValue)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            HStack {
                                Button("Approve") {
                                    model.setApplication(personID: row.personID, sport: row.sport, status: .approved)
                                }
                                .buttonStyle(.borderedProminent)
                                Button("Decline") {
                                    model.setApplication(personID: row.personID, sport: row.sport, status: .declined)
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                Section("Groups") {
                    ForEach(Sport.allCases) { sport in
                        DisclosureGroup(sport.rawValue) {
                            let members = model.groupMembers(for: sport)
                            if members.isEmpty { Text("No members yet.").foregroundStyle(.secondary) }
                            ForEach(members) { person in
                                HStack {
                                    VStack(alignment: .leading) { Text(person.name); Text(person.role.rawValue).font(.caption).foregroundStyle(.secondary) }
                                    Spacer()
                                    if person.role == .athlete, model.status(for: sport, personID: person.id) == .approved {
                                        Button("Remove", role: .destructive) { model.setApplication(personID: person.id, sport: sport, status: .declined) }
                                            .font(.caption)
                                    }
                                }
                            }
                            Menu("Add athlete") {
                                ForEach(model.athletes.filter { model.status(for: sport, personID: $0.id) != .approved }) { athlete in
                                    Button(athlete.name) { model.setApplication(personID: athlete.id, sport: sport, status: .approved) }
                                }
                            }
                        }
                    }
                }
                Section("Athletes") {
                    Text("Only you can enter or change stats, and you can do it at any time. Athletes can view the graph and cannot change it.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    TextField("Search athletes", text: $athleteSearch)
                    ForEach(model.athletes.filter { athleteSearch.isEmpty || $0.name.localizedCaseInsensitiveContains(athleteSearch) }) { athlete in
                        NavigationLink(athlete.name) {
                            AthleteStatsPage(athleteID: athlete.id)
                        }
                    }
                }
            }
            if model.currentUser?.role == .athlete, let me = model.currentUser {
                Section("Your teams") {
                    Text("Floorball and hockey are the same team. A coach approves each application.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    ForEach(Sport.allCases) { sport in
                        HStack {
                            Label(sport.rawValue, systemImage: sport.icon)
                            Spacer()
                            if let status = model.status(for: sport, personID: me.id) {
                                Text(status.rawValue)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            } else {
                                Button("Apply") { model.apply(to: sport) }
                            }
                        }
                    }
                }
                Section("Your stats") {
                    Text("Only a coach can add or change stats.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    StatGraph(athleteID: me.id, editableNote: false)
                }
                Section("Showing up") {
                    Text("Attendance streak: \(athleteStreak) events")
                        .font(.headline)
                    Text("The streak counts past events you said you were coming to.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Section("Badges earned") {
                    BadgeRow(streak: athleteStreak, hasStats: !model.statLines.filter { $0.athleteID == me.id }.isEmpty)
                }
            }
            if let me = model.currentUser, me.role == .volunteer {
                Section("Volunteer attendance history") {
                    let past = model.events.filter { $0.date < Date() && $0.attendeeIDs.contains(me.id) }.sorted { $0.date > $1.date }
                    Text("Past events you answered Yes to. This is not verified attendance.")
                        .font(.footnote).foregroundStyle(.secondary)
                    if past.isEmpty { Text("No past events yet.").foregroundStyle(.secondary) }
                    ForEach(past) { event in
                        VStack(alignment: .leading) {
                            Text(event.title)
                            Text(event.date.formatted(date: .abbreviated, time: .shortened)).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    if past.contains(where: { $0.date.addingTimeInterval(24 * 60 * 60) <= Date() }) {
                        Button { model.showThankYou = true } label: { Label("Your thank-you letter", systemImage: "heart.text.square.fill") }
                    }
                }
            }
            Section("Account") {
                Button("Reset app profile", role: .destructive) {
                    guard let email = authentication.currentUser?.email else { return }
                    authentication.resetOnboardingProfile(for: email)
                    model.signOut()
                }
                Text("This keeps your verified 212so email account, but lets you redo your role, phone number, and profile details.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Profile")
        .toolbar {
            ToolbarItem(placement: .automatic) {
                Button("Sign out") {
                    Task {
                        await authentication.signOut()
                        model.signOut()
                    }
                }
            }
        }
    }

    private func formattedPhone(_ value: String) -> String {
        let digits = String(value.filter(\.isNumber).prefix(10))
        guard digits.count == 10 else { return value }
        return "\(digits.prefix(3))-\(digits.dropFirst(3).prefix(3))-\(digits.suffix(4))"
    }

    private var athleteStreak: Int {
        guard let me = model.currentUser else { return 0 }
        return model.events.filter { $0.date < Date() && $0.attendeeIDs.contains(me.id) }.count
    }

    private var currentCalendarEvents: [Event] {
        guard let me = model.currentUser else { return [] }
        return model.calendarEvents(for: me)
    }

    private func groupedEvents(_ group: EventGroup) -> [Event] {
        model.events.filter { $0.sport == group.sport }.sorted { $0.date < $1.date }
    }

    private func lockReason(for group: EventGroup) -> String? {
        guard let me = model.currentUser, me.role == .athlete, let sport = group.sport else { return nil }
        switch model.status(for: sport, personID: me.id) {
        case .approved:
            return nil
        case .pending:
            return "Waiting for a coach to approve you for \(sport.rawValue). Team events and updates stay hidden until then."
        case .declined:
            return "A coach has not approved you for \(sport.rawValue)."
        case nil:
            return "Apply for \(sport.rawValue) from your profile. A coach approves each team."
        }
    }
}

struct GroupTabs: View {
    @Binding var selection: EventGroup
    var groups: [EventGroup] = EventGroup.allCases

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(groups) { group in
                    Button(group.rawValue) { selection = group }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(selection == group ? Color.blue : Color.blue.opacity(0.12), in: Capsule())
                        .foregroundStyle(selection == group ? Color.white : Color.blue)
                }
            }
            .padding(.vertical, 4)
        }
    }
}

struct SportChips: View {
    @Binding var selection: Set<Sport>

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 8)], spacing: 8) {
            ForEach(Sport.allCases) { sport in
                Button {
                    if selection.contains(sport) { selection.remove(sport) } else { selection.insert(sport) }
                } label: {
                    Label(sport.rawValue, systemImage: selection.contains(sport) ? "checkmark.circle.fill" : sport.icon)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(selection.contains(sport) ? Color.blue : Color.blue.opacity(0.1), in: Capsule())
                        .foregroundStyle(selection.contains(sport) ? Color.white : Color.blue)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct EventRow: View {
    let event: Event
    var declinedNames: [String] = []

    var body: some View {
        HStack(alignment: .top) {
            Image(systemName: "calendar")
                .foregroundStyle(.blue)
            VStack(alignment: .leading, spacing: 4) {
                Text(event.title).font(.headline)
                Text(event.date.formatted(date: .abbreviated, time: .shortened))
                    .font(.subheadline)
                Text(event.location)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Label(reminderPhrase(event.reminderMinutes, sport: event.sport), systemImage: "bell.fill")
                    .font(.caption)
                    .foregroundStyle(.blue)
                if !declinedNames.isEmpty {
                    Label("Can’t make it: \(declinedNames.joined(separator: ", "))", systemImage: "xmark.circle")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text("\(event.attendeeIDs.count)")
                .font(.headline)
                .foregroundStyle(.blue)
        }
    }
}

struct EventDetail: View {
    let eventID: UUID
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var showStats = false
    @State private var showEditor = false
    @State private var confirmDelete = false

    private var event: Event? { model.events.first { $0.id == eventID } }

    var body: some View {
        NavigationStack {
            Group {
                if let event {
                    List {
                        Section {
                            Text(event.title).font(.title2.bold())
                            Label(event.sport?.rawValue ?? "Main event", systemImage: "person.3.fill")
                            Label(event.date.formatted(date: .long, time: .shortened), systemImage: "calendar")
                            Label(event.location, systemImage: "mappin.and.ellipse")
                            Label(reminderPhrase(event.reminderMinutes, sport: event.sport), systemImage: "bell.fill")
                        }
                        Section("Are you coming?") {
                            RSVPChoice(response: model.response(for: event.id)) { coming in
                                model.setComing(coming, eventID: event.id)
                            }
                        }
                        Section("Attendance") {
                            HStack {
                                StatBadge(count: model.volunteersAndAdmins(ids: event.attendeeIDs).count, label: "Volunteers", icon: "heart.fill")
                                StatBadge(count: model.people(ids: event.attendeeIDs, role: .athlete).count, label: "Athletes", icon: "figure.run")
                                StatBadge(count: event.declinedIDs.count, label: "Can’t make it", icon: "xmark.circle.fill")
                            }
                        }
                        if model.currentUser?.role == .admin {
                            attendanceSection(
                                title: "Athletes coming",
                                people: model.people(ids: event.attendeeIDs, role: .athlete),
                                icon: "figure.run",
                                empty: "No athletes yet"
                            )
                            attendanceSection(
                                title: "Volunteers coming",
                                people: model.volunteersAndAdmins(ids: event.attendeeIDs),
                                icon: "heart.fill",
                                empty: "No volunteers or coaches yet"
                            )
                        }
                        attendanceSection(
                            title: "Can’t make it",
                            people: model.people(ids: event.declinedIDs),
                            icon: "xmark.circle.fill",
                            empty: "Nobody has said they can’t make it"
                        )
                        Section("Stat sheet") {
                            Text(event.group.sheetNote)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                            if model.canEditStats {
                                Button("Enter or edit the stat sheet") { showStats = true }
                                Text("You can enter or change these numbers at any time.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            let sheets = sheets(for: event)
                            if sheets.isEmpty {
                                Text(model.canEditStats
                                     ? "No stat sheet yet. Enter one for each athlete."
                                     : "Your coach has not entered a stat sheet for this event yet.")
                                    .foregroundStyle(.secondary)
                            } else if model.canEditStats {
                                ForEach(sheets) { line in
                                    statSheetRow(line)
                                }
                            } else if let me = model.currentUser, me.role == .athlete, let line = sheets.first(where: { $0.athleteID == me.id }) {
                                statSheetRow(line)
                                Text("Only a coach can change these numbers.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            } else if model.currentUser?.role == .athlete {
                                Text("Your coach has not entered your stats for this event yet.")
                                    .foregroundStyle(.secondary)
                            } else {
                                Text("A coach enters the stat sheet for each athlete.")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                } else {
                    Text("This event is no longer available.")
                }
            }
            .navigationTitle("Event")
            .toolbar {
                ToolbarItem(placement: .automatic) { Button("Done") { dismiss() } }
            }
            .sheet(isPresented: $showStats) {
                StatEntrySheet(eventID: eventID)
            }
            .sheet(isPresented: $showEditor) {
                if let event { EditEventView(event: event) { model.updateEvent($0) } }
            }
            .confirmationDialog("Delete this event?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete Event", role: .destructive) {
                    if let event { model.deleteEvent(event); dismiss() }
                }
            } message: {
                Text("The event and its RSVPs will be removed for everyone.")
            }
            .toolbar {
                if model.currentUser?.role == .admin, event != nil {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Button("Edit event", systemImage: "pencil") { showEditor = true }
                            Button("Delete event", systemImage: "trash", role: .destructive) { confirmDelete = true }
                        } label: { Image(systemName: "ellipsis.circle") }
                    }
                }
            }
        }
    }

    private func sheets(for event: Event) -> [StatLine] {
        model.statLines.filter { $0.eventID == event.id }
    }

    @ViewBuilder
    private func attendanceSection(title: String, people: [Person], icon: String, empty: String) -> some View {
        Section(title) {
            if people.isEmpty {
                Text(empty)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(people) { person in
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(person.name)
                            Text(person.role.rawValue)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: icon)
                    }
                }
            }
        }
    }

    private func statSheetRow(_ line: StatLine) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(model.people.first { $0.id == line.athleteID }?.name ?? "Athlete")
                .font(.headline)
            StatReadout(group: line.group, line: line)
        }
        .padding(.vertical, 4)
    }
}

struct RSVPChoice: View {
    let response: EventResponse?
    let choose: (Bool) -> Void

    var body: some View {
        HStack(spacing: 10) {
            option(title: "Yes", icon: "checkmark", selected: response == .coming, color: .green) {
                choose(true)
            }
            option(title: "No", icon: "xmark", selected: response == .notComing, color: .red) {
                choose(false)
            }
        }
    }

    private func option(title: String, icon: String, selected: Bool, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(selected ? color : color.opacity(0.13), in: RoundedRectangle(cornerRadius: 10))
                .foregroundStyle(selected ? Color.white : color)
        }
        .buttonStyle(.plain)
    }
}

struct StatBadge: View {
    let count: Int
    let label: String
    let icon: String

    var body: some View {
        VStack {
            Image(systemName: icon)
            Text("\(count)").font(.title.bold())
            Text(label).font(.caption)
        }
        .frame(maxWidth: .infinity)
        .padding(10)
        .background(.blue.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
    }
}

struct EventCalendar: View {
    let events: [Event]
    let onSelect: (Event) -> Void
    private let columns = Array(repeating: GridItem(.flexible()), count: 7)

    private var days: [Date] {
        let calendar = Calendar.current
        let start = calendar.dateInterval(of: .month, for: .now)?.start ?? .now
        let count = calendar.range(of: .day, in: .month, for: .now)?.count ?? 30
        return (0..<count).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    var body: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            ForEach(Array(["S", "M", "T", "W", "T", "F", "S"].enumerated()), id: \.offset) { _, symbol in
                Text(symbol).font(.caption.bold()).foregroundStyle(.secondary)
            }
            ForEach(days, id: \.self) { day in
                let matching = events.filter { Calendar.current.isDate($0.date, inSameDayAs: day) }
                Button {
                    if let event = matching.first { onSelect(event) }
                } label: {
                    VStack(spacing: 4) {
                        Text("\(Calendar.current.component(.day, from: day))")
                        Circle()
                            .fill(matching.isEmpty ? Color.clear : Color.blue)
                            .frame(width: 6, height: 6)
                    }
                    .frame(height: 38)
                }
                .buttonStyle(.plain)
                .disabled(matching.isEmpty)
            }
        }
    }
}

struct SentMessageCard: View {
    let contact: String
    let code: String

    private var isEmail: Bool { contact.contains("@") }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(isEmail ? "Confirmation email" : "Confirmation text", systemImage: isEmail ? "envelope.fill" : "message.fill")
                .font(.headline)
            Text("To: \(contact)")
                .font(.subheadline)
            Text("Your Special Olympics confirmation code is \(code). Enter it in the app so we know this \(isEmail ? "email" : "phone number") is real.")
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.blue.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
    }
}

struct NewEventView: View {
    @Environment(\.dismiss) private var dismiss
    let group: EventGroup
    let onCreate: (Event) -> Void
    @State private var title = ""
    @State private var location = ""
    @State private var date = Date()
    @State private var reminder: ReminderLead = .hour

    var body: some View {
        NavigationStack {
            Form {
                TextField("Event title", text: $title)
                DatePicker("Date and time", selection: $date)
                TextField("Location", text: $location)
                Picker("Reminder", selection: $reminder) {
                    ForEach(ReminderLead.allCases) { lead in
                        Text(lead.label).tag(lead)
                    }
                }
                Section {
                    Text(group == .main
                         ? "This goes on the main calendar. Every athlete gets the reminder."
                         : "This goes on the \(group.rawValue) calendar. Approved athletes on that team get the reminder.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    Text("You can enter or change the stat sheet for this event at any time after posting.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle(group == .main ? "Main event" : "\(group.rawValue) event")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Post") {
                        onCreate(Event(
                            id: UUID(),
                            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                            date: date,
                            location: location.trimmingCharacters(in: .whitespacesAndNewlines),
                            sport: group.sport,
                            reminderMinutes: reminder.rawValue,
                            attendeeIDs: []
                        ))
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || location.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

struct NewMessageView: View {
    @Environment(\.dismiss) private var dismiss
    let group: EventGroup
    let onCreate: (CommunityMessage) -> Void
    @State private var title = ""
    @State private var bodyText = ""
    @State private var audience: UpdateAudience = .everyone

    var body: some View {
        NavigationStack {
            Form {
                TextField("Update title", text: $title)
                TextEditor(text: $bodyText).frame(minHeight: 130)
                Picker("Who can see this?", selection: $audience) {
                    ForEach(UpdateAudience.allCases) { audience in
                        Text(audience.label).tag(audience)
                    }
                }
                Section {
                    Text(group == .main
                         ? "This update goes to everyone."
                         : "This update goes only to the \(group.rawValue) group.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                }
            }
            .navigationTitle(group == .main ? "Main update" : "\(group.rawValue) update")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Post") {
                        onCreate(CommunityMessage(
                            id: UUID(),
                            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                            body: bodyText.trimmingCharacters(in: .whitespacesAndNewlines),
                            date: Date(),
                            sport: group.sport,
                            audience: audience
                        ))
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || bodyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

struct EditPersonalProfileView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    let person: Person
    @State private var name: String
    @State private var age: String
    @State private var phone: String
    @State private var role: MemberRole
    @State private var error: String?
    @State private var saving = false

    init(person: Person) {
        self.person = person
        _name = State(initialValue: person.name)
        _age = State(initialValue: String(person.age))
        _phone = State(initialValue: person.contact)
        _role = State(initialValue: person.role == .athlete ? .athlete : .volunteer)
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $name)
                TextField("Age", text: $age).keyboardType(.numberPad)
                TextField("Phone", text: $phone).keyboardType(.phonePad)
                if person.role == .admin {
                    Text("Your Head Coach role is managed by an administrator.").foregroundStyle(.secondary)
                } else {
                    Picker("Role", selection: $role) {
                        Text("Athlete").tag(MemberRole.athlete)
                        Text("Volunteer").tag(MemberRole.volunteer)
                    }
                    Text("Head Coach access requires approval.").font(.footnote).foregroundStyle(.secondary)
                }
                if let error { Text(error).foregroundStyle(.red) }
            }
            .navigationTitle("Edit profile")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                              InputCheck.nameIssue(name) == nil, let years = Int(age), (1...120).contains(years),
                              InputCheck.isPhone(phone) else { error = "Enter a name, an age from 1 to 120, and a valid phone number."; return }
                        saving = true
                        Task {
                            do {
                                _ = try await SharedDataSync.shared.saveProfile(name: name, phone: phone, age: years, role: role)
                                await model.refreshSharedData()
                                dismiss()
                            } catch { self.error = error.localizedDescription; saving = false }
                        }
                    }.disabled(saving)
                }
            }
        }
    }
}

struct EmailMembersView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var selected: Set<UUID> = []
    @State private var subject = ""
    @State private var bodyText = ""

    private var recipients: [Person] { model.people.filter { !$0.email.isEmpty } }

    var body: some View {
        NavigationStack {
            Form {
                Section("Recipients") {
                    Button(selected.count == recipients.count ? "Clear selection" : "Select all") {
                        selected = selected.count == recipients.count ? [] : Set(recipients.map(\.id))
                    }
                    ForEach(recipients) { person in
                        Toggle(isOn: Binding(get: { selected.contains(person.id) }, set: { checked in
                            if checked { selected.insert(person.id) } else { selected.remove(person.id) }
                        })) {
                            VStack(alignment: .leading) {
                                Text(person.name)
                                Text(person.role.rawValue).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                Section("Email") {
                    TextField("Subject", text: $subject)
                    TextEditor(text: $bodyText).frame(minHeight: 150)
                }
                Section {
                    Text("Only Head Coaches can send email. Each selected member receives an individual message.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Email members")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Send") {
                        model.emailMembers(recipients.filter { selected.contains($0.id) }, subject: subject, body: bodyText)
                        dismiss()
                    }
                    .disabled(selected.isEmpty || subject.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || bodyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

/// Coach-only editor. The event ID and attendee list remain unchanged, while
/// the server updates the shared event for every signed-in device.
struct EditEventView: View {
    @Environment(\.dismiss) private var dismiss
    let event: Event
    let onSave: (Event) -> Void
    @State private var title: String
    @State private var location: String
    @State private var date: Date
    @State private var reminder: ReminderLead

    init(event: Event, onSave: @escaping (Event) -> Void) {
        self.event = event
        self.onSave = onSave
        _title = State(initialValue: event.title)
        _location = State(initialValue: event.location)
        _date = State(initialValue: event.date)
        _reminder = State(initialValue: ReminderLead.allCases.min(by: { abs($0.rawValue - event.reminderMinutes) < abs($1.rawValue - event.reminderMinutes) }) ?? .hour)
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Event title", text: $title)
                DatePicker("Date and time", selection: $date)
                TextField("Location", text: $location)
                Picker("Reminder", selection: $reminder) {
                    ForEach(ReminderLead.allCases) { lead in Text(lead.label).tag(lead) }
                }
            }
            .navigationTitle("Edit event")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(Event(id: event.id, title: title.trimmingCharacters(in: .whitespacesAndNewlines), date: date,
                                     location: location.trimmingCharacters(in: .whitespacesAndNewlines), sport: event.sport,
                                     reminderMinutes: reminder.rawValue, attendeeIDs: event.attendeeIDs, declinedIDs: event.declinedIDs))
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || location.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

/// Coach-only editor for an existing shared update.
struct EditMessageView: View {
    @Environment(\.dismiss) private var dismiss
    let message: CommunityMessage
    let onSave: (CommunityMessage) -> Void
    @State private var title: String
    @State private var bodyText: String

    init(message: CommunityMessage, onSave: @escaping (CommunityMessage) -> Void) {
        self.message = message
        self.onSave = onSave
        _title = State(initialValue: message.title)
        _bodyText = State(initialValue: message.body)
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Update title", text: $title)
                TextEditor(text: $bodyText).frame(minHeight: 130)
            }
            .navigationTitle("Edit update")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(CommunityMessage(id: message.id, title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                                                body: bodyText.trimmingCharacters(in: .whitespacesAndNewlines), date: message.date, sport: message.sport))
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || bodyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

struct StatEntrySheet: View {
    let eventID: UUID
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var athleteID: UUID?
    @State private var values: [String: String] = [:]
    @State private var letterWarning: String?
    @State private var attempted = false
    @State private var showConfirm = false
    @State private var importingBowling = false
    @State private var importMessage: String?
    @FocusState private var focused: Bool

    private var event: Event? { model.events.first { $0.id == eventID } }

    var body: some View {
        NavigationStack {
            Group {
                if !model.canEditStats {
                    Text("Only a coach can enter stats.")
                        .foregroundStyle(.secondary)
                } else if let event {
                    form(event: event, group: event.group)
                } else {
                    Text("This event is no longer available.")
                }
            }
            .navigationTitle("Stat sheet")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                if event?.group == .bowling {
                    ToolbarItem(placement: .automatic) {
                        Button("Upload scores for all athletes") { importingBowling = true }
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { focused = false }
                }
            }
        }
        .onAppear { prepare() }
        .fileImporter(isPresented: $importingBowling, allowedContentTypes: [.commaSeparatedText, .plainText]) { result in
            switch result {
            case .success(let url): importBowlingCSV(url)
            case .failure(let error): importMessage = "The score file could not be opened. \(error.localizedDescription)"
            }
        }
        .alert("Bowling import", isPresented: Binding(get: { importMessage != nil }, set: { if !$0 { importMessage = nil } })) {
            Button("OK", role: .cancel) { importMessage = nil }
        } message: { Text(importMessage ?? "") }
    }

    private func form(event: Event, group: EventGroup) -> some View {
        let athletes = model.eligibleAthletes(for: group)
        return Form {
            Section {
                Text(group.sheetNote)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Text(event.title)
                Text(event.date.formatted(date: .abbreviated, time: .shortened))
                    .foregroundStyle(.secondary)
            }
            if athletes.isEmpty {
                Section {
                    Text(group.sport.map { "Approve an athlete for \($0.rawValue) before entering stats." }
                         ?? "No athletes are signed up yet.")
                        .foregroundStyle(.secondary)
                }
            } else {
                Section("Athlete") {
                    Picker("Athlete", selection: $athleteID) {
                        ForEach(athletes) { athlete in
                            let saved = model.statLine(eventID: event.id, athleteID: athlete.id) != nil
                            Text(saved ? "\(athlete.name) · sheet saved" : athlete.name).tag(Optional(athlete.id))
                        }
                    }
                    .onChange(of: athleteID) { _, _ in loadExisting(group: group) }
                }
                Section("Numbers only") {
                    if let letterWarning {
                        Text(letterWarning)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                    ForEach(group.kinds) { kind in
                        VStack(alignment: .leading, spacing: 4) {
                            TextField(kind.label, text: numberBinding(kind.key))
                                .keyboardType(.numberPad)
                                .focused($focused)
                            Text("\(kind.min)–\(kind.max)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            if let issue = liveIssue(kind) {
                                Text(issue)
                                    .font(.caption)
                                    .foregroundStyle(.red)
                            }
                        }
                    }
                    Text("Enter 0 if the athlete had none. Letters are not accepted.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Section {
                    Button("Review these numbers") {
                        attempted = true
                        focused = false
                        if parsed(group) != nil { showConfirm = true }
                    }
                }
            }
        }
        .sheet(isPresented: $showConfirm) {
            if let athleteID, let ready = parsed(group) {
                NavigationStack {
                    StatConfirmView(eventID: event.id, athleteID: athleteID, group: group, values: ready) {
                        dismiss()
                    }
                }
            }
        }
    }

    private func prepare() {
        guard let group = event?.group else { return }
        if values.isEmpty {
            for kind in group.kinds { values[kind.key] = "" }
        }
        if athleteID == nil {
            athleteID = model.eligibleAthletes(for: group).first?.id
        }
        loadExisting(group: group)
    }

    private func loadExisting(group: EventGroup) {
        guard let athleteID else { return }
        if let line = model.statLine(eventID: eventID, athleteID: athleteID) {
            for kind in group.kinds {
                values[kind.key] = String(line.values[kind.key] ?? 0)
            }
        } else {
            for kind in group.kinds { values[kind.key] = "" }
        }
        attempted = false
        letterWarning = nil
    }

    private func numberBinding(_ key: String) -> Binding<String> {
        Binding(
            get: { values[key, default: ""] },
            set: { newValue in
                if newValue.contains(where: \.isLetter) {
                    letterWarning = "Use numbers only, not letters."
                } else {
                    letterWarning = nil
                }
                values[key] = newValue.filter(\.isNumber)
            }
        )
    }

    private func liveIssue(_ kind: StatKind) -> String? {
        let raw = values[kind.key, default: ""]
        if raw.isEmpty { return attempted ? "Enter \(kind.label) as a number." : nil }
        return InputCheck.wholeNumberIssue(raw, label: kind.label, min: kind.min, max: kind.max)
    }

    private func parsed(_ group: EventGroup) -> [String: Int]? {
        var result: [String: Int] = [:]
        for kind in group.kinds {
            let raw = values[kind.key, default: ""]
            if InputCheck.wholeNumberIssue(raw, label: kind.label, min: kind.min, max: kind.max) != nil { return nil }
            guard let number = Int(raw) else { return nil }
            result[kind.key] = number
        }
        return result
    }

    private func importBowlingCSV(_ url: URL) {
        guard let event else { return }
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        do {
            let text = try String(contentsOf: url, encoding: .utf8)
            let rows = try BowlingScoreCSV.parse(text)
            Task {
                if let error = await model.importBowlingScores(eventID: event.id, rows: rows) { importMessage = error }
                else { loadExisting(group: event.group); importMessage = "Saved \(rows.count) Bowling score\(rows.count == 1 ? "" : "s")." }
            }
        } catch { importMessage = error.localizedDescription }
    }
}

enum BowlingScoreCSV {
    static func parse(_ text: String) throws -> [BowlingImportRow] {
        let rows = text.split(whereSeparator: \.isNewline).map { $0.split(separator: ",", omittingEmptySubsequences: false).map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) } }
        guard let header = rows.first(where: { $0.contains(where: { ["athlete", "athlete name", "name"].contains($0.lowercased()) }) }) else { throw ImportError("The score file is empty or has no athlete header.") }
        let names = header.map { $0.lowercased().replacingOccurrences(of: "_", with: " ") }
        guard let athlete = names.firstIndex(where: { $0 == "athlete" || $0 == "athlete name" || $0 == "name" }),
              let game1 = names.firstIndex(where: { $0 == "game 1" || $0 == "game1" }),
              let game2 = names.firstIndex(where: { $0 == "game 2" || $0 == "game2" }),
              let total = names.firstIndex(where: { $0 == "total" }) else {
            throw ImportError("Use these Excel column headers: Athlete, Game 1, Game 2, Total.")
        }
        let needed = max(athlete, game1, game2, total)
        var imported: [BowlingImportRow] = []
        let headerIndex = rows.firstIndex(of: header) ?? 0
        for (offset, row) in rows.dropFirst(headerIndex + 1).enumerated() where row.count > athlete && !row[athlete].isEmpty {
            guard row.count > needed, let one = Int(row[game1]), let two = Int(row[game2]), let sum = Int(row[total]), !row[athlete].isEmpty else {
                throw ImportError("Row \(offset + 2) needs an athlete name and numeric Game 1, Game 2, and Total.")
            }
            imported.append(BowlingImportRow(athleteName: row[athlete], game1: one, game2: two, total: sum))
        }
        guard !imported.isEmpty else { throw ImportError("There are no Bowling scores to import.") }
        return imported
    }

    struct ImportError: LocalizedError {
        let message: String
        init(_ message: String) { self.message = message }
        var errorDescription: String? { message }
    }
}

struct StatConfirmView: View {
    let eventID: UUID
    let athleteID: UUID
    let group: EventGroup
    let values: [String: Int]
    let finish: () -> Void
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var message: String?

    var body: some View {
        Form {
            Section {
                Text("Check that every value is a real number before it is saved.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Text(model.people.first { $0.id == athleteID }?.name ?? "Athlete").font(.headline)
                Text(model.events.first { $0.id == eventID }?.title ?? "Event")
                Text(model.events.first { $0.id == eventID }?.date.formatted(date: .abbreviated, time: .omitted) ?? "")
                    .foregroundStyle(.secondary)
            }
            Section("Stat sheet") {
                ForEach(group.kinds) { kind in
                    HStack {
                        Text(kind.label)
                        Spacer()
                        Text("\(values[kind.key] ?? 0)")
                            .font(.headline.monospacedDigit())
                    }
                }
            }
            if let message {
                Section { Text(message).foregroundStyle(.red) }
            }
            Section {
                Button("These numbers are correct") {
                    if let error = model.saveStatLine(eventID: eventID, athleteID: athleteID, values: values) {
                        message = error
                    } else {
                        finish()
                    }
                }
                .buttonStyle(.borderedProminent)
                Button("Go back and edit") { dismiss() }
            }
        }
        .navigationTitle("Confirm stats")
    }
}

struct StatReadout: View {
    let group: EventGroup
    let line: StatLine

    var body: some View {
        ForEach(group.kinds) { kind in
            HStack {
                Text(kind.label)
                Spacer()
                Text("\(line.values[kind.key] ?? 0)")
                    .font(.headline.monospacedDigit())
            }
        }
    }
}

/// Coach-only editor for one saved stat sheet entry: the date and every number can change at any time.
struct StatLineEditSheet: View {
    let lineID: UUID
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var date = Date()
    @State private var values: [String: String] = [:]
    @State private var letterWarning: String?
    @State private var attempted = false
    @State private var message: String?
    @State private var loaded = false
    @FocusState private var focused: Bool

    private var line: StatLine? { model.statLines.first { $0.id == lineID } }

    var body: some View {
        NavigationStack {
            Group {
                if !model.canEditStats {
                    Text("Only a coach can change stats.")
                        .foregroundStyle(.secondary)
                } else if let line {
                    form(line: line)
                } else {
                    Text("This stat sheet is no longer available.")
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Edit stat sheet")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { focused = false }
                }
            }
        }
        .onAppear { load() }
    }

    private func form(line: StatLine) -> some View {
        let group = line.group
        return Form {
            Section {
                Text(model.people.first { $0.id == line.athleteID }?.name ?? "Athlete").font(.headline)
                Text(model.eventTitle(line.eventID))
                Text(group.sheetNote)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Section("Date") {
                DatePicker("Date", selection: $date, displayedComponents: .date)
                Text("This moves the point on the graph. You can set any date.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("Numbers only") {
                if let letterWarning {
                    Text(letterWarning)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
                ForEach(group.kinds) { kind in
                    VStack(alignment: .leading, spacing: 4) {
                        TextField(kind.label, text: numberBinding(kind.key))
                            .keyboardType(.numberPad)
                            .focused($focused)
                        Text("\(kind.min)–\(kind.max)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        if let issue = liveIssue(kind) {
                            Text(issue)
                                .font(.caption)
                                .foregroundStyle(.red)
                        }
                    }
                }
                Text("Enter 0 if the athlete had none. Letters are not accepted.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let message {
                Section { Text(message).foregroundStyle(.red) }
            }
            Section {
                Button("Save changes") {
                    attempted = true
                    focused = false
                    guard let ready = parsed(group) else { return }
                    if let error = model.updateStatLine(lineID: lineID, date: date, values: ready) {
                        message = error
                    } else {
                        dismiss()
                    }
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }

    private func load() {
        guard !loaded, let line else { return }
        loaded = true
        date = line.date
        for kind in line.group.kinds {
            values[kind.key] = String(line.values[kind.key] ?? 0)
        }
    }

    private func numberBinding(_ key: String) -> Binding<String> {
        Binding(
            get: { values[key, default: ""] },
            set: { newValue in
                if newValue.contains(where: \.isLetter) {
                    letterWarning = "Use numbers only, not letters."
                } else {
                    letterWarning = nil
                }
                values[key] = newValue.filter(\.isNumber)
            }
        )
    }

    private func liveIssue(_ kind: StatKind) -> String? {
        let raw = values[kind.key, default: ""]
        if raw.isEmpty { return attempted ? "Enter \(kind.label) as a number." : nil }
        return InputCheck.wholeNumberIssue(raw, label: kind.label, min: kind.min, max: kind.max)
    }

    private func parsed(_ group: EventGroup) -> [String: Int]? {
        var result: [String: Int] = [:]
        for kind in group.kinds {
            let raw = values[kind.key, default: ""]
            if InputCheck.wholeNumberIssue(raw, label: kind.label, min: kind.min, max: kind.max) != nil { return nil }
            guard let number = Int(raw) else { return nil }
            result[kind.key] = number
        }
        return result
    }
}

struct AthleteStatsPage: View {
    let athleteID: UUID
    @EnvironmentObject private var model: AppModel

    var body: some View {
        List {
            if let athlete = model.people.first(where: { $0.id == athleteID }) {
                Section {
                    Text(athlete.name).font(.headline)
                    Text(model.canEditStats
                         ? "Tap any stat sheet entry below to change its date or numbers, at any time."
                         : "Read only. Only a coach can change these numbers.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            Section {
                StatGraph(athleteID: athleteID, editableNote: true)
            }
        }
        .navigationTitle("Stats")
    }
}

struct PlotPoint: Identifiable {
    let id: UUID
    let date: Date
    let value: Int
}

struct StatGraph: View {
    let athleteID: UUID
    let editableNote: Bool
    @EnvironmentObject private var model: AppModel
    @State private var group: EventGroup?
    @State private var statKey = ""

    private var person: Person? { model.people.first { $0.id == athleteID } }

    private var groups: [EventGroup] {
        guard let person else { return [] }
        if person.role == .athlete {
            return EventGroup.allCases.filter { item in
                guard let sport = item.sport else { return true }
                return model.status(for: sport, personID: person.id) == .approved
            }
        }
        return EventGroup.allCases
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if groups.isEmpty {
                Text("When a coach approves a team, stats for that team show up here.")
                    .foregroundStyle(.secondary)
            } else if let group {
                GroupTabs(
                    selection: Binding(
                        get: { group },
                        set: { self.group = $0 }
                    ),
                    groups: groups
                )
                Text(group.sheetNote)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(group.kinds) { kind in
                            Button {
                                statKey = kind.key
                            } label: {
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(statKey == kind.key ? Color.blue : Color.gray.opacity(0.35))
                                        .frame(width: 8, height: 8)
                                    Text(kind.label)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(statKey == kind.key ? Color.blue.opacity(0.12) : Color.clear, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                if let kind = group.kinds.first(where: { $0.key == statKey }) {
                    StatGraphDetail(athleteID: athleteID, group: group, kind: kind)
                }
                Text(editableNote && model.canEditStats
                     ? "Tap a stat sheet entry below to change its date or numbers."
                     : "Only a coach can add or change these numbers.")
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .onAppear { pickDefaults() }
        .onChange(of: group) { _, newGroup in
            guard let newGroup else { return }
            if !newGroup.kinds.contains(where: { $0.key == statKey }) {
                statKey = newGroup.kinds.first?.key ?? ""
            }
        }
    }

    private func pickDefaults() {
        if group == nil || groups.contains(group!) == false {
            group = groups.first
            statKey = groups.first?.kinds.first?.key ?? ""
        } else if statKey.isEmpty {
            statKey = group?.kinds.first?.key ?? ""
        }
    }

}

struct StatGraphDetail: View {
    let athleteID: UUID
    let group: EventGroup
    let kind: StatKind
    @EnvironmentObject private var model: AppModel
    @State private var editingLine: StatLine?

    private var points: [PlotPoint] {
        model.lines(for: athleteID, group: group).map { line in
            PlotPoint(id: line.id, date: line.date, value: line.values[kind.key] ?? 0)
        }
    }

    private var lines: [StatLine] {
        model.lines(for: athleteID, group: group)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Date is the horizontal axis. \(kind.label) is the vertical axis.")
                .font(.caption)
                .foregroundStyle(.secondary)
            if points.isEmpty {
                Text("No \(group.displayName.lowercased()) stats yet. A coach adds them from the event’s stat sheet.")
                    .foregroundStyle(.secondary)
            } else {
                chart
                    .frame(height: 240)
                if points.count < 2 {
                    Text("One event is a point. After the next event, the points connect into a line.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if group == .golf && kind.key == "score" {
                    Text("A lower score means fewer strokes.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if group == .bowling && kind.key == "score" {
                    Text("A bowling score is out of 300.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            if !lines.isEmpty {
                Text("Stat sheet")
                    .font(.headline)
                    .padding(.top, 4)
                ForEach(lines) { line in
                    if model.canEditStats {
                        Button { editingLine = line } label: {
                            sheetRow(line, editable: true)
                        }
                        .buttonStyle(.plain)
                    } else {
                        sheetRow(line, editable: false)
                    }
                }
            }
        }
        .sheet(item: $editingLine) { line in
            StatLineEditSheet(lineID: line.id)
        }
    }

    private func sheetRow(_ line: StatLine, editable: Bool) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text(model.eventTitle(line.eventID)).font(.subheadline.bold())
                Text(line.date.formatted(date: .abbreviated, time: .omitted))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                ForEach(group.kinds) { item in
                    HStack {
                        Text(item.label)
                        Spacer()
                        Text("\(line.values[item.key] ?? 0)")
                            .monospacedDigit()
                    }
                    .font(.subheadline)
                }
                if editable {
                    Text("Tap to change the date or numbers")
                        .font(.caption)
                        .foregroundStyle(.blue)
                }
            }
            if editable {
                Image(systemName: "pencil.circle.fill")
                    .foregroundStyle(.blue)
                    .padding(.top, 2)
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }

    private var chart: some View {
        let peak = max(points.map(\.value).max() ?? 0, 1)
        let top = niceCeiling(max(peak, kind.min))
        let dates = points.map(\.date)
        let start = dates.min() ?? Date()
        let end = dates.max() ?? Date()
        let span = max(end.timeIntervalSince(start), 86_400)
        let pad = span * 0.12
        return Chart(points) { point in
            LineMark(
                x: .value("Date", point.date),
                y: .value(kind.label, point.value)
            )
            .foregroundStyle(.blue)
            .interpolationMethod(.linear)
            PointMark(
                x: .value("Date", point.date),
                y: .value(kind.label, point.value)
            )
            .foregroundStyle(.blue)
        }
        .chartXScale(domain: start.addingTimeInterval(-pad)...end.addingTimeInterval(pad))
        .chartYScale(domain: 0...Double(top))
        .chartXAxisLabel("Date")
        .chartYAxisLabel(kind.label)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: min(points.count, 4))) { _ in
                AxisGridLine()
                AxisTick()
                AxisValueLabel(format: .dateTime.month(.abbreviated).day())
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading) { _ in
                AxisGridLine()
                AxisTick()
                AxisValueLabel()
            }
        }
    }

    private func niceCeiling(_ value: Int) -> Int {
        let steps = [1, 2, 5, 10, 15, 20, 25, 50, 100, 150, 200, 300]
        return steps.first { $0 >= value } ?? value
    }
}

struct BadgeRow: View {
    let streak: Int
    let hasStats: Bool

    var body: some View {
        HStack(spacing: 18) {
            if hasStats { Badge(icon: "chart.line.uptrend.xyaxis", name: "Growing") }
            if streak > 0 { Badge(icon: "flame.fill", name: "Streak") }
            Badge(icon: "star.fill", name: "Team player")
        }
    }
}

struct Badge: View {
    let icon: String
    let name: String

    var body: some View {
        VStack {
            Image(systemName: icon).font(.title2).foregroundStyle(.yellow)
            Text(name).font(.caption)
        }
        .frame(maxWidth: .infinity)
        .padding(8)
        .background(.yellow.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
    }
}

struct ThankYouLetter: View {
    @Environment(\.dismiss) private var dismiss
    let name: String

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 20) {
                Image(systemName: "heart.fill")
                    .font(.largeTitle)
                    .foregroundStyle(.pink)
                Text("Dear \(name),")
                    .font(.title2)
                    .italic()
                Text("Thank you for your help and commitment at practice. Your time, kindness, and encouragement make every athlete feel welcome and supported. We are so grateful to have you on our team!")
                    .font(.title3)
                    .italic()
                Spacer()
                Text("With gratitude,\nSpecial Olympics")
                    .italic()
            }
            .padding(28)
            .navigationTitle("A note for you")
            .toolbar {
                ToolbarItem(placement: .automatic) { Button("Done") { dismiss() } }
            }
        }
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView().environmentObject(AppModel())
    }
}
