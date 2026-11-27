import FamilyControls
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var blocker: AppBlocker
    @Environment(\.dismiss) private var dismiss
    @State private var showPicker = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Masquer les Reels", isOn: $model.settings.hideReels)
                    Toggle("Masquer Explorer", isOn: $model.settings.hideExplore)
                    Toggle("Masquer le fil d'accueil", isOn: $model.settings.hideHomeFeed)
                } header: {
                    Text("Instagram")
                } footer: {
                    Text("Les messages restent accessibles. Un reel envoyé par un ami s'ouvre seul, sans pouvoir swiper vers le suivant.")
                }

                Section {
                    Toggle("Masquer les Shorts", isOn: $model.settings.hideShorts)
                    Toggle("Lecture en arrière-plan", isOn: $model.settings.backgroundPlay)
                } header: {
                    Text("YouTube")
                } footer: {
                    Text("Un lien Short s'ouvre dans le lecteur classique. En arrière-plan, le son continue quand tu quittes l'app ou verrouilles l'écran ; une vidéo en plein écran passe en image dans l'image.")
                }

                Section {
                    Toggle("Bloquer les pubs", isOn: $model.settings.blockAds)
                } footer: {
                    Text("Pubs YouTube (vidéos et bannières), posts sponsorisés Instagram et traceurs publicitaires.")
                }

                Section {
                    if blocker.isAuthorized {
                        Button {
                            showPicker = true
                        } label: {
                            LabeledContent("Apps à bloquer", value: "\(blocker.selectedAppCount)")
                        }
                        Toggle("Bloquer les apps natives", isOn: $blocker.isEnabled)
                            .disabled(blocker.selectedAppCount == 0)
                    } else {
                        Button("Autoriser Screen Time") {
                            Task { await blocker.requestAuthorization() }
                        }
                    }
                    if let message = blocker.errorMessage {
                        Text(message)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                } header: {
                    Text("Blocage des apps officielles")
                } footer: {
                    Text("Choisis uniquement les apps Instagram et YouTube (pas de catégories ni de sites web), sinon Doomed se bloquerait lui-même. Les notifications des apps bloquées continuent d'arriver.")
                }

                Section {
                } footer: {
                    Text("Touche la bulle flottante pour changer de site. Fais-la glisser pour la déplacer. Retour : balaie depuis le bord gauche. Recharger : tire la page vers le bas.")
                }
            }
            .navigationTitle("Réglages")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("OK") { dismiss() }
                }
            }
            .familyActivityPicker(isPresented: $showPicker, selection: $blocker.selection)
            .onAppear { blocker.refreshAuthorization() }
        }
    }
}
