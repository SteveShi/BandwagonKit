import Foundation

/// 构建带 POSIX 单引号转义的自定义终端 SSH 启动命令
public enum CustomTerminalCommandBuilder {
    public static let defaultPlaceholder = "open -a \"Warp\" --args ssh -p {port} {user}@{host}"

    /// 对单个值进行 POSIX 单引号安全转义
    public static func shellQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    /// 单趟扫描并将 `{host}`、`{port}`、`{user}` 替换为安全转义参数；空白模板返回 `nil`
    public static func buildCommand(
        template: String,
        host: String,
        port: Int,
        user: String
    ) -> String? {
        let trimmed = template.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let replacements: [String: String] = [
            "{host}": shellQuote(host),
            "{port}": shellQuote(String(port)),
            "{user}": shellQuote(user)
        ]

        var output = ""
        var index = trimmed.startIndex
        while index < trimmed.endIndex {
            var matched = false
            for (token, quoted) in replacements where trimmed[index...].hasPrefix(token) {
                output.append(quoted)
                index = trimmed.index(index, offsetBy: token.count)
                matched = true
                break
            }
            if !matched {
                output.append(trimmed[index])
                index = trimmed.index(after: index)
            }
        }
        return output
    }

    /// 根据用户选择的 `.app` 路径生成默认启动模板（转义双引号内的 shell 特殊字符）
    public static func suggestedTemplate(forApplicationURL url: URL) -> String {
        let rawName = url.deletingPathExtension().lastPathComponent
        let escapedName = rawName
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "$", with: "\\$")
            .replacingOccurrences(of: "`", with: "\\`")
        return "open -a \"\(escapedName)\" --args ssh -p {port} {user}@{host}"
    }
}
