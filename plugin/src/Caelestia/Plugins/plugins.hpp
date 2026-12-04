#pragma once

#include <qfilesystemwatcher.h>
#include <qhash.h>
#include <qlist.h>
#include <qobject.h>
#include <qpointer.h>
#include <qqmlengine.h>
#include <qqmlintegration.h>
#include <qqmlparserstatus.h>
#include <qstringlist.h>
#include <qtimer.h>
#include <qvariant.h>

#include <optional>

#include "pluginmanifest.hpp"
#include "pluginmodule.hpp"

class QProcess;

namespace caelestia::plugins {

class PluginUrlInterceptor;

// Discovers plugins on disk, parses their manifests and exposes their entry points.
// Backed by a single ~/.config/caelestia/plugins.json holding enabled + path + settings.
//
// Also owns hot reloading: it seals every plugin directory, registers each plugin's QML module,
// and hands out the generation numbers that make a re-registration visible to a running engine.
class Plugins : public QObject, public QQmlParserStatus {
    Q_OBJECT
    QML_NAMED_ELEMENT(PluginsBase)
    Q_INTERFACES(QQmlParserStatus)

    Q_PROPERTY(QString shellVersion READ shellVersion CONSTANT)
    Q_PROPERTY(int pluginApi READ pluginApi CONSTANT)
    Q_PROPERTY(QVariantList plugins READ plugins NOTIFY pluginsChanged)
    Q_PROPERTY(QVariantList loadedPlugins READ loadedPlugins NOTIFY loadedPluginsChanged)
    Q_PROPERTY(QVariantList conflictingPlugins READ conflictingPlugins NOTIFY conflictingPluginsChanged)
    Q_PROPERTY(QStringList enabled READ enabled WRITE setEnabled NOTIFY enabledChanged)
    // Install plugin updates without asking (`autoUpdate` in plugins.json). The shell's
    // PluginUpdates daemon acts on it; off by default.
    Q_PROPERTY(bool autoUpdate READ autoUpdate WRITE setAutoUpdate NOTIFY autoUpdateChanged)

    // Plugin installation/removal. Installs go into the managed data directory and are
    // asynchronous; removal is synchronous and only applies to plugins in a managed directory.
    Q_PROPERTY(bool installing READ installing NOTIFY installingChanged)
    Q_PROPERTY(QString installingPlugin READ installingPlugin NOTIFY installingPluginChanged)
    Q_PROPERTY(QString installError READ installError NOTIFY installErrorChanged)
    Q_PROPERTY(QString removeError READ removeError NOTIFY removeErrorChanged)

    // Bumped whenever the flattened entry point set could have changed: a plugin appearing or
    // disappearing, its validity or enabled state flipping, or its manifest declaring different
    // entry points. Exists because manifests are now reused across a rescan, so the plugin list
    // itself can stay identical while its contents change.
    Q_PROPERTY(int entryPointsRevision READ entryPointsRevision NOTIFY entryPointsRevisionChanged)

    // Counters for the last discovery/reload pass: what triggered it, which plugins it scanned and
    // how many files it had to read versus reuse. Debugging aid for the hot reload path, and the
    // measurement the "an edit only rescans its own plugin" rule is checked against.
    Q_PROPERTY(QVariantMap scanStats READ scanStats NOTIFY scanStatsChanged)

public:
    explicit Plugins(QObject* parent = nullptr);
    ~Plugins() override;

    Q_DISABLE_COPY_MOVE(Plugins)

    void classBegin() override;

    // Discovery waits for this, because sealing plugin directories needs the engine and nothing
    // can look up a plugin qmldir before the singleton that finds the plugins exists.
    void componentComplete() override;

    [[nodiscard]] QString shellVersion() const;
    [[nodiscard]] int pluginApi() const;

    [[nodiscard]] QVariantList plugins() const;

    // The subset of plugins that are valid and enabled, i.e. the ones actually running.
    [[nodiscard]] QVariantList loadedPlugins() const;

    // Every plugin caught in an id clash, both sides of it: a contested id invalidates all of the
    // plugins declaring it rather than letting search order pick a winner.
    [[nodiscard]] QVariantList conflictingPlugins() const;

    [[nodiscard]] QStringList enabled() const;
    void setEnabled(const QStringList& enabled);
    [[nodiscard]] bool autoUpdate() const;
    void setAutoUpdate(bool autoUpdate);

    [[nodiscard]] int entryPointsRevision() const;

    [[nodiscard]] QVariantMap scanStats() const;

    [[nodiscard]] bool installing() const;
    [[nodiscard]] QString installingPlugin() const;
    [[nodiscard]] QString installError() const;
    [[nodiscard]] QString removeError() const;

