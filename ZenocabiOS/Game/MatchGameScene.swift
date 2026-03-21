import SpriteKit
import UIKit
import ZenocabCore

private enum BubbleSide {
    case source
    case target
}

private final class BubbleNode: SKShapeNode {
    let cardId: String
    let side: BubbleSide
    let radius: CGFloat
    var velocity: CGVector
    var spawnedAt: TimeInterval
    var isRemoving = false

    private let baseFillColor: UIColor
    private let labelNode: SKLabelNode

    init(
        cardId: String,
        side: BubbleSide,
        text: String,
        radius: CGFloat,
        fillColor: UIColor,
        velocity: CGVector,
        spawnedAt: TimeInterval
    ) {
        self.cardId = cardId
        self.side = side
        self.radius = radius
        self.velocity = velocity
        self.spawnedAt = spawnedAt
        self.baseFillColor = fillColor
        self.labelNode = SKLabelNode(text: BubbleNode.displayText(text))
        super.init()

        path = BubbleNode.roundedTrianglePath(radius: radius, cornerRadius: min(16, radius * 0.24))
        self.fillColor = fillColor
        strokeColor = UIColor.white.withAlphaComponent(0.9)
        lineWidth = 2.0
        lineJoin = .round
        lineCap = .round
        isAntialiased = true
        name = "bubble"
        zPosition = 10

        labelNode.fontSize = max(12, radius * 0.36)
        labelNode.fontColor = .white
        labelNode.verticalAlignmentMode = .center
        labelNode.horizontalAlignmentMode = .center
        labelNode.numberOfLines = 2
        labelNode.preferredMaxLayoutWidth = radius * 1.45
        labelNode.position = CGPoint(x: 0, y: -radius * 0.08)
        addChild(labelNode)
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setSelected(_ selected: Bool) {
        lineWidth = selected ? 6.0 : 2.0
        strokeColor = selected ? UIColor.systemYellow : UIColor.white.withAlphaComponent(0.9)
        zPosition = selected ? 60 : 10
    }

    func pulseWrongState() {
        fillColor = UIColor(red: 0.92, green: 0.68, blue: 0.36, alpha: 1.0)
    }

    func restoreColor() {
        fillColor = baseFillColor
    }

    private static func displayText(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > 22 else { return trimmed }
        let idx = trimmed.index(trimmed.startIndex, offsetBy: 22)
        return "\(trimmed[..<idx])…"
    }

    private static func roundedTrianglePath(radius: CGFloat, cornerRadius: CGFloat) -> CGPath {
        let points = [
            CGPoint(x: 0, y: radius),
            CGPoint(x: radius * 0.9, y: -radius * 0.62),
            CGPoint(x: -radius * 0.9, y: -radius * 0.62)
        ]
        let path = UIBezierPath()

        for index in points.indices {
            let current = points[index]
            let previous = points[(index - 1 + points.count) % points.count]
            let next = points[(index + 1) % points.count]

            let start = point(from: current, toward: previous, distance: cornerRadius)
            let end = point(from: current, toward: next, distance: cornerRadius)

            if index == 0 {
                path.move(to: start)
            } else {
                path.addLine(to: start)
            }
            path.addQuadCurve(to: end, controlPoint: current)
        }

        path.close()
        return path.cgPath
    }

    private static func point(from origin: CGPoint, toward destination: CGPoint, distance: CGFloat) -> CGPoint {
        let dx = destination.x - origin.x
        let dy = destination.y - origin.y
        let length = max(sqrt(dx * dx + dy * dy), 0.001)
        let ratio = distance / length
        return CGPoint(x: origin.x + dx * ratio, y: origin.y + dy * ratio)
    }
}

public class MatchGameScene: SKScene {
    public var onMatch: ((String, Double, Int) -> Void)?

    private var allCards: [DeckCard] = []
    private var pendingCards: [DeckCard] = []
    private var speedMode: SessionSpeedMode = .medium
    private var bubbles: [BubbleNode] = []
    private var selectedBubble: BubbleNode?
    private var firstSelectionTime: CFAbsoluteTime?
    private var wrongAttemptsSinceFirstSelection = 0
    private var lastUpdateTime: TimeInterval = 0
    private var nextSpawnTime: TimeInterval?

