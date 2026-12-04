import UIKit

/// Hand-drawn cat sprites (drawn with GPT image generation, shared with the app's
/// walking cat in mobile/src/moew/sprites). Bundled as the CatSprites folder.
///
/// Each pose is an eyeless body, a feathered head layer and its geometry (look.json).
/// They are drawn back together with the head scaled up from the neck and big empty
/// eyes on top, at the head and eye size chosen in the app. Mirrors look.js.
enum CatSprites {
    struct Look: Equatable {
        var head: CGFloat = 1.35
        var eyes: CGFloat = 1.3
    }
    static var look = Look() {
        didSet { if look != oldValue { cache.removeAll() } }
    }
    private static var cache: [String: UIImage] = [:]
    private static let bundle = Bundle(for: MoewView.self)
    private static let geometry: [String: [String: [String: Any]]] = {
        guard let url = bundle.url(forResource: "look", withExtension: "json", subdirectory: "CatSprites")
                ?? bundle.url(forResource: "look", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: [String: [String: Any]]] else { return [:] }
        return json
    }()

    /// Reads the skin, head and eye size chosen in the app. Returns the chosen skin.
    @discardableResult
    static func loadSharedLook() -> String {
        guard let shared = UserDefaults(suiteName: MoewModelStore.appGroup) else { return "black" }
        var next = Look()
        if shared.object(forKey: MoewModelStore.lookHeadKey) != nil {
            next.head = CGFloat(min(max(shared.double(forKey: MoewModelStore.lookHeadKey), 1), 2.2))
        }
        if shared.object(forKey: MoewModelStore.lookEyesKey) != nil {
            next.eyes = CGFloat(min(max(shared.double(forKey: MoewModelStore.lookEyesKey), 0.4), 2.4))
        }
        look = next
        let skin = shared.string(forKey: MoewModelStore.lookSkinKey) ?? "black"
        return skin == "white" || CatBreeds.all[skin] != nil ? skin : "black"
    }

    static func image(_ pose: String, skin: String = "black") -> UIImage? {
        let name = "\(skin)-\(pose)"
        if let hit = cache[name] { return hit }
        // Breeds are the white cat with recoloured fur (see CatBreeds).
        let breed = CatBreeds.all[skin]
        let base = breed == nil ? skin : "white"
        let baseName = "\(base)-\(pose)"
        guard var body = file(baseName) else { return nil }
        guard let g = geometry[base]?[pose], var head = file(baseName + "-head") else {
            cache[name] = body
            return body
        }
        if let breed {
            body = CatBreeds.recolor(body, breed, g: g)
            head = CatBreeds.recolor(head, breed, g: g)
        }
        let composed = compose(body: body, head: head, g: g, white: skin != "black")
        cache[name] = composed
        return composed
    }

    private static func file(_ name: String) -> UIImage? {
        guard let url = bundle.url(forResource: name, withExtension: "png", subdirectory: "CatSprites")
                ?? bundle.url(forResource: name, withExtension: "png") else { return nil }
        return UIImage(contentsOfFile: url.path)
    }
    private static func num(_ g: [String: Any], _ key: String) -> CGFloat {
        CGFloat((g[key] as? NSNumber)?.doubleValue ?? 0)
    }

    private static func compose(body: UIImage, head: UIImage, g: [String: Any], white: Bool) -> UIImage {
        let H = look.head, E = look.eyes
        let w = body.size.width, h = body.size.height
        let px = num(g, "px"), py = num(g, "py"), t0 = num(g, "t")
        let closed = (g["closed"] as? Bool) ?? false
        let eyes = (g["eyes"] as? [[NSNumber]] ?? []).map { $0.map { CGFloat($0.doubleValue) } }
        // Scaling the head about the neck pushes it up and out; grow the canvas so the
        // bottom middle (where the paws stand) stays put.
        let padTop = ceil(max(0, py * (H - 1)))
        let padX = ceil(max(0, px * (H - 1), (w - px) * (H - 1)))
        let format = UIGraphicsImageRendererFormat()
        format.scale = body.scale
        let size = CGSize(width: w + padX * 2, height: h + padTop)
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let c = ctx.cgContext
            body.draw(at: CGPoint(x: padX, y: padTop))
            c.saveGState()
            c.translateBy(x: padX + px, y: padTop + py)
            c.scaleBy(x: H, y: H)
            head.draw(at: CGPoint(x: -px, y: -py))
            c.restoreGState()
            let stroke = white ? UIColor(white: 0.08, alpha: 1) : .white
            let fill = white ? UIColor.white : UIColor(white: 0.04, alpha: 1)
            // Big eyes push apart instead of overlapping, and never outgrow the face.
            guard let e0 = eyes.first, let e1 = eyes.last, e0.count == 4, e1.count == 4 else { return }
            let mx = (e0[0] + e1[0]) / 2, my = (e0[1] + e1[1]) / 2
            let d = max(1, hypot(e1[0] - e0[0], e1[1] - e0[1]))
            let f = min(E, 0.62 * d / max(e0[2], e1[2]))
            let spread = max(1, (max(e0[2], e1[2]) * f + 0.06 * d) / (d / 2))
            for e in eyes where e.count == 4 {
                let cx = mx + (e[0] - mx) * spread, cy = my + (e[1] - my) * spread
                let ex = padX + px + (cx - px) * H
                let ey = padTop + py + (cy - py) * H
                let s = H * f
                let t = max(1.5, t0 * s)
                let path = UIBezierPath()
                path.lineWidth = t
                path.lineCapStyle = .round
                if closed {
                    let rx = e[2] * s, ry = max(e[3], 6) * s
                    path.move(to: CGPoint(x: ex - rx + t / 2, y: ey + ry * 0.45))
                    path.addQuadCurve(to: CGPoint(x: ex + rx - t / 2, y: ey + ry * 0.45),
                                      controlPoint: CGPoint(x: ex, y: ey - ry * 1.25))
                } else {
                    let rx = e[2] * s - t / 2, ry = e[3] * s - t / 2
                    path.append(UIBezierPath(ovalIn: CGRect(x: ex - rx, y: ey - ry, width: rx * 2, height: ry * 2)))
                    fill.setFill()
                    path.fill()
                }
                stroke.setStroke()
                path.stroke()
            }
        }
    }
}