    // Flattened entry points of the given type across all enabled + valid plugins. Served from a
    // cache that is rebuilt whenever entryPointsRevision moves, since every bar section, popout
    // and Nexus panel asks for its own type on each change.
    Q_INVOKABLE QList<EntryPoint> __entryPoints(caelestia::plugins::EntryPointType::Type type) const;

    Q_INVOKABLE void setPluginEnabled(const QString& pluginId, bool enabled);
    Q_INVOKABLE void reload();

    // Re-reads one plugin's manifest and forces a fresh generation for it, without touching the
    // rest. No-op for unknown ids.
    Q_INVOKABLE void reloadPlugin(const QString& pluginId);

    // Clones `repo` into the managed plugin data directory. `path` selects a subdirectory for
    // repositories that contain more than one plugin. `pluginId` is used for the target directory
    // name and progress reporting.
    Q_INVOKABLE void installPlugin(const QString& repo, const QString& path = {}, const QString& pluginId = {});
    // Replaces an installed plugin with the repository's current version, keeping its settings and
    // enabled state. The new copy is validated before the old one is touched, and restored on failure.
    Q_INVOKABLE void updatePlugin(const QString& repo, const QString& path, const QString& pluginId);
    // <0, 0 or >0 like strcmp, for plugin versions ("1.2.0", "v2").
    Q_INVOKABLE static int compareVersions(const QString& a, const QString& b);

    // Aborts an in-flight clone. Safe to call when nothing is being installed.
    Q_INVOKABLE void cancelInstall();

    // Deletes a plugin's directory, but only when it lives in one of the shell-managed plugin
    // roots. Workspace checkouts added through CAELESTIA_PLUGIN_PATH are never removed.
    Q_INVOKABLE bool removePlugin(const QString& pluginId);

    Q_INVOKABLE bool isManaged(const QString& pluginId) const;

    // Why a manifest fetched by the plugin browser cannot be installed here (bad id, newer plugin
    // API, unmet `requires`), or an empty string. Same rules as discovery uses.
    Q_INVOKABLE static QString compatibilityError(const QVariantMap& manifest);

signals:
    void pluginsChanged();
    void loadedPluginsChanged();
    void conflictingPluginsChanged();
    void enabledChanged();
    void autoUpdateChanged();
    void entryPointsRevisionChanged();
    void scanStatsChanged();
    void installingChanged();
    void installingPluginChanged();
    void installErrorChanged();
    void removeErrorChanged();

    // `update` tells an update apart from a fresh install.
    void installFinished(const QString& pluginId, bool success, const QString& message, bool update);
    void pluginRemoved(const QString& pluginId, bool success, const QString& message);

    // Emitted after a discovery/reload pass finishes populating the plugin list.
    void loaded();

private:
    // Everything about a plugin directory that has to outlive a single rescan. Manifests are
    // reused where they can be, but the generation has to survive even their recreation: it is
    // what keeps every registration's URL distinct, and a counter living on the manifest would
    // reset and hand back a URL whose compiled unit is already cached, so edits would quietly
    // stop taking effect.
    struct PluginRecord {
        PluginManifest* manifest = nullptr;
        PluginModule module;
        int generation = 0;

        // The module's fingerprint plus the manifest fields a reload depends on
        QByteArray fingerprint;

        // Per-file mtime/size/hash stamps for this plugin, kept across rescans and module
        // recreation so an untouched file is only stat'ed.
        PluginModuleStamps stamps;
    };

    // What one pass did, for the counters and the perf log.
    struct ScanCounters {
        int manifestsReparsed = 0;
        int modulesScanned = 0;
        int filesRead = 0;
        int filesReused = 0;
        int generationsBumped = 0;

        // Ids, not dirs, because these end up in the log and next to the plugin in the UI
        QStringList scanned;
        QStringList reloaded;

        // Per plugin file counts, as `id: read/reused`, so a partial pass can be checked against
        // the rule that the untouched plugins cost nothing.
        QStringList details;
    };

    void loadConfig();
    void saveConfig();
    void startInstall(const QString& repo, const QString& path, const QString& pluginId, bool update);

    // Copies values from the plugins a manifest says it replaces (`migrateSettingsFrom`) into every
    // setting the plugin has not saved yet. Returns whether anything was copied.
    bool migrateSettings(const PluginManifest* manifest);

    [[nodiscard]] PluginManifest* manifestForId(const QString& pluginId) const;
    [[nodiscard]] bool isManagedDir(const QString& dir) const;
    void finishInstall(bool success, const QString& message);
    // git arguments with the transport allow-list in front
    [[nodiscard]] static QStringList gitArguments(const QStringList& command);

