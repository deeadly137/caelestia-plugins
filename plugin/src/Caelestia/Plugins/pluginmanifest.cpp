#include "pluginmanifest.hpp"

#include <qcryptographichash.h>
#include <qdir.h>
#include <qfile.h>
#include <qjsonarray.h>
#include <qjsondocument.h>
#include <qjsonobject.h>
#include <qqmlcomponent.h>
#include <qqmlengine.h>
#include <qset.h>
#include <qstandardpaths.h>
#include <qtimer.h>
#include <qurl.h>
#include <qversionnumber.h>

#include <algorithm>
#include <optional>

#include "pluginmodule.hpp"
#include "settingmeta.hpp"
#include "settingsobject.hpp"

#ifndef CAELESTIA_VERSION
#define CAELESTIA_VERSION ""
#endif

namespace caelestia::plugins {

namespace {

QByteArray fileHash(const QString& path) {
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly))
        return {};
    return QCryptographicHash::hash(file.readAll(), QCryptographicHash::Sha1);
}

QVersionNumber parseVersion(QString str) {
    str = str.trimmed();
    if (str.startsWith(QLatin1Char('v')))
        str.remove(0, 1);
    return QVersionNumber::fromString(str);
}

bool satisfiesRequirement(const QString& requirement, const QVersionNumber& shell) {
    QString req = requirement.trimmed();
    if (req.isEmpty() || shell.isNull())
        return true;

    // Strip operator from front
    QString op;
    while (!req.isEmpty() && (req.front() == u'>' || req.front() == u'<' || req.front() == u'=')) {
        op += req.front();
        req.remove(0, 1);
    }

    const auto required = parseVersion(req);
    if (required.isNull())
        return true;

    const int cmp = QVersionNumber::compare(shell, required);
    if (op == u"<=")
        return cmp <= 0;
    if (op == u"<")
        return cmp < 0;
    if (op == u">")
        return cmp > 0;
    if (op == u"=" || op == u"==")
        return cmp == 0;
    // No operator means >=
    return cmp >= 0;
}

int parseApi(const QVariant& value) {
    // Only a number or a numeric string counts; anything else is a typo and is treated as unset,
    // since rejecting a manifest for that would be worse.
    bool ok = false;
    const int api = value.toString().toInt(&ok);
    return ok ? api : kPluginApiVersion;
}

// Both halves of the id become module URI segments, so they inherit QML's constraint on them:
// anything else would be a parse error at the author's import, not at registration.
QString idProblem(const QString& name, const QString& author) {
    if (name.isEmpty())
        return QStringLiteral("Manifest is missing 'name'");
    if (!PluginModule::isValidUriSegment(name))
        return QStringLiteral(
            "Plugin name '%1' may only contain letters, digits or '_', and may not start with a digit")
            .arg(name);
    if (!PluginModule::isValidUriSegment(author))
        return QStringLiteral(
            "Plugin author '%1' may only contain letters, digits or '_', and may not start with a digit")
            .arg(author);
    return {};
}

QString versionProblem(int api, const QString& requirement) {
    if (api < 1)
        return QStringLiteral("Plugin API %1 is not a valid version").arg(api);
    if (api > kPluginApiVersion)
        return QStringLiteral("Requires plugin API %1 (the shell provides %2)").arg(api).arg(kPluginApiVersion);
    if (!satisfiesRequirement(requirement, parseVersion(QStringLiteral(CAELESTIA_VERSION))))
        return QStringLiteral("Requires Caelestia %1 (current is %2)")
            .arg(requirement, QStringLiteral(CAELESTIA_VERSION));
    return {};
}

// Paths a plugin points at are relative to its directory. Absolute paths and `..` would let a
// manifest load code from anywhere on the system, including another plugin or the shell itself.
std::optional<QString> cleanPluginPath(
    const QString& value, const QString& field, bool allowAbsoluteAsset, QString* error) {
    if (value.isEmpty())
        return value;

    const QUrl url(value);

    if (!allowAbsoluteAsset) {
        if (QDir::isAbsolutePath(value) || !url.scheme().isEmpty()) {
            *error = QStringLiteral("%1 '%2' must be a path relative to the plugin directory").arg(field, value);
            return std::nullopt;
        }
    } else if (!url.scheme().isEmpty() || QDir::isAbsolutePath(value)) {
        // Images may be remote or anywhere on disk, they are not code
        return value;
    }

    const auto clean = QDir::cleanPath(value);
    if (clean == QLatin1String("..") || clean.startsWith(QLatin1String("../"))) {
        *error = QStringLiteral("%1 '%2' points outside the plugin directory").arg(field, value);
        return std::nullopt;
    }

    return clean;
}

} // namespace

