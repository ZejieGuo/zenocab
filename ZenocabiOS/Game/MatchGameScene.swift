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
    private let baseFillColor: UIColor

    private let labelNode: SKLabelNode

    init(cardId: String, side: BubbleSide, text: String, radius: CGFloat, fillColor: UIColor, velocity: CGVector) {
        self.cardId = cardId
        self.side = side
        self.radius = radius
        self.velocity = velocity
        self.baseFillColor = fillColor
        self.labelNode = SKLabelNode(text: BubbleNode.displayText(text))
        super.init()

        path = CGPath(ellipseIn: CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2), transform: nil)
        self.fillColor = fillColor
        strokeColor = .white
        lineWidth = 2.0
        isAntialiased = true
        name = "bubble"
        zPosition = 10

        labelNode.fontSize = 14
        labelNode.fontColor = .white
        labelNode.verticalAlignmentMode = .center
        labelNode.horizontalAlignmentMode = .center
        labelNode.numberOfLines = 2
        labelNode.preferredMaxLayoutWidth = radius * 1.5
        addChild(labelNode)
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setSelected(_ selected: Bool) {
        lineWidth = selected ? 6.0 : 2.0
        strokeColor = selected ? .yellow : .white
        zPosition = selected ? 50 : 10
    }

    func flashError() {
        fillColor = .systemRed
    }

    func restoreColor() {
        fillColor = baseFillColor
    }

    private static func displayText(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > 18 else { return trimmed }
        let idx = trimmed.index(trimmed.startIndex, offsetBy: 18)
        return "\(trimmed[..<idx])…"
    }
}

public class MatchGameScene: SKScene {
    public var onMatch: ((String, Double, Int) -> Void)?

    private var cards: [DeckCard] = []
    private var bubbles: [BubbleNode] = []
    private var selectedBubble: BubbleNode?
    private var firstSelectionTime: CFAbsoluteTime?
    private var wrongAttemptsSinceFirstSelection = 0
    private var lastUpdateTime: TimeInterval = 0

    public override func didMove(to view: SKView) {
        backgroundColor = SKColor(white: 0.09, alpha: 1.0)
        resetScene()
    }

    public func configure(with cards: [DeckCard]) {
        self.cards = cards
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

        guard !cards.isEmpty else { return }
        spawnBubbles()
    }

    private func spawnBubbles() {
        let radius: CGFloat = max(40, min(58, size.width * 0.09))
        for card in cards {
            createBubble(for: card, side: .source, text: card.source_text, radius: radius, color: UIColor.systemOrange)
            createBubble(for: card, side: .target, text: card.target_text, radius: radius, color: UIColor.systemTeal)
        }
    }

    private func createBubble(for card: DeckCard, side: BubbleSide, text: String, radius: CGFloat, color: UIColor) {
        let velocity = randomVelocity()
        let bubble = BubbleNode(cardId: card.id, side: side, text: text, radius: radius, fillColor: color, velocity: velocity)
        bubble.position = randomPosition(radius: radius)
        bubbles.append(bubble)
        addChild(bubble)
    }

    private func randomVelocity() -> CGVector {
        let speed = CGFloat.random(in: 80...140)
        let angle = CGFloat.random(in: 0...(2 * .pi))
        return CGVector(dx: cos(angle) * speed, dy: sin(angle) * speed)
    }

    private func randomPosition(radius: CGFloat) -> CGPoint {
        let xRange = radius...(size.width - radius)
        let yRange = (radius + 80)...(size.height - radius - 40)

        for _ in 0..<30 {
            let candidate = CGPoint(x: CGFloat.random(in: xRange), y: CGFloat.random(in: yRange))
            let hasOverlap = bubbles.contains { existing in
                existing.position.distance(to: candidate) < (existing.radius + radius + 16)
            }
            if !hasOverlap {
                return candidate
            }
        }
        return CGPoint(x: CGFloat.random(in: xRange), y: CGFloat.random(in: yRange))
    }

    public override func update(_ currentTime: TimeInterval) {
        guard !bubbles.isEmpty else { return }
        if lastUpdateTime == 0 {
            lastUpdateTime = currentTime
            return
        }

        let dt = CGFloat(min(currentTime - lastUpdateTime, 1.0 / 20.0))
        lastUpdateTime = currentTime

        for bubble in bubbles where bubble.parent != nil {
            if selectedBubble === bubble {
                continue
            }

            bubble.position.x += bubble.velocity.dx * dt
            bubble.position.y += bubble.velocity.dy * dt
            bounceIfNeeded(bubble)
        }
    }

    private func bounceIfNeeded(_ bubble: BubbleNode) {
        let minX = bubble.radius
        let maxX = size.width - bubble.radius
        let minY = bubble.radius + 40
        let maxY = size.height - bubble.radius - 20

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
            let latencyMs = ((CFAbsoluteTimeGetCurrent() - (firstSelectionTime ?? CFAbsoluteTimeGetCurrent())) * 1000.0)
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
        let shakeLeft = SKAction.moveBy(x: -8, y: 0, duration: 0.05)
        let shakeRight = SKAction.moveBy(x: 16, y: 0, duration: 0.1)
        let shakeReset = SKAction.moveBy(x: -8, y: 0, duration: 0.05)
        let shake = SKAction.sequence([shakeLeft, shakeRight, shakeReset])
        let flashRed = SKAction.sequence([
            .run { first.flashError(); second.flashError() },
            .wait(forDuration: 0.12),
            .run { first.restoreColor(); second.restoreColor() }
        ])
        let clearSelection = SKAction.run {
            first.setSelected(false)
            second.setSelected(false)
        }
        run(.sequence([.group([shake, flashRed]), clearSelection]))
    }

    private func popAndRemove(_ bubble: BubbleNode) {
        let pop = SKAction.group([
            SKAction.scale(to: 1.35, duration: 0.14),
            SKAction.fadeOut(withDuration: 0.14)
        ])
        bubble.run(.sequence([pop, .removeFromParent()]))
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