private let ink = UIColor(red: 0.078, green: 0.078, blue: 0.078, alpha: 1)
private let paper = UIColor(red: 1, green: 0.98, blue: 0.95, alpha: 1)
private let ginger = UIColor(red: 0.77, green: 0.42, blue: 0.12, alpha: 1)
private let cocoa = UIColor(red: 0.35, green: 0.2, blue: 0.15, alpha: 1)

/// Little paw print: a pad and three toes.
private func drawPawPrint(at p: CGPoint, alpha: CGFloat, scale: CGFloat = 1) {
    ink.withAlphaComponent(alpha).setFill()
    UIBezierPath(ovalIn: CGRect(x: p.x - 3.5 * scale, y: p.y - 2.5 * scale, width: 7 * scale, height: 6 * scale)).fill()
    for (dx, dy) in [(-4.5, -5.0), (0.0, -7.0), (4.5, -5.0)] {
        UIBezierPath(ovalIn: CGRect(x: p.x + CGFloat(dx) * scale - 1.6 * scale, y: p.y + CGFloat(dy) * scale - 1.6 * scale,
                                    width: 3.2 * scale, height: 3.2 * scale)).fill()
    }
}

/// The cat that sits at the top of the keyboard. It sits and watches, taps a paw
/// as you type, looks proud when petted, naps when you stop typing, and leaves a
/// trail of paw prints when it walks out to make mischief (see WanderCatView).
final class MoewView: UIView, UIGestureRecognizerDelegate {
    private var state = PawState()
    private var timer: Timer?
    private var notes: [(time: TimeInterval, x: CGFloat, symbol: String)] = []
    private var happyUntil: TimeInterval = 0
    private var lastPet: TimeInterval = 0
    private var lastActivity = Date.timeIntervalSinceReferenceDate
    private var hearts: [(time: TimeInterval, x: CGFloat)] = []
    private var landedAt: TimeInterval = 0
    var animationsEnabled = true
    var skin = "black" { didSet { setNeedsDisplay() } }
    /// Long-press the cat to send it out to play.
    var onSendOut: (() -> Void)?
    /// True while the cat is out walking around the keyboard.
    var isAway = false {
        didSet {
            accessibilityValue = isAway ? "Out being naughty, back soon" : nil
            setNeedsDisplay()
        }
    }
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        contentMode = .redraw
        isAccessibilityElement = true
        accessibilityLabel = "Pet Moew"
        accessibilityHint = "Tap or stroke the cat to make it happy. Touch and hold to let it out to play."
        accessibilityTraits = .button
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(pet)))
        let stroke = UIPanGestureRecognizer(target: self, action: #selector(strokeCat(_:)))
        stroke.delegate = self
        addGestureRecognizer(stroke)
        let hold = UILongPressGestureRecognizer(target: self, action: #selector(holdCat(_:)))
        hold.minimumPressDuration = 0.6
        addGestureRecognizer(hold)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
    override func didMoveToWindow() {
        super.didMoveToWindow()
        timer?.invalidate()
        timer = nil
        if window != nil {
            timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30, repeats: true) { [weak self] _ in
                guard let self else { return }
                let now = Date.timeIntervalSinceReferenceDate
                self.notes.removeAll { now - $0.time > 1 }
                self.hearts.removeAll { now - $0.time > 1.4 }
                self.setNeedsDisplay()
            }
        }
    }
    deinit { timer?.invalidate() }
    override func accessibilityActivate() -> Bool { pet(); return true }
    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return true }
        let velocity = pan.velocity(in: self)
        // Vertical swipes remain available to the containing app's scroll view.
        return abs(velocity.x) > abs(velocity.y)
    }
    @objc private func strokeCat(_ gesture: UIPanGestureRecognizer) {
        if gesture.state == .began || gesture.state == .changed { pet() }
    }
    @objc private func holdCat(_ gesture: UILongPressGestureRecognizer) {
        if gesture.state == .began { onSendOut?() }
    }
    @objc private func pet() {
        guard !isAway else { return }
        let now = Date.timeIntervalSinceReferenceDate
        guard now - lastPet > 0.18 else { return }
        lastPet = now
        lastActivity = now
        happyUntil = now + 3
        if animationsEnabled && !UIAccessibility.isReduceMotionEnabled && hearts.count < 8 {
            hearts.append((now, CGFloat.random(in: 95...205)))
        }
        UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.45)
        accessibilityValue = "Happy, purring"
        setNeedsDisplay()
    }
    /// Called when the cat hops back in after an outing.
    func welcomeBack() {
        let now = Date.timeIntervalSinceReferenceDate
        lastActivity = now
        landedAt = now
        happyUntil = now + 2
        setNeedsDisplay()
    }
    func press(_ key: String, highlight: Bool = true) {
        guard animationsEnabled else { return }
        let now = Date.timeIntervalSinceReferenceDate
        lastActivity = now
        state.press(key, at: now, highlight: highlight)
        if !UIAccessibility.isReduceMotionEnabled && !isAway && notes.count < 10 && Double.random(in: 0...1) > 0.45 {
            notes.append((now, CGFloat.random(in: 40...260), ["♪", "♫", "♬", "♩"].randomElement()!))
        }
        setNeedsDisplay()
    }
    override func draw(_ rect: CGRect) {
        guard let c = UIGraphicsGetCurrentContext() else { return }
        // Work in a 300 x 250 design space, centred and scaled to fit.
        let s = min(bounds.width / 300, bounds.height / 250)
        c.translateBy(x: (bounds.width - 300 * s) / 2, y: (bounds.height - 250 * s) / 2)
        c.scaleBy(x: s, y: s)
        let now = Date.timeIntervalSinceReferenceDate
        let motion = animationsEnabled && !UIAccessibility.isReduceMotionEnabled

        if isAway {
            // Just a trail of paw prints where the cat was.
            for i in 0..<5 {
                drawPawPrint(at: CGPoint(x: 100 + CGFloat(i) * 26, y: 236 - CGFloat(i % 2) * 10), alpha: 0.35, scale: 2)
            }
            return
        }

        let happy = now < happyUntil
        if !happy && accessibilityValue == "Happy, purring" { accessibilityValue = nil }
        let tapping = now < state.leftUntil + 0.08 || now < state.rightUntil + 0.08
        let sleepy = motion && now - lastActivity > 25
        let pose = happy ? "proud" : tapping ? "paw" : sleepy ? "loaf" : "sit"
        if let image = CatSprites.image(pose, skin: skin) {
            // Same scale for every pose so the cat never changes size; fit the
            // sitting cat (with its head at the chosen size) to the panel.
            let k: CGFloat = 238 / (CatSprites.image("sit", skin: skin)?.size.height ?? 236)
            var size = CGSize(width: image.size.width * k, height: image.size.height * k)
            var breathe: CGFloat = 1
            if motion && pose != "paw" { breathe = 1 + CGFloat(sin(now * 2.4)) * 0.012 }
            if motion && now - landedAt < 0.3 { breathe = 0.9 }
            size.height *= breathe
            let box = CGRect(x: 150 - size.width / 2, y: 246 - size.height, width: size.width, height: size.height)
            image.draw(in: box)
            if sleepy {
                // little sleep bubbles drifting up
                let phase = CGFloat(now.truncatingRemainder(dividingBy: 1.8) / 1.8)
                let r = 5 + phase * 7
                let bubble = UIBezierPath(ovalIn: CGRect(x: box.maxX - 20 + phase * 14 - r, y: box.minY + 30 - phase * 40 - r,
                                                         width: r * 2, height: r * 2))
                bubble.lineWidth = 3
                cocoa.withAlphaComponent(1 - phase).setStroke()
                bubble.stroke()
            }
        }
        for heart in hearts {
            let age = now - heart.time
            ("♥" as NSString).draw(at: CGPoint(x: heart.x, y: 70 - age * 42), withAttributes: [
                .font: UIFont.systemFont(ofSize: 24), .foregroundColor: UIColor.systemPink.withAlphaComponent(max(0, 1 - age / 1.4))])
        }
        for note in notes {
            let age = now - note.time
            c.saveGState()
            c.translateBy(x: note.x + 10, y: 110 - age * 50)
            c.rotate(by: age * 2 * .pi)
            (note.symbol as NSString).draw(at: CGPoint(x: -10, y: -10), withAttributes: [
                .font: UIFont.systemFont(ofSize: 22), .foregroundColor: cocoa.withAlphaComponent(max(0, 1 - age))])
            c.restoreGState()
        }
    }
}

