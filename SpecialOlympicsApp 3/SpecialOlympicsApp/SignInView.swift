import SwiftUI

private enum SignupRole: String, CaseIterable, Identifiable {
    case athlete = "Athlete"
    case volunteer = "Volunteer"
    case headCoach = "Head Coach (approval required)"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .athlete: "figure.run"
        case .volunteer: "heart.fill"
        case .headCoach: "person.badge.key.fill"
        }
    }

    var memberRole: MemberRole {
        switch self {
        case .athlete: .athlete
        case .volunteer, .headCoach: .volunteer
        }
    }
}

struct SignInView: View {
    enum Mode { case signIn, signUp, verify, resetRequest, resetConfirm, profileSetup }

    @EnvironmentObject private var authentication: Authentication
    @EnvironmentObject private var model: AppModel
    @State private var mode: Mode = .signIn
    @State private var email = ""
    @State private var password = ""
    @State private var newPassword = ""
    @State private var verificationCode = ""
    @State private var selectedRole: SignupRole = .athlete
    @State private var name = ""
    @State private var age = ""
    @State private var phone = ""
    @State private var organization = ""
    @State private var errorMessage: String?

    init(profileSetup: Bool = false) {
        _mode = State(initialValue: profileSetup ? .profileSetup : .signIn)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    AppCard(featured: true) {
                        VStack(alignment: .leading, spacing: 12) {
                            Label("Special Olympics", systemImage: "figure.run")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.87))
                            Text(title)
                                .font(.largeTitle.bold())
                                .accessibilityAddTraits(.isHeader)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(subtitle)
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.87))
                                .fixedSize(horizontal: false, vertical: true)
                            if mode == .signUp || mode == .profileSetup {
                                Text("* Required field").font(.footnote).foregroundStyle(.white.opacity(0.87))
                            }
                        }
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                }
                if mode == .signIn || mode == .signUp || mode == .resetRequest {
                    Section {
                        TextField(mode == .signUp ? "Email *" : "Email", text: $email)
                            .textContentType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .keyboardType(.emailAddress)
                            .autocorrectionDisabled()
                        if mode != .resetRequest {
                            SecureField(mode == .signUp ? "Password *" : "Password", text: $password)
                            .textContentType(mode == .signIn ? .password : .newPassword)
                            if mode == .signUp {
                                Label("At least 8 characters required", systemImage: password.count >= 8 ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(password.count >= 8 ? .green : .secondary)
                                    .font(.footnote)
                                Text("For a stronger password, use a unique passphrase with 12 or more characters. Avoid names and common passwords.")
                                    .font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                if mode == .signUp || mode == .profileSetup {
                    Section("How will you use Special Olympics?") {
                        Picker("Role *", selection: $selectedRole) {
                            ForEach(SignupRole.allCases) { role in
                                Label(role.rawValue, systemImage: role.icon).tag(role)
                            }
                        }
                        .pickerStyle(.navigationLink)
                        if selectedRole == .headCoach {
                            Text("Head Coach controls are enabled only after a current Head Coach approves the account.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Section("Your profile") {
                        TextField("Full name *", text: $name)
                            .textContentType(.name)
                        TextField("Phone number *", text: phoneBinding)
                            .textContentType(.telephoneNumber)
                            .keyboardType(.phonePad)
                        TextField("Age *", text: ageBinding)
                            .keyboardType(.numberPad)
                        if selectedRole == .volunteer || selectedRole == .headCoach {
                            TextField("Company or school (optional)", text: $organization)
                        }
                    }
                }
                if mode == .verify || mode == .resetConfirm {
                    Section {
                        TextField("Verification code", text: $verificationCode)
                            .textContentType(.oneTimeCode)
                        if mode == .resetConfirm {
                            SecureField("New password", text: $newPassword)
                                .textContentType(.newPassword)
                        }
                    }
                }
                if let errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.circle.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppPalette.accent)
                    }
                }
                Section {
                    if mode == .signUp && !canContinue {
                        Text("Complete all required fields to receive a verification code.")
                            .font(.footnote).foregroundStyle(.secondary)
                        if !email.contains("@") { Text("Enter your email address.").font(.caption).foregroundStyle(.secondary) }
                        if password.count < 8 { Text("Enter a password with at least 8 characters.").font(.caption).foregroundStyle(.secondary) }
                        if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { Text("Enter your full name.").font(.caption).foregroundStyle(.secondary) }
                        if validAge == nil { Text("Enter a valid age.").font(.caption).foregroundStyle(.secondary) }
                        if phone.count != 10 { Text("Enter a 10-digit phone number, including area code.").font(.caption).foregroundStyle(.secondary) }
                    }
                    Button(mainButtonTitle, action: performMainAction)
                        .buttonStyle(AppPrimaryButtonStyle())
                        .disabled(authentication.isWorking || !canContinue)
                    if mode == .signIn {
                        Button("Create an account") { mode = .signUp; errorMessage = nil }
                        Button("Forgot password?") { mode = .resetRequest; errorMessage = nil }
                    } else if mode != .profileSetup {
                        Button("Back to sign in") { mode = .signIn; errorMessage = nil }
                    } else {
                        Button("Use a different Special Olympics account") {
                            Task { await authentication.signOut() }
                        }
                    }
                    if mode == .resetConfirm {
                        Button("Send a new reset code") { resendResetCode() }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppPalette.canvas)
            .navigationTitle("Account")
            .navigationBarTitleDisplayMode(.inline)
            .overlay {
                if authentication.isWorking {
                    ProgressView("Please wait")
                        .padding(18)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                }
            }
        }
    }

    private var mainButtonTitle: String {
        switch mode {
        case .signIn: "Sign in"
        case .signUp: "Send verification code"
        case .verify: "Verify account"
        case .resetRequest: "Send reset code"
        case .resetConfirm: "Reset password"
        case .profileSetup: "Save profile"
        }
    }

    private var title: String {
        switch mode {
        case .signIn: "Welcome back"
        case .signUp: "Create your account"
        case .verify: "Check your email"
        case .resetRequest: "Reset your password"
        case .resetConfirm: "Choose a new password"
        case .profileSetup: "Update your profile"
        }
    }

    private var subtitle: String {
        switch mode {
        case .signIn: "Sign in to Special Olympics to continue."
        case .signUp: "Choose your role and enter your phone number once. There is no second sign-in."
        case .verify: "Enter the verification code sent to \(email)."
        case .resetRequest: "We’ll email a code to reset your password."
        case .resetConfirm: "Enter the reset code sent to \(email)."
        case .profileSetup: "Your Special Olympics account is already verified. Update the role and phone number linked to this app."
        }
    }

    private var canContinue: Bool {
        switch mode {
        case .verify: !verificationCode.isEmpty
        case .resetConfirm: !verificationCode.isEmpty && newPassword.count >= 8
        case .signIn: email.contains("@") && password.count >= 8
        case .signUp:
            email.contains("@") && password.count >= 8 &&
            !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            validAge != nil && phone.count == 10
        case .profileSetup:
            !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            validAge != nil && phone.count == 10
        case .resetRequest: email.contains("@")
        }
    }

    private func performMainAction() {
        Task {
            do {
                errorMessage = nil
                switch mode {
                case .signIn: try await authentication.signIn(email: email, password: password)
                case .signUp:
                    try await authentication.startSignUp(email: email, password: password)
                    mode = .verify
                case .verify:
                    try await authentication.verifySignUp(email: email, code: verificationCode)
                    try await authentication.signIn(email: email, password: password)
                    try await saveProfile(for: email)
                case .resetRequest:
                    try await authentication.requestPasswordReset(email: email)
                    verificationCode = ""
                    newPassword = ""
                    mode = .resetConfirm
                case .resetConfirm:
                    try await authentication.confirmPasswordReset(email: email, code: verificationCode, newPassword: newPassword)
                    password = newPassword
                    try await authentication.signIn(email: email, password: newPassword)
                case .profileSetup:
                    guard let email = authentication.currentUser?.email else {
                        throw Authentication.AuthenticationError.server("Your Special Olympics session expired. Please sign in again.")
                    }
                    try await saveProfile(for: email)
                }
            } catch { errorMessage = error.localizedDescription }
        }
    }

    private var phoneBinding: Binding<String> {
        Binding(
            get: { formattedPhone(phone) },
            set: { phone = String($0.filter(\.isNumber).prefix(10)) }
        )
    }

    private func formattedPhone(_ digits: String) -> String {
        let digits = String(digits.filter(\.isNumber).prefix(10))
        guard !digits.isEmpty else { return "" }
        let first = String(digits.prefix(3))
        guard digits.count > 3 else { return first }
        let second = String(digits.dropFirst(3).prefix(3))
        guard digits.count > 6 else { return "\(first)-\(second)" }
        return "\(first)-\(second)-\(digits.dropFirst(6))"
    }

    private var ageBinding: Binding<String> {
        Binding(
            get: { age },
            set: { age = String($0.filter(\.isNumber).prefix(3)) }
        )
    }

    private var validAge: Int? {
        guard let value = Int(age), (1...120).contains(value) else { return nil }
        return value
    }

    private func saveProfile(for email: String) async throws {
        guard let years = validAge else {
            throw Authentication.AuthenticationError.server("Enter an age between 1 and 120.")
        }
        guard phone.count == 10 else {
            throw Authentication.AuthenticationError.server("Enter a 10-digit phone number.")
        }
        let profile = Authentication.OnboardingProfile(
            role: selectedRole.memberRole,
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            age: years,
            phone: phone,
            organization: organization.trimmingCharacters(in: .whitespacesAndNewlines),
            requestedHeadCoach: selectedRole == .headCoach
        )
        let remote = try await authentication.saveOnboardingProfile(profile, for: email)
        model.beginSharedSession(profile: remote)
    }

    private func resendResetCode() {
        Task {
            do {
                errorMessage = nil
                try await authentication.requestPasswordReset(email: email)
                verificationCode = ""
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
