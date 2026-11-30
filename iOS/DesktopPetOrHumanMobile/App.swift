import SwiftUI
import UIKit

@main
struct DesktopPetOrHumanMobileApp: App {
    @StateObject private var store = PetStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(.light)
        }
    }
}

struct Companion: Identifiable {
    let id: String
    let name: String

    static let all: [Companion] = [
        .init(id: "gpt_daughter", name: "GPT 娘"),
        .init(id: "claude_daughter", name: "Claude 娘"),
        .init(id: "whale_daughter", name: "鯨魚娘"),
        .init(id: "gugugaga", name: "咕咕嘎嘎"),
        .init(id: "fengxiong", name: "鋒兄"),
        .init(id: "tuge", name: "塗哥"),
        .init(id: "miaobubu", name: "喵布布"),
        .init(id: "miaobaibai", name: "喵白白"),
        .init(id: "yamei", name: "牙妹"),
        .init(id: "yumei", name: "魚妹")
    ]
}

enum PetMood {
    case idle, happy, sleep
}

enum CompanionArt {
    private static let cache = NSCache<NSString, UIImage>()

    static func image(named name: String) -> UIImage? {
        let key = name as NSString
        if let cached = cache.object(forKey: key) { return cached }
        let url = Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "Characters")
            ?? Bundle.main.url(forResource: name, withExtension: "png")
        let image = url.flatMap { UIImage(contentsOfFile: $0.path) } ?? UIImage(named: name)
        if let image {
            cache.setObject(image, forKey: key)
        }
        return image
    }

    static func image(id: String, mood: PetMood) -> UIImage? {
        let moodName: String
        switch mood {
        case .idle: moodName = "idle"
        case .happy: moodName = "happy"
        case .sleep: moodName = "sleep"
        }
        return image(named: "\(id)_\(moodName)") ?? image(named: "\(id)_idle")
    }

    static func roster(id: String) -> UIImage? {
        image(id: id, mood: .idle)
    }
}

@MainActor
final class PetStore: ObservableObject {
    static let sizeCount = 5
    static let defaultSizeLevel = 2
    static let sizePoints: [CGFloat] = [132, 168, 210, 260, 324]

    @Published var running = false
    @Published var characterIndex = min(Companion.all.count - 1, max(0, UserDefaults.standard.integer(forKey: "companionIndex")))
    @Published var sizeLevel = PetStore.defaultSizeLevel
    @Published var menuVisible = false
    @Published var pickerVisible = false
    @Published var hidden = false
    @Published var bubble = ""
    @Published var bubbleUntil = Date.distantPast
    @Published var cheerUntil = Date.distantPast
    @Published var napUntil = Date.distantPast
    @Published var petOffset = CGSize.zero
    @Published var happiness = 76
    @Published var energy = 66
    @Published var fullness = 63
    @Published var closing = false

    private var idleTimer: Timer?
    private var farewellWork: DispatchWorkItem?
    private var pinchStartLevel = PetStore.defaultSizeLevel

    var companion: Companion { Companion.all[characterIndex] }
    var petSize: CGFloat { PetStore.sizePoints[sizeLevel] }

    func start() {
        closing = false
        hidden = false
        running = true
        menuVisible = false
        pickerVisible = false
        say(CharacterTalk.greeting(characterIndex), duration: 3.2)
        restartIdleTimer()
    }

    func stop() {
        idleTimer?.invalidate()
        idleTimer = nil
        farewellWork?.cancel()
        running = false
        closing = false
        menuVisible = false
        pickerVisible = false
        hidden = false
    }

    func greet() {
        guard allowPetAction else { return }
        updateStats(happiness: 3, energy: -1, fullness: -1)
        say(CharacterTalk.idle(characterIndex), duration: 2.4)
    }

