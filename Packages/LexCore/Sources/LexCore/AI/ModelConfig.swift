import Foundation

/// Model IDs and API constants (tech-facts §2). The only place a model name is spelled.
public enum ModelConfig {
    public static func model(for tier: ModelTier) -> String {
        switch tier {
        case .main: "claude-sonnet-5"
        }
    }

    static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!
    static let apiVersion = "2023-06-01"
    static let timeout: TimeInterval = 60

    /// DeepSeek (ADR-0003, opt-in): OpenAI-style chat completions in JSON mode, thinking off.
    static let deepSeekModel = "deepseek-flash"
    static let deepSeekEndpoint = URL(string: "https://api.deepseek.com/chat/completions")!
}
