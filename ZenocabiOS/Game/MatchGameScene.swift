import SpriteKit
import SwiftUI
import UIKit
import ZenocabCore

private enum BubbleSide {
    case source
    case target
}

private final class BubbleNode: SKShapeNode {
    private static let selectedStrokeColor = UIColor(red: 0.859, green: 0.973, blue: 0.506, alpha: 1.0)

    let cardId: String
    let side: BubbleSide
    let bubbleSize: CGSize
    var velocity: CGVector
    var spawnedAt: TimeInterval
    var isRemoving = false

    private let baseFillColor: UIColor
    private let labelNode: SKLabelNode

    init(
        cardId: String,
        side: BubbleSide,
        text: String,
        bubbleSize: CGSize,
        fillColor: UIColor,
        velocity: CGVector,
        spawnedAt: TimeInterval
    ) {
        self.cardId = cardId
        self.side = side
        self.bubbleSize = bubbleSize
        self.velocity = velocity
        self.spawnedAt = spawnedAt
        self.baseFillColor = fillColor
        self.labelNode = SKLabelNode()
        super.init()

        path = CGPath(
            roundedRect: CGRect(
                x: -bubbleSize.width / 2,
                y: -bubbleSize.height / 2,
                width: bubbleSize.width,
                height: bubbleSize.height
            ),
            cornerWidth: min(20, bubbleSize.height * 0.42),
            cornerHeight: min(20, bubbleSize.height * 0.42),
            transform: nil
        )
        self.fillColor = fillColor
        strokeColor = UIColor.white.withAlphaComponent(0.9)
        lineWidth = 2.0
        lineJoin = .round
        lineCap = .round
        isAntialiased = true
        name = "bubble"
        zPosition = 10

        let labelFontSize = BubbleNode.labelFontSize(for: text, bubbleSize: bubbleSize)
        labelNode.attributedText = NSAttributedString(
            string: BubbleNode.displayText(text),
            attributes: [
                .font: UIFont.systemFont(ofSize: labelFontSize, weight: .medium),
                .foregroundColor: BubbleNode.preferredLabelColor(for: fillColor)
            ]
        )
        labelNode.verticalAlignmentMode = .center
        labelNode.horizontalAlignmentMode = .center
        labelNode.numberOfLines = 1
        labelNode.preferredMaxLayoutWidth = bubbleSize.width - 24
        labelNode.position = CGPoint(x: 0, y: -bubbleSize.height * 0.05)
        addChild(labelNode)
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setSelected(_ selected: Bool) {
        lineWidth = selected ? 6.0 : 2.0
        strokeColor = selected ? Self.selectedStrokeColor : UIColor.white.withAlphaComponent(0.9)
        zPosition = selected ? 60 : 10
    }

    func pulseWrongState() {
        fillColor = UIColor(red: 0.886, green: 0.388, blue: 0.557, alpha: 1.0)
    }

    func restoreColor() {
        fillColor = baseFillColor
    }

    private static func displayText(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > 36 else { return trimmed }
        let idx = trimmed.index(trimmed.startIndex, offsetBy: 36)
        return "\(trimmed[..<idx])…"
    }

    private static func labelFontSize(for text: String, bubbleSize: CGSize) -> CGFloat {
        let characterCount = text.trimmingCharacters(in: .whitespacesAndNewlines).count
        let baseSize = bubbleSize.height * 0.32

        switch characterCount {
        case 0...14:
            return min(19, max(15, baseSize))
        case 15...22:
            return min(18, max(14, baseSize - 1))
        default:
            return min(17, max(13, baseSize - 2))
        }
    }

    private static func preferredLabelColor(for color: UIColor) -> UIColor {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        color.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        let brightness = (red * 299 + green * 587 + blue * 114) / 1000
        return brightness > 0.7
            ? UIColor(red: 0.141, green: 0.145, blue: 0.161, alpha: 1.0)
            : UIColor(red: 0.968, green: 0.968, blue: 0.968, alpha: 1.0)
    }
}

public class MatchGameScene: SKScene {
    public var onMatch: ((String, Double, Int) -> Void)?