    func cheer() {
        guard allowPetAction else { return }
        napUntil = .distantPast
        cheerUntil = Date().addingTimeInterval(3)
        updateStats(happiness: 12, energy: -4, fullness: -2)
        say(CharacterTalk.cheer(characterIndex), duration: 2.4)
    }

    func feed() {
        guard !closing && !hidden else { return }
        updateStats(happiness: 7, energy: -1, fullness: 24)
        say(CharacterTalk.feed(characterIndex), duration: 2.4)
        hidePanels()
    }

    func nap() {
        cheerUntil = .distantPast
        napUntil = Date().addingTimeInterval(3)
        say(CharacterTalk.sleep(characterIndex), duration: 2.4)
        hidePanels()
    }

    func toggleHidden() {
        hidden.toggle()
        say(hidden ? "先躲起來" : "我回來了")
        hidePanels()
    }

    func selectCharacter(_ index: Int) {
        characterIndex = index
        UserDefaults.standard.set(index, forKey: "companionIndex")
        happiness = 82
        energy = max(energy, 48)
        say(CharacterTalk.greeting(characterIndex), duration: 3.2)
        hidePanels()
    }

    func showMenu() {
        guard !closing else { return }
        pickerVisible = false
        menuVisible = true
        say("選單")
    }

    func showPicker() {
        menuVisible = false
        pickerVisible = true
    }

    func hidePanels() {
        menuVisible = false
        pickerVisible = false
    }

    func beginPinch() {
        pinchStartLevel = sizeLevel
        hidePanels()
    }

    func applyPinch(_ scale: CGFloat) {
        let delta = Int((log(max(scale, 0.01)) / log(1.23)).rounded())
        let next = min(PetStore.sizeCount - 1, max(0, pinchStartLevel + delta))
        applySizeLevel(next)
    }

    func dragBy(_ translation: CGSize) {
        hidePanels()
        petOffset.width += translation.width
        petOffset.height += translation.height
        updateStats(happiness: 1, energy: -1, fullness: -1)
    }

    func beginFarewell() {
        guard !closing else { return }
        closing = true
        hidePanels()
        say(CharacterTalk.farewell(characterIndex), duration: 2.4)
        let work = DispatchWorkItem { [weak self] in
            self?.stop()
        }
        farewellWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8, execute: work)
    }

    func currentImage(at now: Date) -> UIImage? {
        let mood: PetMood
        if now < cheerUntil {
            mood = .happy
        } else if now < napUntil || energy < 34 {
            mood = .sleep
        } else if happiness > 78 {
            mood = .happy
        } else {
            mood = .idle
        }
        return CompanionArt.image(id: companion.id, mood: mood)
    }

    func cheerHop(at now: Date) -> CGFloat {
        guard now < cheerUntil else { return 0 }
        let elapsed = 3 - cheerUntil.timeIntervalSince(now)
        if elapsed >= 1.2 { return 0 }
        return abs(sin(elapsed * .pi * 3.5)) * 16 * max(0, 1 - elapsed / 1.2)
    }

    private var allowPetAction: Bool {
        !closing && !menuVisible && !pickerVisible && !hidden
    }

    private func applySizeLevel(_ level: Int) {
        guard level != sizeLevel else { return }
        sizeLevel = level
        say("大小 \(sizeLevel + 1)/\(PetStore.sizeCount)")
    }

    private func maybeIdleTalk() {
        guard allowPetAction, Date() >= bubbleUntil else { return }
        say(CharacterTalk.idle(characterIndex), duration: 2.4)
    }

    private func say(_ text: String, duration: TimeInterval = 1.8) {
        bubble = text
        bubbleUntil = Date().addingTimeInterval(duration)
    }

    private func updateStats(happiness h: Int, energy e: Int, fullness f: Int) {
        happiness = min(100, max(0, happiness + h))
        energy = min(100, max(0, energy + e))
        fullness = min(100, max(0, fullness + f))
    }

    private func restartIdleTimer() {
        idleTimer?.invalidate()
        idleTimer = Timer.scheduledTimer(withTimeInterval: 8.5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.maybeIdleTalk()
            }
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var store: PetStore

    var body: some View {
        if store.running {
            DesktopView()
        } else {
            LauncherView()
        }
    }
}

