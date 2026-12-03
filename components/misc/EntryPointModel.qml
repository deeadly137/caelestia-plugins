import Quickshell

// A model over plugin entry points that keeps each delegate alive for as long as its entry point
// is still listed. Rows are `{ key, entryPoint }`; delegates bind `modelData.entryPoint`.
//
// A plain array model rebuilds every delegate whenever any plugin is enabled or disabled. That
// restarted unrelated services and widgets, and because the old delegates are only deleted after
// the new ones have loaded, an old instance's onUnload() could wipe the hooks its replacement had
// just registered (Taskbar+ lost `bar.position` when Launcher+ was enabled). A kept row receives
// the new, equal entry point, which EntryPointLoader ignores; a plugin that was replaced (same
// key, new manifest object) is reloaded by the loader itself, old object first.
ScriptModel {
    property var entryPoints: []

    objectProp: "key"
    values: Array.from(entryPoints).map(entryPoint => ({
                key: `${entryPoint.plugin?.id ?? ""}\n${entryPoint.source}\n${JSON.stringify(entryPoint.properties ?? {})}`,
                entryPoint
            }))
}
