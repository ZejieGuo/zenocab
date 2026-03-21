import SpriteKit
import UIKit

public class MatchGameScene: SKScene, SKPhysicsContactDelegate {
    
    public var onMatch: ((String, Double, Int) -> Void)?
    
    // Track spawn times to feed into FSRS Latency
    private var spawnTimes: [String: CFAbsoluteTime] = [:]
    
    // E.g., cards fetched from lowest R scores
    public var activeWords: [(word: String, definition: String)] = []
    
    public override func didMove(to view: SKView) {
        backgroundColor = SKColor(white: 0.95, alpha: 1.0)
        physicsWorld.gravity = CGVector(dx: 0, dy: -2.0)
        physicsWorld.contactDelegate = self
        
        spawnDefinitions()
        startDroppingWords()
    }
    
    private func spawnDefinitions() {
        // In a real implementation, definitions sit at the bottom acting as "receptacles"
        let defWidth = size.width / CGFloat(activeWords.count)
        
        for (index, item) in activeWords.enumerated() {
            let defLabel = SKLabelNode(text: item.definition)
            defLabel.fontSize = 18
            defLabel.fontColor = .darkGray
            defLabel.position = CGPoint(x: (CGFloat(index) * defWidth) + (defWidth / 2), y: 80)
            defLabel.name = "def_\(item.word)"
            
            // Add static physics body so words can collide into definitions
            let body = SKPhysicsBody(rectangleOf: defLabel.frame.size)
            body.isDynamic = false
            body.categoryBitMask = 2
            body.contactTestBitMask = 1
            defLabel.physicsBody = body
            
            addChild(defLabel)
        }
    }
    
    private func startDroppingWords() {
        let wait = SKAction.wait(forDuration: 2.0)
        let spawn = SKAction.run { [weak self] in
            self?.spawnRandomWord()
        }
        let seq = SKAction.sequence([wait, spawn])
        run(SKAction.repeatForever(seq))
    }
    
    private func spawnRandomWord() {
        guard let item = activeWords.randomElement() else { return }
        
        let wordNode = SKLabelNode(text: item.word)
        wordNode.fontSize = 24
        wordNode.fontColor = .black
        wordNode.position = CGPoint(x: CGFloat.random(in: 40...(size.width - 40)), y: size.height)
        wordNode.name = "word_\(item.word)"
        
        let body = SKPhysicsBody(circleOfRadius: 30)
        body.isDynamic = true
        body.categoryBitMask = 1
        body.contactTestBitMask = 2
        wordNode.physicsBody = body
        
        addChild(wordNode)
        
        // Track the exact millisecond this word appeared for the FSRS grading algorithm
        spawnTimes[item.word] = CFAbsoluteTimeGetCurrent()
    }
    
    // User dragging words
    private var draggingNode: SKNode?
    
    public override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        let location = touch.location(in: self)
        
        let touchedNodes = nodes(at: location)
        if let wordNode = touchedNodes.first(where: { $0.name?.starts(with: "word_") == true }) {
            draggingNode = wordNode
            wordNode.physicsBody?.isDynamic = false
        }
    }
    
    public override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first, let node = draggingNode else { return }
        let location = touch.location(in: self)
        node.position = location
    }
    
    public override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        draggingNode?.physicsBody?.isDynamic = true
        draggingNode = nil
    }
    
    // Collision detection
    public func didBegin(_ contact: SKPhysicsContact) {
        let nodeA = contact.bodyA.node
        let nodeB = contact.bodyB.node
        
        handleCollision(node1: nodeA, node2: nodeB)
    }
    
    private func handleCollision(node1: SKNode?, node2: SKNode?) {
        guard let name1 = node1?.name, let name2 = node2?.name else { return }
        
        let isMatch = (name1.hasPrefix("word_") && name2 == "def_\(name1.dropFirst(5))") ||
                      (name2.hasPrefix("word_") && name1 == "def_\(name2.dropFirst(5))")
        
        if isMatch {
            let matchedWord = String(name1.hasPrefix("word_") ? name1.dropFirst(5) : name2.dropFirst(5))
            node1?.removeFromParent()
            
            // Calculate Latency for FSRS implicit grade
            if let spawnTime = spawnTimes[matchedWord] {
                let latencyMs = (CFAbsoluteTimeGetCurrent() - spawnTime) * 1000.0
                onMatch?(matchedWord, latencyMs, 0)
                spawnTimes.removeValue(forKey: matchedWord)
            }
        }
    }
}