PluginManifest::PluginManifest(const QString& dir, const QString& path, QObject* parent)
    : QObject(parent)
    , m_dir(dir)
    , m_path(path) {
    parse();
}

void PluginManifest::parse() {
    const auto wasValid = valid();
    const auto wasError = error();

    QString id;
    QString name;
    QString displayName;
    QString version;
    QString icon;
    QString description;
    QString author;
    QString requirement;
    QStringList tags;
    QStringList categories;
    QString homepage;
    QString repository;
    QString license;
    QStringList permissions;
    QList<SettingsMigration> settingsMigrations;
    QString migrationError;
    QString banner;
    QString logo;
    QString settingsSource;
    QString settingsUiSource;
    QList<EntryPoint> entryPoints;
    QString parseError;
    int api = kPluginApiVersion;

    QFile file(m_path);
    QJsonParseError jsonError{};
    QJsonDocument doc;

    if (!file.open(QIODevice::ReadOnly)) {
        parseError = QStringLiteral("Failed to open manifest");
    } else {
        doc = QJsonDocument::fromJson(file.readAll(), &jsonError);
        file.close();

        if (jsonError.error != QJsonParseError::NoError)
            parseError = QStringLiteral("Invalid manifest JSON: ") + jsonError.errorString();
    }

    if (parseError.isEmpty()) {
        const auto obj = doc.object();
        name = obj.value(QStringLiteral("name")).toString();

        author = obj.value(QStringLiteral("author")).toString();
        if (author.isEmpty()) // Author defaults to "unknown" if not specified
            author = QStringLiteral("unknown");

        // Canonical id is author/name. Lowercased here rather than when deriving the module URI,
        // so the duplicate id check catches Foo/Bar clashing with foo/bar too.
        id = (author + QStringLiteral("/") + name).toLower();
        displayName = obj.value(QStringLiteral("displayName")).toString().trimmed();
        if (displayName.isEmpty())
            displayName = name;
        version = obj.value(QStringLiteral("version")).toString();

        // Only read `api` when it is actually a number or a numeric string; anything else is a
        // typo, and rejecting a manifest for that would be worse than treating it as unset.
        if (obj.contains(QStringLiteral("api")))
            api = parseApi(obj.value(QStringLiteral("api")).toVariant());

        icon = obj.value(QStringLiteral("icon")).toString();
        description = obj.value(QStringLiteral("description")).toString();
        requirement = obj.value(QStringLiteral("requires")).toString();

        homepage = obj.value(QStringLiteral("homepage")).toString().trimmed();
        repository = obj.value(QStringLiteral("repository")).toString().trimmed();
        license = obj.value(QStringLiteral("license")).toString().trimmed();
        for (const auto& value : obj.value(QStringLiteral("permissions")).toArray()) {
            const auto permission = value.toString().trimmed().toLower();
            if (!permission.isEmpty() && !permissions.contains(permission))
                permissions.append(permission);
        }

        for (const auto& value : obj.value(QStringLiteral("tags")).toArray()) {
            const auto tag = value.toString().trimmed();
            if (!tag.isEmpty() && !tags.contains(tag))
                tags.append(tag);
        }

        for (const auto& value : obj.value(QStringLiteral("categories")).toArray()) {
            const auto category = value.toString().trimmed().toLower();
            if (!category.isEmpty() && !categories.contains(category))
                categories.append(category);
        }

        // `image` was the original single-artwork field. Keep reading it as a banner so plugins
        // written against the old manifest format still get a card image.
        QString pathError;
        auto bannerPath =
            cleanPluginPath(obj.value(QStringLiteral("banner")).toString(), QStringLiteral("banner"), true, &pathError);
        if (bannerPath && bannerPath->isEmpty())
            bannerPath = cleanPluginPath(
                obj.value(QStringLiteral("image")).toString(), QStringLiteral("image"), true, &pathError);
        banner = bannerPath.value_or(QString());

        logo = cleanPluginPath(obj.value(QStringLiteral("logo")).toString(), QStringLiteral("logo"), true, &pathError)
                   .value_or(QString());
        settingsSource = cleanPluginPath(
            obj.value(QStringLiteral("settings")).toString(), QStringLiteral("settings"), false, &pathError)
                             .value_or(QString());
        settingsUiSource = cleanPluginPath(
            obj.value(QStringLiteral("settingsUi")).toString(), QStringLiteral("settingsUi"), false, &pathError)
                               .value_or(QString());

        // `migrateSettingsFrom`: [{"id": "author/old", "keys": {"old.path": "new.path"} | ["path", ...]}]
        const auto migrations = obj.value(QStringLiteral("migrateSettingsFrom"));
        if (!migrations.isUndefined() && !migrations.isArray())
            migrationError = QStringLiteral("'migrateSettingsFrom' must be an array");
        for (const auto& value : migrations.toArray()) {
            const auto source = value.toObject();
            SettingsMigration migration;
            migration.id = source.value(QStringLiteral("id")).toString().trimmed().toLower();

            const auto keys = source.value(QStringLiteral("keys"));
            if (keys.isArray()) {
                for (const auto& key : keys.toArray())
                    migration.keys.append({ key.toString(), key.toString() });
            } else if (keys.isObject()) {
                const auto map = keys.toObject();
                for (auto it = map.begin(); it != map.end(); ++it)
                    migration.keys.append({ it.key(), it.value().toString() });
            }

            const bool emptyKey = std::ranges::any_of(
                migration.keys, [](const auto& pair) { return pair.first.isEmpty() || pair.second.isEmpty(); });
            if (!migration.id.contains(QLatin1Char('/')) || migration.keys.isEmpty() || emptyKey) {
                if (migrationError.isEmpty())
                    migrationError = QStringLiteral("Each 'migrateSettingsFrom' entry needs an 'id' (author/name) "
                                                    "and non-empty 'keys'");
                continue;
            }
            settingsMigrations.append(migration);
        }

        // Each entry point parses itself; the first that fails invalidates the whole manifest.
        QString entryPointError;
        const auto entryPointsArray = obj.value(QStringLiteral("entryPoints")).toArray();
        for (const auto& declared : entryPointsArray) {
            const EntryPoint entryPoint(declared.toObject(), this);
            if (entryPointError.isEmpty())
                entryPointError = entryPoint.error();
            entryPoints.append(entryPoint);
        }

        // Entry points of the same type are looked up by properties.name, so duplicates would
        // silently shadow each other at runtime.
        if (entryPointError.isEmpty()) {
            QSet<QString> names;
            for (const auto& entryPoint : std::as_const(entryPoints)) {
                const auto type = entryPoint.type();
                if (type != EntryPointType::BarEntry && type != EntryPointType::BarPopout &&
                    type != EntryPointType::StatusIcon && type != EntryPointType::QuickToggle &&
                    type != EntryPointType::SidebarPage && type != EntryPointType::LauncherProvider &&
                    type != EntryPointType::UtilitiesCard)
                    continue;

                const auto entryName = entryPoint.properties().value(QStringLiteral("name")).toString().trimmed();
                const auto typeName = EntryPointType::toString(type);

                if (entryName.isEmpty()) {
                    entryPointError = QStringLiteral("%1 entry point is missing properties.name").arg(typeName);
                    break;
                }

                const auto key = typeName + QLatin1Char('/') + entryName;
                if (names.contains(key)) {
                    entryPointError = QStringLiteral("Duplicate %1 entry point '%2'").arg(typeName, entryName);
                    break;
                }

                names.insert(key);
            }
        }

        if (const auto problem = idProblem(name, author); !problem.isEmpty())
            parseError = problem;
        else if (!pathError.isEmpty())
            parseError = pathError;
        else if (!entryPointError.isEmpty())
            parseError = entryPointError;
        else if (!migrationError.isEmpty())
            parseError = migrationError;
        else
            parseError = versionProblem(api, requirement);
    }

    // Set before the field assignments so anything reacting to those signals already observes
    // the new validity rather than the previous pass's.
    m_parseError = parseError;

    // Assign values to fields
#define ASSIGN(field, value, sig)                                                                                      \
    if ((field) != (value)) {                                                                                          \
        (field) = (value);                                                                                             \
        Q_EMIT sig();                                                                                                  \
    }

    if (m_id != id) {
        m_id = id;
        emit idChanged();
        emit moduleUriChanged();
        emit dataDirChanged();
    }

    ASSIGN(m_name, name, nameChanged)
    ASSIGN(m_displayName, displayName, displayNameChanged)
    ASSIGN(m_version, version, versionChanged)
    ASSIGN(m_api, api, apiChanged)
    ASSIGN(m_icon, icon, iconChanged)
    ASSIGN(m_description, description, descriptionChanged)
    ASSIGN(m_author, author, authorChanged)
    ASSIGN(m_requires, requirement, requirementChanged)
    ASSIGN(m_tags, tags, tagsChanged)
    ASSIGN(m_categories, categories, categoriesChanged)
    if (m_homepage != homepage || m_repository != repository || m_license != license || m_permissions != permissions) {
        m_homepage = homepage;
        m_repository = repository;
        m_license = license;
        m_permissions = permissions;
        emit linksChanged();
    }
    if (m_banner != banner) {
        m_banner = banner;
        emit bannerChanged();
        emit bannerSourceChanged();
    }
    if (m_logo != logo) {
        m_logo = logo;
        emit logoChanged();
        emit logoSourceChanged();
    }
    ASSIGN(m_settingsSource, settingsSource, settingsSourceChanged)
    ASSIGN(m_settingsUiSource, settingsUiSource, settingsUiSourceChanged)
    ASSIGN(m_entryPoints, entryPoints, entryPointsChanged)
    m_settingsMigrations = settingsMigrations;

#undef ASSIGN

    if (error() != wasError)
        emit errorChanged();
    if (valid() != wasValid)
        emit validChanged();
}