    public override func didMove(to view: SKView) {
        backgroundColor = SKColor(red: 0.09, green: 0.1, blue: 0.13, alpha: 1.0)
        resetScene()
    }

    public func configure(with cards: [DeckCard], speedMode: SessionSpeedMode) {
        self.allCards = cards
        self.speedMode = speedMode
        if view != nil {
            resetScene()
        }
    }

    private func resetScene() {
        removeAllChildren()
        bubbles.removeAll()
        selectedBubble = nil
        firstSelectionTime = nil
        wrongAttemptsSinceFirstSelection = 0
        lastUpdateTime = 0
        nextSpawnTime = nil
        pendingCards = allCards

        guard !pendingCards.isEmpty else { return }

        for _ in 0..<min(3, pendingCards.count) {
            spawnNextPair()
        }

        if !pendingCards.isEmpty {
            nextSpawnTime = CFAbsoluteTimeGetCurrent() + speedMode.spawnInterval
        }
    }

    private func spawnNextPair() {
        guard !pendingCards.isEmpty else { return }
        let card = pendingCards.removeFirst()
        let now = CFAbsoluteTimeGetCurrent()

        createBubble(for: card, side: .source, text: card.source_text, color: UIColor.systemOrange, spawnedAt: now)
        createBubble(for: card, side: .target, text: card.target_text, color: UIColor.systemTeal, spawnedAt: now)
    }

    private func createBubble(
        for card: DeckCard,
        side: BubbleSide,
        text: String,
        color: UIColor,
        spawnedAt: TimeInterval
    ) {
        let radius = radiusForText(text)
        let bubble = BubbleNode(
            cardId: card.id,
            side: side,
            text: text,
            radius: radius,
            fillColor: color,
            velocity: randomVelocity(),
            spawnedAt: spawnedAt
        )
        bubble.position = randomPosition(radius: radius)
        bubbles.append(bubble)
        addChild(bubble)
    }

    private func radiusForText(_ text: String) -> CGFloat {
        let count = CGFloat(text.trimmingCharacters(in: .whitespacesAndNewlines).count)
        return min(78, max(40, 36 + count * 1.25))
    }

    private func randomVelocity() -> CGVector {
        let speed = CGFloat.random(in: 75...130)
        let angle = CGFloat.random(in: 0...(2 * .pi))
        return CGVector(dx: cos(angle) * speed, dy: sin(angle) * speed)
    }

    private func randomPosition(radius: CGFloat) -> CGPoint {
        let xRange = radius...(size.width - radius)
        let yRange = (radius + 90)...(size.height - radius - 50)

        for _ in 0..<40 {
            let candidate = CGPoint(x: CGFloat.random(in: xRange), y: CGFloat.random(in: yRange))
            let hasOverlap = bubbles.contains { existing in
                existing.parent != nil && existing.position.distance(to: candidate) < (existing.radius + radius + 24)
            }
            if !hasOverlap {
                return candidate
            }
        }

        return CGPoint(x: CGFloat.random(in: xRange), y: CGFloat.random(in: yRange))
    }

    public override func update(_ currentTime: TimeInterval) {
        guard !allCards.isEmpty else { return }

        if lastUpdateTime == 0 {
            lastUpdateTime = currentTime
            return
        }

        let dt = CGFloat(min(currentTime - lastUpdateTime, 1.0 / 20.0))
        lastUpdateTime = currentTime
        let now = CFAbsoluteTimeGetCurrent()

        if let nextSpawnTime, now >= nextSpawnTime, !pendingCards.isEmpty {
            spawnNextPair()
            self.nextSpawnTime = pendingCards.isEmpty ? nil : now + speedMode.spawnInterval
        }

        for bubble in bubbles where bubble.parent != nil {
            if bubble !== selectedBubble {
                bubble.position.x += bubble.velocity.dx * dt
                bubble.position.y += bubble.velocity.dy * dt
                bounceIfNeeded(bubble)
            }

            if bubble !== selectedBubble, !bubble.isRemoving, now - bubble.spawnedAt >= speedMode.bubbleLifetime {
                expireBubble(bubble)
            }
        }
    }