/// A see-through layer over the whole keyboard. When a cat walks out it
/// wanders over the keys making mischief: pounces on keys, naps on the space
/// bar, claims keys, does zoomies and peeks in from the edge. Every move is
/// squashy and springy. It never takes touches; if you start typing it gets a
/// fright and runs home.
@MainActor
final class WanderCatView: UIView {
    var onHome: (() -> Void)?
    var skin = "black"
    private(set) var isOut = false
    /// A visitor walks in from the side of the keyboard instead of hopping out of Moew's spot.
    private var visiting = false
    private var outing: UUID?
    private var task: Task<Void, Never>?
    private var pos = CGPoint.zero
    private var face: CGFloat = 1
    private var pose = "sit"
    private var running = false
    /// Extra squash/stretch, tilt and lift set by the current move.
    private var stretch = CGSize(width: 1, height: 1)
    private var tilt: CGFloat = 0
    private var lift: CGFloat = 0
    private var impactAt: CFTimeInterval = 0
    private var shakeUntil: CFTimeInterval = 0
    private var prints: [(p: CGPoint, t: CFTimeInterval)] = []
    private var zs: [(p: CGPoint, t: CFTimeInterval)] = []
    private var home = CGPoint.zero
    private let k: CGFloat = 0.3 // sprite pixels -> points

    private enum FxKind { case dust, star, speed, burst, heart }
    private struct Fx { let kind: FxKind; let p: CGPoint; let t: CFTimeInterval; let dir: CGFloat }
    private var fx: [Fx] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        isOpaque = false
        contentMode = .redraw
        isAccessibilityElement = false
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    // MARK: Outings

    func go(from home: CGPoint) {
        guard !isOut, bounds.width > 100 else { return }
        let id = UUID()
        begin(id)
        visiting = false
        self.home = home
        pos = home
        face = Bool.random() ? 1 : -1
        task = Task { [weak self] in
            guard let self else { return }
            do {
                let landing = self.landing()
                try await self.hop(to: landing, height: 70)
                try await self.happyBounce()
                let scenes: [() async throws -> Void] = [self.pounce, self.claimKeys, self.nap, self.zoomies, self.peek]
                for scene in scenes.shuffled().prefix(Bool.random() ? 3 : 2) {
                    try await scene()
                    try await self.hold(0.2)
                }
                try await self.walk(to: landing)
                try await self.hop(to: home, height: 70)
            } catch { return }
            self.finish(id)
        }
    }