void PluginManifest::reparse() {
    parse();
}

QString PluginManifest::id() const {
    return m_id;
}

QString PluginManifest::moduleUri() const {
    return PluginModule::uriFor(m_id);
}

QString PluginManifest::name() const {
    return m_name;
}

QString PluginManifest::displayName() const {
    return m_displayName;
}

QString PluginManifest::version() const {
    return m_version;
}

int PluginManifest::api() const {
    return m_api;
}

QString PluginManifest::icon() const {
    return m_icon;
}

QString PluginManifest::description() const {
    return m_description;
}

QString PluginManifest::author() const {
    return m_author;
}

QString PluginManifest::requirement() const {
    return m_requires;
}

QStringList PluginManifest::tags() const {
    return m_tags;
}

QStringList PluginManifest::categories() const {
    return m_categories;
}

QString PluginManifest::homepage() const {
    return m_homepage;
}

QString PluginManifest::repository() const {
    return m_repository;
}

QString PluginManifest::license() const {
    return m_license;
}

QStringList PluginManifest::permissions() const {
    return m_permissions;
}

QString PluginManifest::compatibilityError(const QVariantMap& manifest) {
    auto author = manifest.value(QStringLiteral("author")).toString();
    if (author.isEmpty())
        author = QStringLiteral("unknown");
    const int api = manifest.contains(QStringLiteral("api")) ? parseApi(manifest.value(QStringLiteral("api")))
                                                             : kPluginApiVersion;
    const auto problem = idProblem(manifest.value(QStringLiteral("name")).toString(), author);
    return problem.isEmpty() ? versionProblem(api, manifest.value(QStringLiteral("requires")).toString()) : problem;
}