private enum Garden {
    static let paper = Color(red: 0.976, green: 0.969, blue: 0.937)
    static let surface = Color(red: 1, green: 0.992, blue: 0.965)
    static let forest = Color(red: 0.141, green: 0.302, blue: 0.243)
    static let ink = Color(red: 0.129, green: 0.231, blue: 0.188)
    static let muted = Color(red: 0.345, green: 0.404, blue: 0.349)
    static let line = Color(red: 0.843, green: 0.855, blue: 0.808)
    static let mint = Color(red: 0.863, green: 0.910, blue: 0.824)
    static let portraits = [
        Color(red: 0.91, green: 0.89, blue: 0.94), Color(red: 0.96, green: 0.89, blue: 0.81),
        Color(red: 0.86, green: 0.91, blue: 0.93), Color(red: 0.89, green: 0.91, blue: 0.81)
    ]
}

private struct GreenhouseScene: View {
    var body: some View {
        GeometryReader { geo in
            if let scene = CompanionArt.image(named: "greenhouse_scene") {
                Image(uiImage: scene).resizable().scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height).clipped()
            }
        }
        .background(Garden.mint)
        .accessibilityHidden(true)
    }
}

private struct PortraitTile: View {
    let index: Int
    let selected: Bool
    let action: () -> Void