    /// A second cat drops by: it strolls in from one side of the keyboard,
    /// makes a little mischief and wanders back out the way it came.
    func visit(after delay: Double = 0) {
        guard !isOut, bounds.width > 100 else { return }
        let id = UUID()
        begin(id)
        visiting = true
        let fromLeft = Bool.random()
        let y = floorY()
        home = CGPoint(x: fromLeft ? -60 : bounds.width + 60, y: y)
        pos = home
        face = fromLeft ? 1 : -1
        task = Task { [weak self] in
            guard let self else { return }
            do {
                try await self.hold(delay)
                try await self.walk(to: CGPoint(x: fromLeft ? 80 : self.bounds.width - 80, y: y), speed: 120)
                try await self.happyBounce()
                let scenes: [() async throws -> Void] = [self.pounce, self.claimKeys, self.nap, self.zoomies]
                for scene in scenes.shuffled().prefix(Bool.random() ? 2 : 1) {
                    try await scene()
                    try await self.hold(0.2)
                }
                try await self.walk(to: CGPoint(x: self.home.x, y: self.floorY()), speed: 120)
            } catch { return }
            self.finish(id)
        }
    }

    /// You started typing: the cat leaps in fright, fur puffed, and dashes home.
    func startle() {
        guard isOut else { return }
        task?.cancel()
        let id = UUID()
        outing = id
        reset()
        task = Task { [weak self] in
            guard let self else { return }
            do {
                self.shakeUntil = CACurrentMediaTime() + 0.3
                self.burst(at: CGPoint(x: self.pos.x, y: self.pos.y - self.spriteSize().height * 0.6), stars: 0)
                try await self.animate(0.34) { p in
                    self.lift = sin(.pi * p) * 48
                    self.stretch = p < 0.5 ? CGSize(width: 1.2, height: 1.2) : CGSize(width: 0.9, height: 1.15)
                }
                self.lift = 0
                self.impact(strong: true)
                try await self.hold(0.12)
                if self.visiting {
                    try await self.walk(to: CGPoint(x: self.home.x, y: self.pos.y), speed: 480, run: true)
                } else {
                    try await self.walk(to: self.landing(), speed: 480, run: true)
                    try await self.hop(to: self.home, duration: 0.32, height: 50)
                }
            } catch { return }
            self.finish(id)
        }
    }

    /// Leaving the keyboard: vanish at once, no animation.
    func stop() {
        task?.cancel()
        task = nil
        outing = nil
        isOut = false
        visiting = false
        clearTrails()
        setNeedsDisplay()
    }

    private func begin(_ id: UUID) {
        outing = id
        isOut = true
        reset()
    }
    private func reset() {
        pose = "sit"; running = false
        stretch = CGSize(width: 1, height: 1); tilt = 0; lift = 0
    }
    private func clearTrails() {
        prints.removeAll(); zs.removeAll(); fx.removeAll()
    }
    private func finish(_ id: UUID) {
        guard outing == id else { return }
        isOut = false
        visiting = false
        outing = nil
        clearTrails()
        setNeedsDisplay()
        onHome?()
    }

    // MARK: Mischief