QString PluginManifest::banner() const {
    return m_banner;
}

QString PluginManifest::logo() const {
    return m_logo;
}

QString PluginManifest::bannerSource() const {
    return assetUrl(m_banner);
}

QString PluginManifest::logoSource() const {
    return assetUrl(m_logo);
}

QString PluginManifest::dir() const {
    return m_dir;
}

QString PluginManifest::dataDir() const {
    if (m_id.isEmpty())
        return {};

    return QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) +
           QStringLiteral("/caelestia/plugin-data/") + m_id;
}

QString PluginManifest::ensureDataDir() const {
    const auto dir = dataDir();
    if (dir.isEmpty())
        return {};

    QDir().mkpath(dir);
    return dir;
}

QString PluginManifest::assetUrl(const QString& source) const {
    if (source.isEmpty())
        return {};

    const QUrl url(source);
    if (!url.isRelative())
        return source;
    if (source.startsWith(QLatin1Char('/')))
        return QUrl::fromLocalFile(source).toString();

    auto local = QUrl::fromLocalFile(m_dir + QStringLiteral("/") + source);
    local.setQuery(QStringLiteral("gen=%1").arg(m_generation));
    return local.toString();
}

QString PluginManifest::sourceUrl(const QString& source) const {
    if (source.isEmpty())
        return {};

    auto url = QUrl::fromLocalFile(m_dir + QStringLiteral("/") + source);
    url.setQuery(QStringLiteral("gen=%1").arg(m_generation));
    return url.toString();
}

