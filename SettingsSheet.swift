import SwiftUI
import PhotosUI
import UIKit

@MainActor
func impact() {
    UIImpactFeedbackGenerator(style: .soft).impactOccurred()
}

struct SpringPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.93 : 1)
            .animation(.spring(duration: 0.28, bounce: 0.28), value: configuration.isPressed)
    }
}

struct SettingsSheet: View {
    @Binding var photo: UIImage?
    @Binding var snowEnabled: Bool
    @Binding var intensity: Double
    @Environment(\.dismiss) private var dismiss
    @State private var selection: PhotosPickerItem?
    @State private var busy = false
    @State private var failed = false

    var body: some View {
        ScrollView {
            VStack(spacing: 19) {
                HStack {
                    Text("Настройки").font(.title2.bold())
                    Spacer()
                    Button {
                        impact()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Закрыть")
                }
                HStack(spacing: 10) {
                    PhotosPicker(selection: $selection, matching: .images) {
                        Label(photo == nil ? "Выбрать фото" : "Сменить фото",
                              systemImage: "photo.on.rectangle")
                            .frame(maxWidth: .infinity, minHeight: 50)
                            .background(.white.opacity(0.11), in: RoundedRectangle(cornerRadius: 16))
                    }
                    .simultaneousGesture(TapGesture().onEnded { impact() })
                    if busy {
                        ProgressView().frame(width: 48)
                    } else if photo != nil {
                        Button {
                            update(nil)
                        } label: {
                            Image(systemName: "arrow.counterclockwise")
                                .frame(width: 50, height: 50)
                                .background(.white.opacity(0.11), in: RoundedRectangle(cornerRadius: 16))
                        }
                        .accessibilityLabel("Сбросить фон")
                    }
                }
                Divider()
                Toggle(isOn: $snowEnabled) {
                    Label("Снег", systemImage: "snowflake")
                }
                .onChange(of: snowEnabled) { _, _ in impact() }
                VStack(spacing: 4) {
                    HStack {
                        Text("Интенсивность")
                        Spacer()
                        Text(intensity, format: .percent.precision(.fractionLength(0)))
                            .monospacedDigit()
                    }
                    .foregroundStyle(.secondary)
                    .font(.subheadline)
                    Slider(value: $intensity, in: 0.05...1, step: 0.05,
                           onEditingChanged: { _ in impact() })
                        .accessibilityLabel("Интенсивность снега")
                }
                .disabled(!snowEnabled)
                .opacity(snowEnabled ? 1 : 0.4)
                .animation(.spring(duration: 0.3), value: snowEnabled)
            }
            .padding(22)
        }
        .scrollBounceBehavior(.basedOnSize)
        .buttonStyle(SpringPress())
        .tint(.cyan)
        .disabled(busy)
        .interactiveDismissDisabled(busy)
        .onChange(of: selection) { _, item in
            if let item { update(item) }
        }
        .alert("Не удалось изменить фон", isPresented: $failed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Проверьте доступность фото и свободное место на устройстве.")
        }
    }

    private func update(_ item: PhotosPickerItem?) {
        guard !busy else { return }
        busy = true
        impact()
        Task { @MainActor in
            defer {
                selection = nil
                busy = false
            }
            do {
                let next: UIImage?
                if let item {
                    guard let data = try await item.loadTransferable(type: Data.self) else {
                        throw CocoaError(.fileReadCorruptFile)
                    }
                    next = try await WallpaperStore.shared.save(data)
                } else {
                    try await WallpaperStore.shared.reset()
                    next = nil
                }
                withAnimation(.spring(duration: 0.55, bounce: 0.08)) { photo = next }
            } catch {
                failed = true
            }
        }
    }
}