    /// Crouch, wiggle the bum, then a big leap onto a key.
    private func pounce() async throws {
        let y = floorY()
        try await walk(to: CGPoint(x: .random(in: 70...(bounds.width - 70)), y: y))
        let dir: CGFloat = pos.x > bounds.midX ? -1 : 1
        let target = CGPoint(x: pos.x + dir * .random(in: 100...150), y: floorY())
        face = dir
        pose = "walk1";        try await animate(1.0) { p in
            self.stretch = CGSize(width: 1.14, height: 0.8)
            self.tilt = sin(p * 34) * 0.07
        }
        tilt = 0
        try await hop(to: target, duration: 0.42, height: 80, squat: false)
        burst(at: CGPoint(x: pos.x + face * 18, y: pos.y - 4), stars: 5)
        shakeUntil = CACurrentMediaTime() + 0.2
        pose = "proud";        try await happyBounce(times: 2)
        try await hold(0.5)
        pose = "sit"
    }
    private func claimKeys() async throws {
        try await walk(to: CGPoint(x: .random(in: 50...(bounds.width - 50)), y: floorY()))
        pose = "paw";        for _ in 0..<4 {
            try await animate(0.13) { p in self.stretch = CGSize(width: 1 - 0.1 * sin(.pi * p), height: 1 + 0.12 * sin(.pi * p)) }
            stretch = CGSize(width: 1.12, height: 0.88)
            burst(at: CGPoint(x: pos.x + face * spriteSize().width * 0.42, y: pos.y - spriteSize().height * 0.78), stars: 0)
            try await hold(0.12)
            stretch = CGSize(width: 1, height: 1)
        }
        pose = "proud";        try await happyBounce(times: 2)
        try await hold(0.8)
        pose = "sit"
    }
    private func nap() async throws {
        try await walk(to: CGPoint(x: bounds.midX + .random(in: -40...40), y: bounds.maxY - 8), speed: 80)
        stretch = CGSize(width: 1, height: 1.1)
        try await animate(0.5) { p in self.stretch = CGSize(width: 1, height: 1.1 - 0.1 * p) } // big stretch-yawn
        pose = "loaf";        for _ in 0..<5 {
            zs.append((CGPoint(x: pos.x + face * 16, y: pos.y - spriteSize().height), CACurrentMediaTime()))
            try await hold(0.6)
        }
        pose = "sit";        try await animate(0.25) { p in self.lift = sin(.pi * p) * 22; self.stretch = CGSize(width: 0.9, height: 1.15) }
        lift = 0; impact(strong: false)
        try await hold(0.3)
    }
    private func zoomies() async throws {
        stretch = CGSize(width: 1.15, height: 0.82)
        try await hold(0.35)
        stretch = CGSize(width: 1, height: 1)
        for i in 0..<4 {
            try await walk(to: CGPoint(x: i % 2 == 0 ? bounds.width - 40 : 40, y: floorY()), speed: 400, run: true)
            // skid at the turn
            tilt = -face * 0.22
            impact(strong: false)
            try await hold(0.12)
            tilt = 0
        }
        pose = "proud";        try await happyBounce()
        try await hold(0.4)
        pose = "sit"
    }
    private func peek() async throws {
        let y = floorY()
        try await walk(to: CGPoint(x: bounds.width + 60, y: y), speed: 160)
        face = -1; pose = "paw"
        let w = spriteSize().width
        try await slide(from: bounds.width + w / 2, to: bounds.width - w * 0.38, y: y, duration: 0.35)
        tilt = -0.18
        try await animate(1.4) { p in self.tilt = -0.18 + sin(p * 9) * 0.06 }
        tilt = 0
        try await slide(from: pos.x, to: bounds.width + w / 2, y: y, duration: 0.3)
        pos.x = bounds.width + 60
        try await walk(to: CGPoint(x: bounds.width - 80, y: y), speed: 160)
    }
    /// Springy little happy hops on the spot.
    private func happyBounce(times: Int = 1) async throws {
        for _ in 0..<times {
            stretch = CGSize(width: 1.16, height: 0.82)
            try await hold(0.08)
            try await animate(0.3) { p in
                self.lift = sin(.pi * p) * 26
                self.stretch = CGSize(width: 0.9, height: 1.14)
            }
            lift = 0
            impact(strong: false)
            fx.append(Fx(kind: .heart, p: CGPoint(x: pos.x, y: pos.y - spriteSize().height), t: CACurrentMediaTime(), dir: .random(in: -1...1)))
            try await hold(0.12)
        }
    }

    // MARK: Movement

    private func landing() -> CGPoint {
        CGPoint(x: min(max(home.x + 60, 50), bounds.width - 50), y: floorY(near: true))
    }
    private func floorY(near: Bool = false) -> CGFloat {
        let top = max(home.y + 40, bounds.height * 0.5)
        let bottom = max(top + 1, bounds.maxY - 10)
        return near ? top : .random(in: top...bottom)
    }
    private func tick() async throws {
        try await Task.sleep(nanoseconds: 16_666_667)
        setNeedsDisplay()
    }
    private func hold(_ seconds: Double) async throws {
        let end = CACurrentMediaTime() + seconds
        while CACurrentMediaTime() < end { try await tick() }
    }
    private func animate(_ duration: Double, _ step: (CGFloat) -> Void) async throws {
        let t0 = CACurrentMediaTime()
        while true {
            let p = min(1, CGFloat((CACurrentMediaTime() - t0) / duration))
            step(p)
            try await tick()
            if p >= 1 { break }
        }
        stretch = CGSize(width: 1, height: 1)
    }
    private func impact(strong: Bool) {
        impactAt = CACurrentMediaTime()
        let n = strong ? 3 : 2
        for i in 0..<n {
            let side: CGFloat = i % 2 == 0 ? -1 : 1
            fx.append(Fx(kind: .dust, p: CGPoint(x: pos.x + side * 10, y: pos.y - 3), t: impactAt, dir: side * (strong ? 1.4 : 1)))
        }
    }
    private func burst(at p: CGPoint, stars: Int) {
        let now = CACurrentMediaTime()
        fx.append(Fx(kind: .burst, p: p, t: now, dir: 0))
        for _ in 0..<stars {
            fx.append(Fx(kind: .star, p: p, t: now, dir: .random(in: -1.2...1.2)))
        }
    }
    private func walk(to target: CGPoint, speed: CGFloat = 100, run: Bool = false) async throws {
        let start = pos
        let distance = hypot(target.x - start.x, target.y - start.y)
        if abs(target.x - start.x) > 2 { face = target.x > start.x ? 1 : -1 }
        let duration = max(0.05, Double(distance / speed))
        running = run
        let t0 = CACurrentMediaTime()
        var last: CGFloat = 0
        var lastFx = t0
        while true {
            let now = CACurrentMediaTime()
            let p = min(1, CGFloat((now - t0) / duration))
            pos = CGPoint(x: start.x + (target.x - start.x) * p, y: start.y + (target.y - start.y) * p)
            pose = Int(now / (run ? 0.07 : 0.14)) % 2 == 0 ? "walk1" : "walk2"
            if !run && distance * p - last > 20 {
                last = distance * p
                prints.append((CGPoint(x: pos.x - face * 14, y: pos.y - 2), now))
            }
            if run && now - lastFx > 0.05 {
                lastFx = now
                let h = spriteSize().height
                fx.append(Fx(kind: .speed, p: CGPoint(x: pos.x - face * spriteSize().width * 0.55, y: pos.y - .random(in: h * 0.2...h * 0.7)), t: now, dir: face))
                if Int(now * 20) % 3 == 0 {
                    fx.append(Fx(kind: .dust, p: CGPoint(x: pos.x - face * 16, y: pos.y - 3), t: now, dir: -face * 0.6))
                }
            }
            try await tick()
            if p >= 1 { break }
        }
        running = false
        pose = "sit"
    }
    /// A proper cartoon jump: squat, stretch up into the air, squash on landing.
    private func hop(to target: CGPoint, duration: Double = 0.48, height: CGFloat = 60, squat: Bool = true) async throws {
        let start = pos
        if abs(target.x - start.x) > 2 { face = target.x > start.x ? 1 : -1 }
        if squat {
            pose = "sit"
            try await animate(0.13) { p in self.stretch = CGSize(width: 1 + 0.22 * p, height: 1 - 0.26 * p) }
        }
        pose = "walk2"
        try await animate(duration) { p in
            self.pos = CGPoint(x: start.x + (target.x - start.x) * p,
                               y: start.y + (target.y - start.y) * p - sin(.pi * p) * height)
            let air = sin(.pi * p)
            self.stretch = CGSize(width: 1 - 0.14 * air, height: 1 + 0.2 * air)
            self.tilt = self.face * (p - 0.5) * 0.5
        }
        tilt = 0
        pose = "sit"
        impact(strong: height > 55)
    }
    private func slide(from x0: CGFloat, to x1: CGFloat, y: CGFloat, duration: Double) async throws {
        try await animate(duration) { p in
            let eased = 1 - pow(1 - p, 3)
            self.pos = CGPoint(x: x0 + (x1 - x0) * eased, y: y)
        }
    }