    private func bounceIfNeeded(_ bubble: BubbleNode) {
        let minX = bubble.radius
        let maxX = size.width - bubble.radius
        let minY = bubble.radius + 50
        let maxY = size.height - bubble.radius - 30

        if bubble.position.x <= minX {
            bubble.position.x = minX
            bubble.velocity.dx = abs(bubble.velocity.dx)
        } else if bubble.position.x >= maxX {
            bubble.position.x = maxX
            bubble.velocity.dx = -abs(bubble.velocity.dx)
        }

        if bubble.position.y <= minY {
            bubble.position.y = minY
            bubble.velocity.dy = abs(bubble.velocity.dy)
        } else if bubble.position.y >= maxY {
            bubble.position.y = maxY
            bubble.velocity.dy = -abs(bubble.velocity.dy)
        }
    }

    private func expireBubble(_ bubble: BubbleNode) {
        bubble.isRemoving = true
        bubble.run(
            .sequence([
                .group([
                    .fadeOut(withDuration: 0.35),
                    .scale(to: 0.85, duration: 0.35)
                ]),
                .removeFromParent()
            ])
        )
        bubbles.removeAll { $0 === bubble }
        if selectedBubble === bubble {
            selectedBubble = nil
            firstSelectionTime = nil
            wrongAttemptsSinceFirstSelection = 0
        }
    }

    public override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        let location = touch.location(in: self)
        guard let tappedBubble = bubble(at: location) else { return }
        handleTap(on: tappedBubble)
    }

    private func bubble(at point: CGPoint) -> BubbleNode? {
        for node in nodes(at: point) {
            if let bubble = node as? BubbleNode {
                return bubble
            }
            if let parentBubble = node.parent as? BubbleNode {
                return parentBubble
            }
        }
        return nil
    }

    private func handleTap(on bubble: BubbleNode) {
        guard let first = selectedBubble else {
            selectedBubble = bubble
            firstSelectionTime = CFAbsoluteTimeGetCurrent()
            wrongAttemptsSinceFirstSelection = 0
            bubble.setSelected(true)
            return
        }

        if first === bubble {
            first.setSelected(false)
            selectedBubble = nil
            firstSelectionTime = nil
            wrongAttemptsSinceFirstSelection = 0
            return
        }

        bubble.setSelected(true)
        let isCorrectPair = first.cardId == bubble.cardId && first.side != bubble.side

        if isCorrectPair {
            let latencyMs = (CFAbsoluteTimeGetCurrent() - (firstSelectionTime ?? CFAbsoluteTimeGetCurrent())) * 1000.0
            let wrongAttempts = wrongAttemptsSinceFirstSelection
            let matchedCardId = bubble.cardId

            popAndRemove(first)
            popAndRemove(bubble)

            selectedBubble = nil
            firstSelectionTime = nil
            wrongAttemptsSinceFirstSelection = 0
            onMatch?(matchedCardId, latencyMs, wrongAttempts)
            return
        }

        wrongAttemptsSinceFirstSelection += 1
        playWrongPairAnimation(first: first, second: bubble)
        selectedBubble = nil
        firstSelectionTime = nil
        wrongAttemptsSinceFirstSelection = 0
    }

    private func playWrongPairAnimation(first: BubbleNode, second: BubbleNode) {
        let shake = SKAction.sequence([
            .moveBy(x: -6, y: 0, duration: 0.05),
            .moveBy(x: 12, y: 0, duration: 0.08),
            .moveBy(x: -6, y: 0, duration: 0.05)
        ])
        let pulse = SKAction.sequence([
            .run {
                first.pulseWrongState()
                second.pulseWrongState()
            },
            .wait(forDuration: 0.12),
            .run {
                first.restoreColor()
                second.restoreColor()
            }
        ])
        let clearSelection = SKAction.run {
            first.setSelected(false)
            second.setSelected(false)
        }
        run(.sequence([.group([shake, pulse]), clearSelection]))
    }

    private func popAndRemove(_ bubble: BubbleNode) {
        bubble.isRemoving = true
        bubble.run(
            .sequence([
                .group([
                    .scale(to: 1.18, duration: 0.14),
                    .fadeOut(withDuration: 0.14)
                ]),
                .removeFromParent()
            ])
        )
        bubbles.removeAll { $0 === bubble }
    }
}

private extension CGPoint {
    func distance(to point: CGPoint) -> CGFloat {
        let dx = x - point.x
        let dy = y - point.y
        return sqrt(dx * dx + dy * dy)
    }
}