QString PluginManifest::declaredSettings() const {
    return m_settingsSource;
}

QString PluginManifest::declaredSettingsUi() const {
    return m_settingsUiSource;
}

QString PluginManifest::settingsSource() const {
    return sourceUrl(m_settingsSource);
}

QString PluginManifest::settingsUiSource() const {
    return sourceUrl(m_settingsUiSource);
}

EntryPoint PluginManifest::settingsPage() const {
    if (m_settingsUiSource.isEmpty())
        return {};
    return EntryPoint::settingsPage(m_settingsUiSource, const_cast<PluginManifest*>(this));
}

bool PluginManifest::hasSettingsUi() const {
    return !m_settingsUiSource.isEmpty();
}

QList<PluginManifest::SettingsMigration> PluginManifest::settingsMigrations() const {
    return m_settingsMigrations;
}

QList<EntryPoint> PluginManifest::entryPoints() const {
    return m_entryPoints;
}

bool PluginManifest::valid() const {
    return m_parseError.isEmpty() && m_conflicts.isEmpty();
}

QString PluginManifest::error() const {
    if (!m_parseError.isEmpty())
        return m_parseError;

    if (!m_conflicts.isEmpty())
        return QStringLiteral("Duplicate plugin id '%1', also declared by %2")
            .arg(m_id, m_conflicts.join(QStringLiteral(", ")));

    return {};
}

bool PluginManifest::hasParseError() const {
    return !m_parseError.isEmpty();
}

bool PluginManifest::enabled() const {
    return m_enabled;
}

void PluginManifest::setEnabled(bool enabled) {
    if (m_enabled == enabled)
        return;

    m_enabled = enabled;
    emit enabledChanged();
}

QStringList PluginManifest::warnings() const {
    return m_warnings;
}

void PluginManifest::setWarnings(const QStringList& warnings) {
    if (m_warnings == warnings)
        return;

    m_warnings = warnings;
    emit warningsChanged();
}

QStringList PluginManifest::entryPointErrors() const {
    auto errors = m_entryPointErrors.values();
    errors.removeAll(QString());
    errors.removeDuplicates();
    errors.sort();
    return errors;
}

void PluginManifest::setEntryPointError(quintptr loaderId, const QString& message) {
    if (message.trimmed().isEmpty()) {
        clearEntryPointError(loaderId);
        return;
    }

    // Component errors carry the whole file/line stack; long enough to be useful, short enough
    // for the detail page not to become a wall of text.
    const auto trimmed = message.trimmed().left(600);
    if (m_entryPointErrors.value(loaderId) == trimmed)
        return;

    m_entryPointErrors.insert(loaderId, trimmed);
    emit entryPointErrorsChanged();
}

void PluginManifest::clearEntryPointError(quintptr loaderId) {
    if (m_entryPointErrors.remove(loaderId) > 0)
        emit entryPointErrorsChanged();
}

void PluginManifest::clearEntryPointErrors() {
    if (m_entryPointErrors.isEmpty())
        return;

    m_entryPointErrors.clear();
    emit entryPointErrorsChanged();
}

int PluginManifest::generation() const {
    return m_generation;
}

void PluginManifest::setGeneration(int generation) {
    if (m_generation == generation)
        return;

    m_generation = generation;

    // Every live loader is recreated from the new generation, so failures from the old one are
    // stale. Anything still broken reports again while it is recreated.
    clearEntryPointErrors();

    // Before the notify, since loaders inject settings while creating their new object and would
    // otherwise pick up the one built from the previous generation's Settings.qml. Build the new
    // settings object eagerly so a loader can never be handed a null pointer between the rebuild
    // and the first access.
    rebuildSettings();
    (void)settings();

    emit settingsSourceChanged();
    emit settingsUiSourceChanged();
    emit bannerSourceChanged();
    emit logoSourceChanged();
    emit generationChanged();
}