    // MARK: Drawing

    private func spriteSize() -> CGSize {
        guard let image = CatSprites.image(pose, skin: skin) else { return CGSize(width: 60, height: 60) }
        return CGSize(width: image.size.width * k, height: image.size.height * k)
    }
    private func drawFx(_ c: CGContext, now: CFTimeInterval) {
        fx.removeAll { now - $0.t > 0.7 }
        let ink = skin != "black" ? UIColor(white: 0.55, alpha: 1) : cocoa
        for f in fx {
            let age = CGFloat(now - f.t)
            switch f.kind {
            case .dust:
                guard age < 0.45 else { continue }
                let a = 1 - age / 0.45
                let r = 3 + age * 16
                let p = CGPoint(x: f.p.x + f.dir * age * 60, y: f.p.y - age * 14)
                c.setFillColor(UIColor(white: 0.62, alpha: 0.45 * a).cgColor)
                c.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
            case .speed:
                guard age < 0.22 else { continue }
                c.setStrokeColor(ink.withAlphaComponent(0.5 * (1 - age / 0.22)).cgColor)
                c.setLineWidth(2); c.setLineCap(.round)
                c.move(to: f.p); c.addLine(to: CGPoint(x: f.p.x - f.dir * (16 + age * 60), y: f.p.y)); c.strokePath()
            case .burst:
                guard age < 0.3 else { continue }
                let a = 1 - age / 0.3
                c.setStrokeColor(UIColor.systemOrange.withAlphaComponent(a).cgColor)
                c.setLineWidth(2.5); c.setLineCap(.round)
                for i in 0..<8 {
                    let ang = CGFloat(i) * .pi / 4
                    let r0 = 8 + age * 40, r1 = 14 + age * 56
                    c.move(to: CGPoint(x: f.p.x + cos(ang) * r0, y: f.p.y + sin(ang) * r0))
                    c.addLine(to: CGPoint(x: f.p.x + cos(ang) * r1, y: f.p.y + sin(ang) * r1))
                }
                c.strokePath()
            case .star:
                let a = max(0, 1 - age / 0.7)
                let p = CGPoint(x: f.p.x + f.dir * age * 90, y: f.p.y - age * 70 + age * age * 120)
                ("✦" as NSString).draw(at: CGPoint(x: p.x - 7, y: p.y - 9), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 15 + 6 * (1 - a), weight: .heavy),
                    .foregroundColor: UIColor.systemYellow.withAlphaComponent(a)])
            case .heart:
                let a = max(0, 1 - age / 0.7)
                ("♥" as NSString).draw(at: CGPoint(x: f.p.x + f.dir * 14 - 6, y: f.p.y - age * 40 - 12), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 14 + age * 8, weight: .bold),
                    .foregroundColor: UIColor.systemPink.withAlphaComponent(a)])
            }
        }
    }
    override func draw(_ rect: CGRect) {
        guard isOut, let c = UIGraphicsGetCurrentContext() else { return }
        let now = CACurrentMediaTime()
        prints.removeAll { now - $0.t > 1.8 }
        for print in prints { drawPawPrint(at: print.p, alpha: 0.45 * CGFloat(1 - (now - print.t) / 1.8)) }
        zs.removeAll { now - $0.t > 1.8 }
        for z in zs {
            let age = CGFloat(now - z.t)
            let r = 3 + age * 4
            let bubble = UIBezierPath(ovalIn: CGRect(x: z.p.x + age * 10 - r, y: z.p.y - age * 26 - r, width: r * 2, height: r * 2))
            bubble.lineWidth = 2
            cocoa.withAlphaComponent(1 - age / 1.8).setStroke()
            bubble.stroke()
        }
        guard let image = CatSprites.image(pose, skin: skin) else { return }
        let size = spriteSize()
        var sx = stretch.width, sy = stretch.height
        var bob: CGFloat = 0
        var rot = tilt
        var dx: CGFloat = 0
        if pose.hasPrefix("walk") && lift == 0 && stretch == CGSize(width: 1, height: 1) {
            // bouncy trot: up on each step, squash on each footfall
            let s = CGFloat(abs(sin(now * (running ? 24 : 13))))
            bob = s * (running ? 10 : 6)
            sy *= 0.9 + 0.14 * s
            sx *= 1.08 - 0.1 * s
            rot += running ? 0.18 * face : 0.07 * CGFloat(sin(now * 13))
        } else if pose == "loaf" {
            let b = CGFloat(sin(now * 2.6))
            sx *= 1 + 0.04 * b; sy *= 1 - 0.04 * b
        } else if pose == "sit" && stretch == CGSize(width: 1, height: 1) {
            sy *= 1 + 0.025 * CGFloat(sin(now * 3.2))
        }
        // landing squash that springs back with a little wobble
        let since = CGFloat(now - impactAt)
        if since < 0.4 {
            let q = exp(-since * 9) * cos(since * 26)
            sx *= 1 + 0.28 * q; sy *= 1 - 0.3 * q
        }
        if now < shakeUntil { dx = CGFloat(sin(now * 95)) * 4 }
        c.saveGState()
        c.translateBy(x: pos.x + dx, y: pos.y - bob - lift)
        c.rotate(by: rot)
        c.scaleBy(x: face * sx, y: sy)
        image.draw(in: CGRect(x: -size.width / 2, y: -size.height, width: size.width, height: size.height))
        c.restoreGState()
        drawFx(c, now: now)
    }
}


