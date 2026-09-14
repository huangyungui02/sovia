import Foundation

struct SessionPrompt {
    let eyebrow: String
    let question: String
    let context: String
    let options: [String]

    static let firstPrinciples = SessionPrompt(
        eyebrow: "The real question",
        question: "What are you really afraid of?",
        context: "You mentioned you're torn between going back to a stable job or continuing to build your own product.\n\nWhat feels most true right now?",
        options: [
            "I'm mainly worried about money",
            "I'm afraid I'll regret not trying",
            "I'm not sure what I really want"
        ]
    )
}
