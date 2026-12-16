import AuthenticationServices
import FirebaseAuth
import SwiftUI

struct LoginView: View {
    @State private var nonce: String = ""
    @State private var error: String?
    @State private var isSigningIn = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 32) {
            CarnetArtwork(name: "carnet-24206109.jpg")
                .ignoresSafeArea(edges: .top)
            VStack(spacing: 12) {
                Text("Shuhari")
                    .font(Carnet.serif(62, relativeTo: .largeTitle))
                    .tracking(-2)
                    .foregroundStyle(Carnet.ink)
                Text("Ton carnet d’expérimentation.")
                    .font(.subheadline)
                    .foregroundStyle(Carnet.muted)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
            SignInWithAppleButton(.signIn) { request in
                let raw = AppleNonce.random()
                nonce = raw
                request.requestedScopes = [.fullName, .email]
                request.nonce = AppleNonce.sha256(raw)
            } onCompletion: { result in
                Task { await handle(result) }
            }
            .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
            .id(colorScheme)
            .frame(height: 50)
            .clipShape(.capsule)
            // The Apple button takes no custom label: dim it and lay the spinner
            // over it so the sign-in round-trip is never a silent wait.
            .overlay { if isSigningIn { ProgressView().tint(colorScheme == .dark ? .black : .white) } }
            .opacity(isSigningIn ? 0.6 : 1)
            .padding(.horizontal, 32)
            .disabled(isSigningIn)
            .accessibilityIdentifier("sign-in-apple")
            if let error {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .padding(.horizontal, 32)
            }
            Spacer().frame(height: 40)
        }
        .frame(maxWidth: .infinity)
        .background(Carnet.paper.ignoresSafeArea())
    }

    private func handle(_ result: Result<ASAuthorization, Error>) async {
        isSigningIn = true
        defer { isSigningIn = false }
        do {
            let auth = try result.get()
            guard
                let credential = auth.credential as? ASAuthorizationAppleIDCredential,
                let tokenData = credential.identityToken,
                let token = String(data: tokenData, encoding: .utf8)
            else {
                error = "Apple n'a pas renvoyé de jeton."
                return
            }
            let oauth = OAuthProvider.appleCredential(
                withIDToken: token,
                rawNonce: nonce,
                fullName: credential.fullName
            )
            _ = try await Auth.auth().signIn(with: oauth)
        } catch {
            self.error = (error as NSError).localizedDescription
        }
    }
}

#Preview {
    LoginView()
}
