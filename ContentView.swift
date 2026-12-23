import SwiftUI
import UIKit
import ImageIO

struct ContentView: View {
    @AppStorage("snowEnabled") private var snowEnabled = true
    @AppStorage("snowIntensity") private var intensity = 0.55
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var photo: UIImage?
    @State private var showSettings = false
    @State private var appeared = false
    @State private var restored = false

    var body: some View {
        ZStack {
            GeometryReader { proxy in
                ZStack {
                    LinearGradient(colors: [
                        Color(red: 0.10, green: 0.17, blue: 0.27),
                        Color(red: 0.035, green: 0.05, blue: 0.10),
                        Color(red: 0.02, green: 0.025, blue: 0.055)
                    ], startPoint: .topLeading, endPoint: .bottomTrailing)
                    RadialGradient(colors: [.indigo.opacity(0.26), .clear],
                                   center: .bottomTrailing, startRadius: 0,
                                   endRadius: proxy.size.height * 0.8)
                    if let photo {
                        Image(uiImage: photo)
                            .resizable()
                            .scaledToFill()
                            .frame(width: proxy.size.width, height: proxy.size.height)
                            .clipped()
                            .overlay(.black.opacity(0.12))
                            .id(ObjectIdentifier(photo))
                            .transition(.opacity)
                    }
                    if snowEnabled {
                        SnowView(intensity: intensity)
                            .transition(.opacity)
                    }
                }
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)
            .allowsHitTesting(false)
            .animation(.easeInOut(duration: 0.35), value: snowEnabled)

            ClockCard()
                .padding(.horizontal, 20)
                .scaleEffect(appeared || reduceMotion ? 1 : 0.85)
                .opacity(appeared ? 1 : 0)
        }
        .overlay(alignment: .bottomTrailing) {
            Button {
                impact()
                withAnimation(.spring(duration: 0.4)) { showSettings = true }
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 19, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(.black.opacity(0.24), in: Circle())
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay(Circle().stroke(.white.opacity(0.16)))
            }
            .buttonStyle(SpringPress())
            .accessibilityLabel("Настройки")
            .disabled(!restored)
            .padding(20)
        }
        .statusBarHidden(true)
        .sheet(isPresented: $showSettings) {
            SettingsSheet(photo: $photo, snowEnabled: $snowEnabled, intensity: $intensity)
                .presentationDetents([.height(335), .large])
                .presentationDragIndicator(.visible)
                .presentationBackground(.thinMaterial)
        }
        .onAppear {
            withAnimation(.spring(duration: 0.65, bounce: 0.23)) { appeared = true }
        }
        .task {
            guard !restored else { return }
            let saved = await WallpaperStore.shared.restore()
            withAnimation(.easeInOut(duration: 0.3)) { photo = saved }
            restored = true
        }
    }
}

private struct ClockCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var glowing = false
    private let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)

    var body: some View {
        TimelineView(.periodic(from: Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970)), by: 1)) { tick in
            let time = Calendar.autoupdatingCurrent.dateComponents(
                [.hour, .minute, .second], from: tick.date
            )
            Text(verbatim: String(format: "%02d:%02d:%02d",
                                  time.hour ?? 0, time.minute ?? 0, time.second ?? 0))
                .font(.system(size: 55, weight: .medium, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.25), radius: 3, y: 2)
        }
        .padding(.horizontal, 26)
        .padding(.vertical, 21)
        .background(.black.opacity(0.25), in: shape)
        .background(.ultraThinMaterial, in: shape)
        .overlay(shape.stroke(.linearGradient(colors: [.white.opacity(0.48), .white.opacity(0.09)],
                                               startPoint: .topLeading, endPoint: .bottomTrailing)))
        .shadow(color: .cyan.opacity(glowing ? 0.24 : 0.08), radius: glowing ? 28 : 13)
        .onChange(of: reduceMotion, initial: true) { _, reduced in
            withAnimation(reduced ? nil : .easeInOut(duration: 3).repeatForever(autoreverses: true)) {
                glowing = !reduced
            }
        }
    }
}

actor WallpaperStore {
    static let shared = WallpaperStore()
    private let url = URL.applicationSupportDirectory.appending(path: "wallpaper.jpg")

    func restore() -> UIImage? {
        UIImage(contentsOfFile: url.path)
    }

    func save(_ data: Data) throws -> UIImage {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 2880,
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let bitmap = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { throw CocoaError(.fileReadCorruptFile) }
        let image = UIImage(cgImage: bitmap)
        guard let jpeg = image.jpegData(compressionQuality: 0.91) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try jpeg.write(to: url, options: .atomic)
        return image
    }

    func reset() throws {
        do { try FileManager.default.removeItem(at: url) }
        catch let error as CocoaError where error.code == .fileNoSuchFile { return }
    }
}