    var body: some View {
        let companion = Companion.all[index]
        Button(action: action) {
            VStack(spacing: 5) {
                GeometryReader { geo in
                    ZStack(alignment: .bottomTrailing) {
                        Garden.portraits[index % Garden.portraits.count]
                        if let image = CompanionArt.roster(id: companion.id) {
                            Image(uiImage: image).resizable().scaledToFit()
                                .frame(width: geo.size.width * 2, height: geo.size.width * 2)
                                .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
                        }
                        if selected {
                            Image(systemName: "checkmark.circle.fill")
                                .symbolRenderingMode(.palette).foregroundStyle(Garden.surface, Garden.forest)
                                .padding(3)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 11))
                }
                .frame(height: 65)
                Text(companion.name).font(.footnote.weight(.semibold))
                    .foregroundStyle(Garden.ink)
            }
            .padding(5)
            .background(selected ? Garden.mint : Garden.surface, in: RoundedRectangle(cornerRadius: 15))
            .overlay { RoundedRectangle(cornerRadius: 15).strokeBorder(selected ? Garden.forest : Garden.line) }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(companion.name)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct CareStats: View {
    @EnvironmentObject private var store: PetStore

    var body: some View {
        HStack(spacing: 14) {
            meter("心情", value: store.happiness)
            meter("體力", value: store.energy)
            meter("飽足", value: store.fullness)
        }
        .padding(16)
        .background(Garden.surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Garden.line) }
    }

    private func meter(_ title: String, value: Int) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title).font(.footnote).foregroundStyle(Garden.muted)
            Text("\(value)").font(.headline.monospacedDigit()).foregroundStyle(Garden.ink)
            ProgressView(value: Double(value), total: 100).tint(Garden.forest)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct LauncherView: View {
    @EnvironmentObject private var store: PetStore
    @State private var guideVisible = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 11) {
                    Image(systemName: "leaf.fill").font(.title3)
                        .frame(width: 43, height: 43)
                        .foregroundStyle(Garden.surface)
                        .background(Garden.forest, in: RoundedRectangle(cornerRadius: 13))
                    Text("桌寵溫室").font(.title.bold())
                    Spacer()
                    Button { guideVisible = true } label: {
                        Image(systemName: "book").frame(width: 46, height: 46)
                            .background(Garden.surface, in: Circle())
                            .overlay { Circle().strokeBorder(Garden.line) }
                    }
                    .accessibilityLabel("互動指南")
                }
                .padding(.bottom, 18)
                VStack(spacing: 0) {
                    ZStack(alignment: .topLeading) {
                        GreenhouseScene()
                        if let image = CompanionArt.roster(id: store.companion.id) {
                            Image(uiImage: image).resizable().scaledToFit()
                                .padding(.top, 14).padding(.bottom, 9)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                        Label("待機中", systemImage: "circle")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .background(Garden.surface, in: Capsule()).padding(12)
                    }
                    .frame(height: 228)
                    ViewThatFits(in: .horizontal) {
                        HStack { identity; Spacer(minLength: 12); startButton }
                        VStack(alignment: .leading, spacing: 10) { identity; startButton }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Garden.forest)
                }
                .clipShape(RoundedRectangle(cornerRadius: 22))
                HStack {
                    Text("夥伴圖鑑").font(.title2.bold())
                    Spacer()
                    Text(String(format: "%02d / %02d", store.characterIndex + 1, Companion.all.count))
                        .font(.footnote.monospaced()).foregroundStyle(Garden.muted)
                }
                .padding(.top, 24).padding(.bottom, 10)
                ScrollViewReader { reader in
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: 7) {
                            ForEach(Companion.all.indices, id: \.self) { index in
                                PortraitTile(index: index, selected: index == store.characterIndex) {
                                    store.selectCharacter(index)
                                }
                                .frame(width: 84).id(index)
                            }
                        }
                    }
                    .onAppear { reader.scrollTo(store.characterIndex, anchor: .center) }
                }
                Text("夥伴狀態").font(.title2.bold()).padding(.top, 24).padding(.bottom, 10)
                CareStats()
            }
            .padding(20).frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .background(Garden.paper.ignoresSafeArea())
        .foregroundStyle(Garden.ink)
        .tint(Garden.forest)
        .alert("互動指南", isPresented: $guideVisible) {
            Button("知道了") { }
        } message: {
            Text("夥伴會住在這個 App 的溫室裡。輕點聊天、連點兩下玩耍、拖曳移動、雙指調整大小。長按夥伴可以換角色、餵食或休息。")
        }
    }

    private var identity: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("目前夥伴").font(.caption).foregroundStyle(Garden.mint)
            Text(store.companion.name).font(.title.bold()).foregroundStyle(Garden.surface)
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    private var startButton: some View {
        Button { store.start() } label: {
            Text("啟動桌寵").font(.headline).foregroundStyle(Garden.forest)
                .padding(.horizontal, 16).frame(minHeight: 48)
                .background(Garden.mint, in: RoundedRectangle(cornerRadius: 15))
        }
        .buttonStyle(.plain)
    }
}

struct DesktopView: View {
    @EnvironmentObject private var store: PetStore