    private var allCards: [DeckCard] = []
    private var pendingCards: [DeckCard] = []
    private var speedMode: SessionSpeedMode = .easy
    private var bubbles: [BubbleNode] = []
    private var selectedBubble: BubbleNode?
    private var firstSelectionTime: CFAbsoluteTime?
    private var wrongAttemptsSinceFirstSelection = 0
    private var lastUpdateTime: TimeInterval = 0
    private var nextSpawnTime: TimeInterval?
    private let topReservedSpace: CGFloat = 132

    public override func didMove(to view: SKView) {
        backgroundColor = SKColor(red: 0.141, green: 0.145, blue: 0.161, alpha: 1.0)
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

        createBubble(for: card, side: .source, text: card.source_text, color: UIColor(red: 0.251, green: 0.608, blue: 0.925, alpha: 1.0), spawnedAt: now)
        createBubble(for: card, side: .target, text: card.target_text, color: UIColor(red: 0.855, green: 0.836, blue: 0.992, alpha: 1.0), spawnedAt: now)
    }

    private func createBubble(
        for card: DeckCard,
        side: BubbleSide,
        text: String,
        color: UIColor,
        spawnedAt: TimeInterval
    ) {
        let bubbleSize = bubbleSize(for: text)
        let bubble = BubbleNode(
            cardId: card.id,
            side: side,
            text: text,
            bubbleSize: bubbleSize,
            fillColor: color,
            velocity: randomVelocity(),
            spawnedAt: spawnedAt
        )
        bubble.position = randomPosition(for: bubbleSize)
        bubbles.append(bubble)
        addChild(bubble)
    }

    private func bubbleSize(for text: String) -> CGSize {
        let trimmedCount = CGFloat(text.trimmingCharacters(in: .whitespacesAndNewlines).count)
        let width = min(300, max(110, 86 + trimmedCount * 7.2))
        return CGSize(width: width, height: 58)
    }

    private func randomVelocity() -> CGVector {
        let speed = CGFloat.random(in: speedMode.movementSpeedRange)
        let angle = CGFloat.random(in: 0...(2 * .pi))
        return CGVector(dx: cos(angle) * speed, dy: sin(angle) * speed)
    }

    private func randomPosition(for bubbleSize: CGSize) -> CGPoint {
        let halfWidth = bubbleSize.width / 2
        let halfHeight = bubbleSize.height / 2
        let xRange = halfWidth...(size.width - halfWidth)
        let yRange = (halfHeight + 50)...(size.height - halfHeight - topReservedSpace)

        for _ in 0..<40 {
            let candidate = CGPoint(x: CGFloat.random(in: xRange), y: CGFloat.random(in: yRange))
            let candidateFrame = CGRect(
                x: candidate.x - halfWidth - 16,
                y: candidate.y - halfHeight - 16,
                width: bubbleSize.width + 32,
                height: bubbleSize.height + 32
            )
            let hasOverlap = bubbles.contains { existing in
                existing.parent != nil && existing.frame.insetBy(dx: -16, dy: -16).intersects(candidateFrame)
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
        let halfWidth = bubble.bubbleSize.width / 2
        let halfHeight = bubble.bubbleSize.height / 2
        let minX = halfWidth
        let maxX = size.width - halfWidth
        let minY = halfHeight + 30
        let maxY = size.height - halfHeight - topReservedSpace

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
                    .scaleX(to: 0.92, y: 0.92, duration: 0.35)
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
                    .scaleX(to: 1.08, y: 1.08, duration: 0.14),
                    .fadeOut(withDuration: 0.14)
                ]),
                .removeFromParent()
            ])
        )
        bubbles.removeAll { $0 === bubble }
    }
}
