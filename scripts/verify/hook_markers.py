"""Strings in optimized WieldVerify and additional forbidden release markers."""
import harness

MARKERS = [
    "AgentsLifecycleProbe", "agents-disconnect", "Expected temporary client home",
    "DesktopRegressionProbe", "WIELD_VERIFY_MCP_LIVE",
    "WIELD_VERIFY_DIR", harness.DEFAULTS_DOMAIN, "select-connection", "--verify-voice-audio",
    "--verify-voice-ui", "--verify-about-window", "verify-grounding", "voice_integration", "verify-guide-overlay",
    "--verify-activity-ui", "ActivityUIProbe", "verify-activity-recording",
    "voice-transcript", "VoiceFixture", "VoiceIntegrationProbe", "AgentsSettingsProbe", "SettingsWindowProbe",
    '{"jsonrpc":"2.0","id":1,"method":"initialize"',  # The optimizer can omit the probe's type name.
]
# Swift can encode short literals inline. They are forbidden in the release too,
# but only the longer command and type names reliably appear in strings output.
EXCLUDED = MARKERS + [
    "AppDelegate+TestHooks", "AgentHandshakeProbe", "voice-press", "voice-release", "voice-state", "voice-lock",
    "ActivityKeyboardProbe", "verify-activity-keyboard",
]