/// Cat breeds drawn from the white cat by recolouring its fur: a coat colour plus a
/// pattern. Mirrors MOEW_BREEDS and moewRecolor in mobile/src/moew/look.js.
enum CatBreeds {
    enum Kind { case patches, points, tabby, waves, ticked }
    struct Breed {
        var coat: (UInt32, UInt32)
        var kind: Kind
        var a: UInt32
        var b: UInt32 = 0
        var mask: Double = 0
        var paws: Double = 0
        var mitts: Double = 0
        var soft: Double = 0.85
        var light: Double = 0
        var classic = false
        var plush = false
    }
    static let all: [String: Breed] = [
        "calico": Breed(coat: (0xd6cdc2, 0xffffff), kind: .patches, a: 0xe3892f, b: 0x2e2622),
        "ragdoll": Breed(coat: (0xd3c2aa, 0xfaf4ea), kind: .points, a: 0x7a5a46, mask: 0.85, paws: 0, mitts: 1),
        "shorthair": Breed(coat: (0x868d96, 0xd3d8dd), kind: .tabby, a: 0x1f2226, light: 0.75, classic: true),
        "exotic": Breed(coat: (0xd99a55, 0xfbdcaa), kind: .tabby, a: 0xb5622a, soft: 0.38, light: 0.55, plush: true),
        "tonkinese": Breed(coat: (0x93704f, 0xd8b48e), kind: .points, a: 0x4e3627, mask: 0.6, paws: 0.5),
        "rex": Breed(coat: (0x8e8290, 0xdcd2da), kind: .waves, a: 0x6a5d6e),
        "siamese": Breed(coat: (0xd9c7ab, 0xfbf3e2), kind: .points, a: 0x3a2a21, mask: 1, paws: 0.9),
        "abyssinian": Breed(coat: (0xa65a2c, 0xe7a465), kind: .ticked, a: 0x5a2c12, light: 0.45),
    ]

