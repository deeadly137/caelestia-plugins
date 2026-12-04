import Caelestia.Plugins

SettingsObject {
    // Sidebar tabs
    property bool showNews: true
    property string initialSidebarTab: "notifications"

    // AI assistant providers. These live here instead of the shell config so the whole feature
    // disappears when the plugin is disabled.
    property bool aiEnableOllama: true
    property string aiOllamaUrl: "http://localhost:11434"
    property string aiDefaultOllamaModel: "llama3"

    property bool aiEnableOpenRouter: false
    property string aiOpenRouterUrl: "https://openrouter.ai/api/v1"
    property string aiOpenRouterApiKey: ""
    property string aiOpenRouterModel: "openrouter/auto"

    property bool aiEnableOpenClaw: false
    property string aiOpenClawUrl: "http://127.0.0.1:18789"
    property string aiOpenClawToken: ""
    property string aiOpenClawModel: "openclaw/default"

    // Off asks reasoning models to answer without thinking first (Ollama `think: false`, OpenRouter
    // `reasoning.enabled: false`); much faster on models such as qwen3 or deepseek-r1
    property bool aiThinking: true

    property bool aiEnableCelestialMode: false
    property string aiActiveProvider: "ollama"
    property var aiRecentModels: []
    property string aiOllamaHistoryJson: "[]"

    SettingMeta on showNews {
        label: "News tab"
        description: "Show the Arch Linux news feed next to the notifications."
        inputType: SettingMeta.Switch
    }

    SettingMeta on initialSidebarTab {
        label: "Sidebar opens on"
        description: "Tab selected when the sidebar is opened."
        inputType: SettingMeta.SplitButton
        options: ["notifications", "ai", "news"]
        optionIcons: ["notifications", "smart_toy", "newspaper"]
    }

    SettingMeta on aiThinking {
        label: "Thinking"
        description: "Let reasoning models think before they answer (Ollama and OpenRouter). Off is much faster; some models always think. Also /think on or /think off in the chat."
        icon: "psychology"
        inputType: SettingMeta.Switch
    }

    SettingMeta on aiEnableOllama {
        label: "Ollama"
        description: "Use a local or remote Ollama server."
        inputType: SettingMeta.Switch
    }

    SettingMeta on aiOllamaUrl {
        label: "Ollama server"
        inputType: SettingMeta.TextField
    }

    SettingMeta on aiDefaultOllamaModel {
        label: "Ollama model"
        inputType: SettingMeta.TextField
    }

    SettingMeta on aiEnableOpenRouter {
        label: "OpenRouter"
        description: "Use OpenRouter's cloud API."
        inputType: SettingMeta.Switch
    }

    SettingMeta on aiOpenRouterUrl {
        label: "OpenRouter URL"
        inputType: SettingMeta.TextField
    }

    SettingMeta on aiOpenRouterApiKey {
        label: "OpenRouter API key"
        inputType: SettingMeta.TextField
    }

    SettingMeta on aiOpenRouterModel {
        label: "OpenRouter model"
        inputType: SettingMeta.TextField
    }

    SettingMeta on aiEnableOpenClaw {
        label: "OpenClaw"
        description: "Use a self-hosted OpenClaw gateway."
        inputType: SettingMeta.Switch
    }

    SettingMeta on aiOpenClawUrl {
        label: "OpenClaw URL"
        inputType: SettingMeta.TextField
    }

    SettingMeta on aiOpenClawToken {
        label: "OpenClaw token"
        inputType: SettingMeta.TextField
    }

    SettingMeta on aiOpenClawModel {
        label: "OpenClaw model"
        inputType: SettingMeta.TextField
    }

    SettingMeta on aiEnableCelestialMode {
        label: "Celestial mode"
        description: "Let the assistant search the web. Requires python-playwright."
        inputType: SettingMeta.Switch
    }
}