    // `force` reloads every plugin even if nothing about it changed, which is what an explicit
    // reload() asks for. `dirty` limits the pass to the plugins whose files the watcher reported
    // changed; empty means every plugin. Watch driven rescans leave `force` false so an unrelated
    // edit costs nothing.
    void rescan(bool force = false, const QSet<QString>& dirty = {}, const QString& trigger = {});

    // Rescans the tree of every plugin in `dirty` (all of them when it is empty or `force` is
    // set), refreshes its warnings, and bumps the generation of each one whose fingerprint moved.
    // A plugin that is invalid or disabled has its record cleared instead, so it is neither
    // registered nor watched until it comes back.
    void updateModules(bool force = false, const QSet<QString>& dirty = {}, ScanCounters* counters = nullptr,
        const QSet<QString>& changed = {});

    void onWatchEvent(const QString& path);

    // Diffs the desired watch set against the watcher's current one instead of re-adding every
    // path. Also rebuilds the event-owner map used to attribute a path to a plugin.
    void updateWatches();
    [[nodiscard]] QStringList searchRoots() const;

    // The plugin directory a watched path belongs to, empty for config/search-root paths.
    [[nodiscard]] QString ownerForWatchPath(const QString& path) const;

    // The config file's current bytes. Nullopt when the file is missing or cannot be read, which
    // is different from an empty file and must not be mistaken for one of our own writes.
    [[nodiscard]] std::optional<QByteArray> readConfig() const;

    // Coalesced so a manifest reparse that moves several fields rebuilds the plugin list once.
    void notifyMetadataChanged();

    // Directories holding a manifest.json, in search order
    [[nodiscard]] QStringList discoverPluginDirs() const;
    [[nodiscard]] QList<PluginManifest*> loadedManifests() const;
    void bumpEntryPointsRevision();

    // Fills the per type lists from the current plugin set. Cheap, but not worth repeating for
    // every region: the revision it was built at is remembered next to it.
    void rebuildEntryPointCache() const;

    QString m_configPath;
    QFileSystemWatcher* m_watcher;
    QTimer* m_saveTimer;
    QTimer* m_reloadTimer;

    // The config bytes as last read from or written to disk, i.e. what the file is believed to
    // hold. Lets a watcher event be attributed by content: equal means the write was ours and
    // there is nothing to reload, and it doubles as the check that skips a no-op write.
    QByteArray m_configOnDisk;

    QPointer<QQmlEngine> m_engine;
    PluginUrlInterceptor* m_interceptor = nullptr;

    QStringList m_enabled;
    bool m_autoUpdate = false;
    QStringList m_extraPaths;
    QVariantMap m_settings;
    QList<PluginManifest*> m_plugins;
    QList<PluginManifest*> m_conflictingPlugins;

    // Records keyed by their directory, which is their stable identity across a rescan.
    // The id cannot be used: it changes when the author edits name/author in the manifest.
    QHash<QString, PluginRecord> m_records;
    int m_entryPointsRevision = 0;

    // Entry points of each type, valid at m_entryPointCacheRevision. Mutable because the getter
    // is const while the cache is a lazily filled detail.
    mutable QHash<int, QList<EntryPoint>> m_entryPointsByType;
    mutable int m_entryPointCacheRevision = -1;

    // Every type name ever registered, per module URI. Never cleared: Qt cannot unregister a type,
    // so this is the only record of what is still resolvable after a file is removed or renamed.
    // Also survives the plugin being uninstalled, which is what makes a reinstall comparable.
    QHash<QString, QSet<QString>> m_registeredTypes;

    QVariantMap m_scanStats;

    // Watcher bookkeeping: which plugin owns each watched path, and what the current events asked
    // for. The reload timer coalesces a burst (one save can touch several paths) into one pass.
    QHash<QString, QString> m_watchOwners;
    QSet<QString> m_dirtyDirs;

    // Files the watcher named since the last pass. They are always read again: mtime plus size
    // cannot tell two saves in the same millisecond apart.
    QSet<QString> m_changedFiles;
    bool m_configDirty = false;
    bool m_discoveryDirty = false;

    QProcess* m_installProcess = nullptr;
    QTimer* m_installTimeout;
    bool m_installing = false;
    QString m_installingPlugin;
    QString m_installError;
    QString m_removeError;
    QString m_installTemp;
    QString m_installTarget;
    QString m_installSubpath;
    QString m_installExpectedId;
    bool m_installIsUpdate = false;
    // A plugin in a subdirectory is cloned without file contents first; this second step checks
    // out (and so downloads) only that directory
    bool m_installCheckoutPending = false;
    bool m_metadataNotifyQueued = false;

    // Shared by every plugin. All it has to do is keep climbing, since all it has to produce is a
    // URL the engine has not compiled before, and a shared counter is the one thing that cannot
    // be reset by recreating a manifest.
    int m_generationCounter = 0;
};

} // namespace caelestia::plugins