    private static func hash(_ i: Double, _ j: Double) -> Double {
        let s = sin(i * 127.1 + j * 311.7) * 43758.5453
        return s - floor(s)
    }
    private static func noise(_ x: Double, _ y: Double) -> Double {
        let i = floor(x), j = floor(y)
        let fx = x - i, fy = y - j
        let u = fx * fx * (3 - 2 * fx), v = fy * fy * (3 - 2 * fy)
        let a = hash(i, j), b = hash(i + 1, j), c = hash(i, j + 1), d = hash(i + 1, j + 1)
        return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v
    }
    private static func clamp(_ v: Double) -> Double { min(1, max(0, v)) }
    private static func smooth(_ e0: Double, _ e1: Double, _ v: Double) -> Double {
        let t = clamp((v - e0) / (e1 - e0))
        return t * t * (3 - 2 * t)
    }
    /// The pattern on this pixel: m is how much of colour c goes on, l how much it is lightened toward cream.
    private static func pattern(_ br: Breed, _ g: [String: Any], _ x: Double, _ y: Double, _ h: Double) -> (m: Double, c: UInt32, l: Double) {
        func num(_ k: String) -> Double { (g[k] as? NSNumber)?.doubleValue ?? 0 }
        let r = num("r") > 0 ? num("r") : 60
        let cx = num("cx"), cy = num("cy")
        let muzzle = smooth(1, 0.45, hypot((x - cx) / (r * 0.62), (y - cy - r * 0.26) / (r * 0.42)))
        let ears = smooth(cy - r * 0.48, cy - r * 0.78, y) * smooth(r * 0.08, r * 0.3, abs(x - cx))
        let chest = smooth(1, 0.35, hypot((x - cx) / (r * 0.55), (y - cy - r * 1.3) / (r * 0.65)))
        let paws = smooth(h * 0.86, h * 0.95, y)
        let top = smooth(cy - r * 0.1, cy - r * 0.8, y)
        // Fine noise breaks pattern edges up so they look like fur, not paint.
        let fur = noise(x / 2.2, y / 2.2) - 0.5
        switch br.kind {
        case .patches:
            let n = noise(x / 40 + 3.1, y / 40) * 0.72 + noise(x / 15, y / 15 + 7.7) * 0.28 + fur * 0.09 + top * 0.06
            let white = max(muzzle * 0.95, chest, paws)
            if n > 0.52 { return (smooth(0.52, 0.56, n) * (1 - white), br.a, 0) }
            return (smooth(0.36, 0.32, n) * (1 - white), br.b, 0)
        case .points:
            var m = max(muzzle * 0.85, ears, paws * br.paws) * br.mask
            m = clamp(m + fur * 0.5 * m)
            let l = br.mitts > 0 ? max(chest * 0.8, paws) * br.mitts : 0
            return (m * (1 - l), br.a, l)
        case .tabby where br.classic:
            // American Shorthair: silver tabby (forehead M, cheek lines, stripes wrapping the body,
            // a soft dark patch on each side, banded legs).
            let dx = abs(x - cx)
            let j = fur * 0.3
            let wob = noise(x / 18, y / 18) * 1.4
            let body = smooth(cy + r * 0.6, cy + r * 0.95, y)
            let bands = smooth(0.58 + j, 0.86 + j, sin(hypot(dx * 0.7, y - cy) * 0.26 + wob))
            let patch = smooth(1, 0.4, hypot((dx - r * 0.7) / (r * 0.45), (y - h * 0.7) / (r * 0.4)))
                * smooth(0.3, 0.6, noise(x / 9, y / 9) + j)
            let swirl = max(bands, patch * 0.7)
            let legs = smooth(0.55 + j, 0.85 + j, sin(y * 0.32 + wob)) * smooth(h * 0.8, h * 0.88, y)
            let brow = smooth(0.62 + j, 0.9 + j, cos(dx * 0.42)) * smooth(cy - r * 0.15, cy - r * 0.45, y)
                * smooth(cy - r * 0.95, cy - r * 0.7, y) * smooth(r * 0.5, r * 0.3, dx)
            let cheek = smooth(0.6 + j, 0.9 + j, sin((y - cy) * 0.55 - dx * 0.12)) * smooth(r * 0.42, r * 0.6, dx)
                * smooth(cy + r * 0.55, cy + r * 0.1, y) * smooth(cy - r * 0.2, cy + r * 0.05, y)
            let pale = max(muzzle, chest * 0.45)
            let m = max(swirl * body * (1 - chest * 0.6), legs, brow, cheek) * 0.9 * (1 - pale * 0.9)
            return (m, br.a, pale * br.light)
        case .tabby:
            let j = fur * 0.35
            let body = smooth(0.5 + j, 0.82 + j, sin(y * 0.24 + abs(x - cx) * 0.07 + noise(x / 24, y / 24) * 3))
            let brow = smooth(0.55 + j, 0.85 + j, sin((x - cx) * 0.34)) * top
            let pale = max(muzzle, chest)
            let m = max(body * (1 - top), brow) * br.soft * (1 - pale * 0.85)
            // Exotic: plush coat, stripes blur into soft bands with cream tips.
            let plush = br.plush ? (noise(x / 5, y / 5) - 0.5) * 0.25 : 0
            return (clamp(m + plush * m), br.a, clamp(pale * br.light + max(0, plush)))
        case .waves:
            let s = sin(x * 0.34 + sin(y * 0.21) * 2.2) * sin(y * 0.3 + sin(x * 0.19) * 2)
            return (smooth(0.35 + fur * 0.3, 0.8, s) * 0.42, br.a, muzzle * 0.3)
        case .ticked:
            let pale = muzzle * 0.7
            let tick = hash(floor(x), floor(y)) > 0.66 ? 0.28 : 0
            let back = smooth(h * 0.75, h * 0.2, y) * 0.22
            return ((tick + back) * (1 - pale), br.a, pale * br.light)
        }
    }

    /// Recolours white fur; ink lines and pink ears stay as they are.
    static func recolor(_ image: UIImage, _ br: Breed, g: [String: Any]) -> UIImage {
        guard let cg = image.cgImage else { return image }
        let w = cg.width, h = cg.height
        var px = [UInt8](repeating: 0, count: w * h * 4)
        let space = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return image }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        // Geometry is in sprite points; the bitmap may be at a higher scale.
        let k = Double(image.size.width) / Double(w)
        func rgb(_ n: UInt32) -> [Double] { [Double((n >> 16) & 255), Double((n >> 8) & 255), Double(n & 255)] }
        let c0 = rgb(br.coat.0), c1 = rgb(br.coat.1), cream = rgb(0xfffaf2)
        for yy in 0..<h {
            for xx in 0..<w {
                let i = (yy * w + xx) * 4
                let a = Double(px[i + 3])
                if a == 0 { continue }
                // Unpremultiply.
                let r = Double(px[i]) * 255 / a, gg = Double(px[i + 1]) * 255 / a, b = Double(px[i + 2]) * 255 / a
                let L = (0.299 * r + 0.587 * gg + 0.114 * b) / 255
                let mx = max(r, gg, b), mn = min(r, gg, b)
                let sat = mx > 0 ? (mx - mn) / mx : 0
                let fur = clamp((L - 0.42) / 0.3) * clamp(1 - (sat - 0.2) * 6)
                if fur <= 0 { continue }
                let t = clamp((L - 0.42) / 0.58)
                let pat = pattern(br, g, Double(xx) * k, Double(yy) * k, Double(h) * k)
                let p = rgb(pat.c)
                let shade = 0.72 + 0.28 * t
                let orig = [r, gg, b]
                for c in 0..<3 {
                    var base = c0[c] + (c1[c] - c0[c]) * t
                    base += (cream[c] * (0.8 + 0.2 * t) - base) * pat.l
                    let col = base + (p[c] * shade - base) * pat.m
                    let v = orig[c] + (col - orig[c]) * fur
                    px[i + c] = UInt8(max(0, min(255, (v * a / 255).rounded())))
                }
            }
        }
        guard let out = ctx.makeImage() else { return image }
        return UIImage(cgImage: out, scale: image.scale, orientation: .up)
    }
}