    var body: some View {
        GeometryReader { geo in
            ZStack {
                GreenhouseScene().ignoresSafeArea()
                VStack(alignment: .leading) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(Date.now, format: .dateTime.weekday(.wide).month().day())
                                .font(.caption.weight(.medium))
                            Text(Date.now, style: .time).font(.title.bold().monospacedDigit())
                        }
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .background(Garden.surface.opacity(0.94), in: RoundedRectangle(cornerRadius: 18))
                        Spacer()
                        Button { store.showMenu() } label: {
                            Image(systemName: "ellipsis").font(.headline)
                                .frame(width: 48, height: 48).background(Garden.surface, in: Circle())
                        }
                        .accessibilityLabel("夥伴選單")
                    }
                    Spacer()
                    if store.hidden {
                        Button("顯示桌寵") { store.toggleHidden() }
                            .font(.headline).padding(.horizontal, 18).frame(minHeight: 48)
                            .foregroundStyle(Garden.surface).background(Garden.forest, in: Capsule())
                    }
                }
                .padding(16)
                if !store.hidden {
                    TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
                        petLayer(in: geo.size, now: timeline.date)
                    }
                }
            }
        }
        .foregroundStyle(Garden.ink).tint(Garden.forest)
        .sheet(isPresented: Binding(get: { store.menuVisible || store.pickerVisible },
                                    set: { if !$0 { store.hidePanels() } })) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text(store.pickerVisible ? "夥伴圖鑑" : store.companion.name).font(.title2.bold())
                        Spacer()
                        Button(store.pickerVisible ? "返回" : "完成") {
                            if store.pickerVisible { store.showMenu() } else { store.hidePanels() }
                        }
                        .frame(minHeight: 44)
                    }
                    if store.pickerVisible { PickerPanel() } else { MenuPanel() }
                }
                .padding(20).frame(maxWidth: 600).frame(maxWidth: .infinity)
            }
            .background(Garden.paper).foregroundStyle(Garden.ink).tint(Garden.forest)
            .presentationDragIndicator(.visible)
            .presentationDetents([.medium, .large])
        }
    }

    @ViewBuilder
    private func petLayer(in size: CGSize, now: Date) -> some View {
        let pet = store.petSize
        let hop = store.cheerHop(at: now)
        let defaultX = size.width - pet / 2 - 22
        let defaultY = size.height - pet / 2 - 96
        let x = min(size.width - pet / 2 - 8, max(pet / 2 + 8, defaultX + store.petOffset.width))
        let y = min(size.height - pet / 2 - 8, max(pet / 2 + 88, defaultY + store.petOffset.height - hop))
        let showBubble = now < store.bubbleUntil && !store.bubble.isEmpty && !store.pickerVisible

        ZStack {
            if showBubble {
                SpeechBubble(text: store.bubble)
                    .offset(y: -(pet * 0.42 + 28))
            }
            PetSprite(image: store.currentImage(at: now), size: pet, now: now)
            PetGestureSurface(
                onTap: { store.greet() },
                onDoubleTap: { store.cheer() },
                onLongPress: { store.showMenu() },
                onDrag: { store.dragBy($0) },
                onPinchBegan: { store.beginPinch() },
                onPinch: { store.applyPinch($0) }
            )
            .frame(width: pet, height: pet)
        }
        .frame(width: pet, height: pet)
        .position(x: x, y: y)
    }
}

struct PetSprite: View {
    let image: UIImage?
    let size: CGFloat
    let now: Date

    var body: some View {
        let breathe = 1 + sin(now.timeIntervalSinceReferenceDate * 2.2) * 0.018
        let tilt = sin(now.timeIntervalSinceReferenceDate * 1.3) * 2.3
        ZStack {
            Ellipse()
                .fill(Color.black.opacity(0.22))
                .frame(width: size * 0.64, height: size * 0.12)
                .offset(y: size * 0.38)
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: size, height: size)
            } else {
                Circle()
                    .fill(Color(red: 0.11, green: 0.12, blue: 0.14))
                    .frame(width: size * 0.7, height: size * 0.7)
            }
        }
        .scaleEffect(x: breathe, y: 1 / breathe)
        .rotationEffect(.degrees(tilt))
    }
}

struct SpeechBubble: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 14))
            .foregroundStyle(Garden.ink)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(minWidth: 74, maxWidth: 188)
            .background(Garden.surface, in: RoundedRectangle(cornerRadius: 17))
    }
}

struct MenuPanel: View {
    @EnvironmentObject private var store: PetStore