void PluginManifest::rebuildSettings() {
    if (!m_settings)
        return;

    // Most reloads only touch an entry point's QML. Keeping the settings object in that case
    // avoids rebuilding it (and temporarily invalidating every binding that reads it).
    const auto hash = settingsHash();
    if (!hash.isEmpty() && hash == m_settingsHash)
        return;

    m_storedSettings = m_settings->toMap();

    // Detach and retire the old object instead of deleting it now: objects created for the
    // previous generation still hold it, and their bindings must not observe a null or freed
    // settings object while they are being replaced. Ownership moves to the holder set, so the
    // last object that reads it also decides when it goes; it stays parented here as a fallback
    // for the case where the plugin itself is torn down first.
    auto* const old = m_settings;
    m_settings = nullptr;

    m_retiredSettings.insert(old);
    qCDebug(lcPluginSettings) << "Retired the settings object of" << m_id << "- freed when its last holder goes";
    releaseIfUnused(old);

    emit settingsChanged();
}

void PluginManifest::releaseIfUnused(SettingsObject* settings) {
    if (!settings || settings == m_settings || !m_retiredSettings.contains(settings))
        return;

    if (!m_settingsHolders.value(settings).isEmpty())
        return;

    m_settingsHolders.remove(settings);
    m_retiredSettings.remove(settings);
    qCDebug(lcPluginSettings) << "Destroying the retired settings object of" << m_id;
    settings->deleteLater();
}

void PluginManifest::trackSettingsHolder(SettingsObject* settings, QObject* holder) {
    if (!settings || !holder || holder == this)
        return;

    m_settingsHolders[settings].insert(holder);

    // The holder outlives this object only if the plugin is being torn down, and then the whole
    // map goes with the manifest, so the context is this on purpose.
    connect(holder, &QObject::destroyed, this, [this, settings] {
        auto it = m_settingsHolders.find(settings);
        if (it == m_settingsHolders.end())
            return;

        it->remove(sender());
        if (it->isEmpty())
            releaseIfUnused(settings);
    });
}

SettingsObject* PluginManifest::settings() {
    if (m_settings || m_settingsSource.isEmpty())
        return m_settings;

    // Get the qml engine from the parent Plugins singleton
    auto* const engine = qmlEngine(parent());
    if (!engine)
        return nullptr;

    QQmlComponent component(engine, QUrl(settingsSource()));
    auto* const object = component.create();
    m_settings = qobject_cast<SettingsObject*>(object);

    if (!m_settings) {
        if (component.isError())
            qCWarning(lcPluginSettings, "Failed to load settings for %s: %s", qUtf8Printable(m_id),
                qUtf8Printable(component.errorString().trimmed()));
        else
            qCWarning(lcPluginSettings, "Settings root for %s is not a SettingsObject", qUtf8Printable(m_id));

        if (object)
            object->deleteLater();

        return nullptr;
    }

    QQmlEngine::setObjectOwnership(m_settings, QQmlEngine::CppOwnership);
    m_settings->setParent(this);

    // Load stored settings
    m_settings->load(m_storedSettings);
    m_settingsHash = settingsHash();
    connect(m_settings, &SettingsObject::changed, this, [this] {
        m_settingsDirty = true;
        emit settingsValuesChanged();
    });

    return m_settings;
}

QByteArray PluginManifest::settingsHash() const {
    if (m_settingsSource.isEmpty())
        return {};
    return fileHash(QUrl(settingsSource()).toLocalFile());
}

void PluginManifest::loadSettings(const QVariantMap& settings) {
    if (m_settings)
        m_settings->load(settings);
    else
        m_storedSettings = settings;
}

bool PluginManifest::hasUnsavedSettings() const {
    return m_settingsDirty;
}

void PluginManifest::markSettingsSaved() {
    m_settingsDirty = false;
}

QVariantMap PluginManifest::settingsValues() const {
    return m_settings ? m_settings->toMap() : m_storedSettings;
}

void PluginManifest::setConflicts(const QStringList& dirs) {
    if (m_conflicts == dirs)
        return;

    const auto wasValid = valid();

    m_conflicts = dirs;
    emit errorChanged();

    if (valid() != wasValid)
        emit validChanged();
}

} // namespace caelestia::plugins