    var body: some View {
        VStack(spacing: 0) {
            menuRow("更換夥伴", icon: "person.2", action: store.showPicker)
            Divider()
            menuRow("餵食", icon: "carrot", action: store.feed).disabled(store.hidden)
            Divider()
            menuRow("睡一下", icon: "moon", action: store.nap).disabled(store.hidden)
            Divider()
            menuRow(store.hidden ? "顯示桌寵" : "先躲起來", icon: "eye", action: store.toggleHidden)
            Divider()
            menuRow("結束陪伴", icon: "power", action: store.beginFarewell)
        }
        .padding(.horizontal, 15)
        .background(Garden.surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Garden.line) }
    }

    private func menuRow(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon).frame(width: 24).foregroundStyle(Garden.forest)
                Text(title)
                Spacer()
            }
            .frame(minHeight: 48).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct PickerPanel: View {
    @EnvironmentObject private var store: PetStore

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 82, maximum: 120))], spacing: 8) {
            ForEach(Companion.all.indices, id: \.self) { index in
                PortraitTile(index: index, selected: index == store.characterIndex) {
                    store.selectCharacter(index)
                }
            }
        }
    }
}

struct PetGestureSurface: UIViewRepresentable {
    var onTap: () -> Void
    var onDoubleTap: () -> Void
    var onLongPress: () -> Void
    var onDrag: (CGSize) -> Void
    var onPinchBegan: () -> Void
    var onPinch: (CGFloat) -> Void

    func makeUIView(context: Context) -> GestureView {
        let view = GestureView()
        view.coordinator = context.coordinator
        return view
    }

    func updateUIView(_ uiView: GestureView, context: Context) {
        context.coordinator.onTap = onTap
        context.coordinator.onDoubleTap = onDoubleTap
        context.coordinator.onLongPress = onLongPress
        context.coordinator.onDrag = onDrag
        context.coordinator.onPinchBegan = onPinchBegan
        context.coordinator.onPinch = onPinch
        uiView.coordinator = context.coordinator
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    final class Coordinator {
        var onTap: () -> Void = {}
        var onDoubleTap: () -> Void = {}
        var onLongPress: () -> Void = {}
        var onDrag: (CGSize) -> Void = { _ in }
        var onPinchBegan: () -> Void = {}
        var onPinch: (CGFloat) -> Void = { _ in }
        var lastPan: CGPoint = .zero
        var pinching = false
    }

    final class GestureView: UIView, UIGestureRecognizerDelegate {
        weak var coordinator: Coordinator?
        private var didAddRecognizers = false

        override init(frame: CGRect) {
            super.init(frame: frame)
            backgroundColor = .clear
            isMultipleTouchEnabled = true
        }

        required init?(coder: NSCoder) { nil }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil, !didAddRecognizers else { return }
            didAddRecognizers = true
            let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap))
            doubleTap.numberOfTapsRequired = 2
            let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap))
            tap.require(toFail: doubleTap)
            let longPress = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress))
            longPress.minimumPressDuration = 0.5
            let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan))
            pan.maximumNumberOfTouches = 1
            let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch))
            [doubleTap, tap, longPress, pan, pinch].forEach { recognizer in
                recognizer.delegate = self
                addGestureRecognizer(recognizer)
            }
        }

        @objc private func handleTap() { coordinator?.onTap() }
        @objc private func handleDoubleTap() { coordinator?.onDoubleTap() }
        @objc private func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
            if gesture.state == .began { coordinator?.onLongPress() }
        }
        @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
            guard coordinator?.pinching != true else { return }
            let point = gesture.translation(in: self)
            if gesture.state == .began {
                coordinator?.lastPan = .zero
            }
            let last = coordinator?.lastPan ?? .zero
            coordinator?.onDrag(CGSize(width: point.x - last.x, height: point.y - last.y))
            coordinator?.lastPan = point
        }
        @objc private func handlePinch(_ gesture: UIPinchGestureRecognizer) {
            if gesture.state == .began {
                coordinator?.pinching = true
                coordinator?.onPinchBegan()
            }
            if gesture.state == .changed || gesture.state == .ended {
                coordinator?.onPinch(gesture.scale)
            }
            if gesture.state == .ended || gesture.state == .cancelled {
                coordinator?.pinching = false
            }
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            false
        }
    }
}
