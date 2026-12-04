#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QQmlContext>
#include <QQmlEngine>
#include <QSignalSpy>
#include <QStandardPaths>
#include <QTemporaryDir>
#include <QtTest>
#include <memory>

#include "entrypoint.hpp"
#include "entrypointloader.hpp"
#include "pluginmanifest.hpp"
#include "plugins.hpp"
#include "settingmeta.hpp"
#include "settingsobject.hpp"

using namespace caelestia::plugins;

namespace {

class TestSubSettings : public SettingsObject {
    Q_OBJECT

    Q_PROPERTY(int x READ x WRITE setX NOTIFY xChanged)

public:
    using SettingsObject::SettingsObject;

    [[nodiscard]] int x() const { return m_x; }

    void setX(int x) {
        if (m_x == x)
            return;
        m_x = x;
        emit xChanged();
    }

signals:
    void xChanged();

private:
    int m_x = 1;
};

class TestDeclaresProperties : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString name READ name CONSTANT)
    Q_PROPERTY(QString value READ value WRITE setValue)

public:
    using QObject::QObject;

    [[nodiscard]] QString name() const { return QStringLiteral("own"); }

    [[nodiscard]] QString value() const { return m_value; }

    void setValue(const QString& value) { m_value = value; }

private:
    QString m_value;
};

class TestSettings : public SettingsObject {
    Q_OBJECT

    Q_PROPERTY(int count READ count WRITE setCount NOTIFY countChanged)
    Q_PROPERTY(bool enabled READ enabled WRITE setEnabled NOTIFY enabledChanged)
    Q_PROPERTY(caelestia::plugins::SettingsObject* sub READ sub CONSTANT)

public:
    using SettingsObject::SettingsObject;

    [[nodiscard]] int count() const { return m_count; }

    void setCount(int count) {
        if (m_count == count)
            return;
        m_count = count;
        emit countChanged();
    }

    [[nodiscard]] bool enabled() const { return m_enabled; }

    void setEnabled(bool enabled) {
        if (m_enabled == enabled)
            return;
        m_enabled = enabled;
        emit enabledChanged();
    }

    [[nodiscard]] SettingsObject* sub() { return &m_sub; }

signals:
    void countChanged();
    void enabledChanged();

private:
    int m_count = 3;
    bool m_enabled = true;
    TestSubSettings m_sub{ this };
};

} // namespace

class TestPlugins : public QObject {
    Q_OBJECT

private slots:
    void initTestCase();
    void init();
    void cleanup();

    void manifestParsesMetadata();
    void manifestParsesLinksAndPermissions();
    void compatibilityErrorMatchesDiscovery();
    void manifestAcceptsImageAsBanner();
    void manifestRejectsMissingName();
    void manifestRejectsEscapingPaths();
    void manifestRejectsAbsoluteEntryPoint();
    void manifestRejectsDuplicateEntryPointNames();
    void manifestRequiresNameForBarEntry();
    void manifestAcceptsSidebarPage();
    void manifestAcceptsLauncherProvider();
    void manifestRequiresNameForLauncherProvider();
    void manifestAcceptsUtilitiesCard();
    void manifestExposesSettingsPage();
    void manifestRejectsSettingsPageEntryPoint();
    void manifestChecksRequires();
    void manifestReadsApiVersion();
    void manifestRejectsNewerApi();
    void dataDirFollowsId();
    void entryPointErrorsAreTracked();
    void injectedPropertiesOnlyUseOwnProperties();
    void injectPropertiesOnlyWritesDeclaredProperties();
    void loaderSkipsReloadInDestroyedContext();
    void loaderParentsItemBeforeCompletion();

    void settingsRoundTrip();
    void settingsChangedSignal();
    void settingsNestedPaths();
    void settingsValidatesValues();
    void settingsReportsMetaProblems();

    void configKeepsStateOnNonObjectRoot();
    void configKeepsStateOnBrokenJson();
    void configSavesJsonObject();
    void configPersistsAutoUpdate();
    void manifestParsesSettingsMigrations();
    void settingsMigrateOnceFromReplacedPlugins();
    void settingsMigrateIntoUnsavedKeysOnly();
    void reloadPluginBumpsGeneration();
    void entryPointsFollowPluginChanges();
    void rescanOnlyTouchesTheEditedPlugin();
    void rewriteWithSameContentKeepsGeneration();
    void watcherRereadsAFileWhoseStatDidNotMove();
    void fiveEntryPointsReloadWithinAFrame();
    void removingATypeIsReportedAsUnfixable();

    void installRejectsIdMismatch();
    void installRejectsMissingRepository();
    void installSucceedsForLocalRepository();
    void installIgnoresUserGitConfig();
    void installRejectsSymlinkedSubpath();
    void installRejectsSymlinksLeavingThePlugin();
    void installRejectsInsecureRepositoryUrls();
    void removeOnlyUnlinksASymlinkedPlugin();
    void updateReplacesThePluginAndKeepsItsState();
    void failedUpdateKeepsTheInstalledVersion();
    void updateRefusesALinkedPlugin();
    void compareVersionsOrdersPluginVersions();
    void implicitImportWarningIgnoresCommentsAndStrings();

private:
    [[nodiscard]] QString pluginsRoot() const { return m_root->path() + QStringLiteral("/plugins"); }

    [[nodiscard]] QString configPath() const {
        return m_root->path() + QStringLiteral("/config/caelestia/plugins.json");
    }

    [[nodiscard]] QString dataDir() const { return m_root->path() + QStringLiteral("/data/caelestia/plugins"); }

    QString writePlugin(const QString& dirName, const QByteArray& manifest) const;
    QString makeRepo(const QString& dirName, const QString& author, const QString& name) const;

    static void writeFile(const QString& path, const QByteArray& content) {
        QDir().mkpath(QFileInfo(path).absolutePath());
        QFile file(path);
        QVERIFY(file.open(QIODevice::WriteOnly));
        file.write(content);
    }

    static QByteArray readFile(const QString& path) {
        QFile file(path);
        if (!file.open(QIODevice::ReadOnly))
            return {};
        return file.readAll();
    }

    std::unique_ptr<QTemporaryDir> m_root;
};

void TestPlugins::initTestCase() {
    m_root = std::make_unique<QTemporaryDir>();
    QVERIFY(m_root->isValid());

    // Everything the plugin system derives its paths from has to point into the temp root before
    // the first Plugins instance is constructed.
    qputenv("XDG_CONFIG_HOME", (m_root->path() + QStringLiteral("/config")).toUtf8());
    qputenv("XDG_DATA_HOME", (m_root->path() + QStringLiteral("/data")).toUtf8());
    qputenv("XDG_CACHE_HOME", (m_root->path() + QStringLiteral("/cache")).toUtf8());
    qunsetenv("CAELESTIA_PLUGIN_PATH");

    QDir().mkpath(m_root->path() + QStringLiteral("/config/caelestia"));
    QDir().mkpath(dataDir());
}

void TestPlugins::init() {
    QDir(pluginsRoot()).removeRecursively();
    QDir().mkpath(pluginsRoot());
    QFile::remove(configPath());
    QDir(dataDir()).removeRecursively();
    QDir().mkpath(dataDir());
}

void TestPlugins::cleanup() {
    QFile::remove(configPath());
}

QString TestPlugins::writePlugin(const QString& dirName, const QByteArray& manifest) const {
    const auto dir = pluginsRoot() + QLatin1Char('/') + dirName;
    QDir().mkpath(dir);

    QFile file(dir + QStringLiteral("/manifest.json"));
    if (!file.open(QIODevice::WriteOnly))
        return {};

    file.write(manifest);
    return dir;
}

QString TestPlugins::makeRepo(const QString& dirName, const QString& author, const QString& name) const {
    const auto dir = m_root->path() + QStringLiteral("/repos/") + dirName;
    QDir().mkpath(dir);

    writeFile(dir + QStringLiteral("/manifest.json"),
        QStringLiteral(R"({"name":"%1","author":"%2","version":"1.0.0"})").arg(name, author).toUtf8());

    QProcess::execute(QStringLiteral("git"), { QStringLiteral("init"), QStringLiteral("-q"), dir });
    QProcess::execute(QStringLiteral("git"), { QStringLiteral("-C"), dir, QStringLiteral("add"), QStringLiteral(".") });
    QProcess::execute(QStringLiteral("git"),
        { QStringLiteral("-C"), dir, QStringLiteral("-c"), QStringLiteral("user.email=test@example.com"),
            QStringLiteral("-c"), QStringLiteral("user.name=test"), QStringLiteral("commit"), QStringLiteral("-q"),
            QStringLiteral("-m"), QStringLiteral("test") });

    return dir;
}

void TestPlugins::manifestParsesMetadata() {
    const auto dir = writePlugin(QStringLiteral("meta"),
        R"({
            "name": "Widgets",
            "displayName": "Widgets Deluxe",
            "author": "SomeAuthor",
            "version": "1.2.3",
            "icon": "widgets",
            "description": "Does things",
            "tags": ["a", "a", "b", ""],
            "categories": ["Bar", "bar", " desktop ", ""],
            "banner": "banner.png",
            "settings": "settings.qml",
            "entryPoints": [{"type": "desktop-widget", "source": "Widget.qml"}]
        })");

    const PluginManifest manifest(dir, dir + QStringLiteral("/manifest.json"));

    QVERIFY2(manifest.valid(), qUtf8Printable(manifest.error()));
    QCOMPARE(manifest.id(), QStringLiteral("someauthor/widgets"));
    QCOMPARE(manifest.moduleUri(), QStringLiteral("someauthor.widgets"));
    QCOMPARE(manifest.displayName(), QStringLiteral("Widgets Deluxe"));
    QCOMPARE(manifest.version(), QStringLiteral("1.2.3"));
    QCOMPARE(manifest.tags(), (QStringList{ QStringLiteral("a"), QStringLiteral("b") }));
    QCOMPARE(manifest.categories(), (QStringList{ QStringLiteral("bar"), QStringLiteral("desktop") }));
    QCOMPARE(manifest.banner(), QStringLiteral("banner.png"));
    QCOMPARE(manifest.entryPoints().size(), 1);
    QCOMPARE(manifest.entryPoints().first().type(), EntryPointType::DesktopWidget);
}

void TestPlugins::manifestParsesLinksAndPermissions() {
    const auto dir = writePlugin(QStringLiteral("links"),
        R"({"name":"links","author":"a","homepage":"https://example.com","repository":"https://github.com/a/links",
            "license":"GPL-3.0-only","permissions":["Network","processes","network",""],
            "entryPoints":[{"type":"custom","source":"S.qml"}]})");
    const PluginManifest manifest(dir, dir + QStringLiteral("/manifest.json"));

    QVERIFY2(manifest.valid(), qUtf8Printable(manifest.error()));
    QCOMPARE(manifest.homepage(), QStringLiteral("https://example.com"));
    QCOMPARE(manifest.repository(), QStringLiteral("https://github.com/a/links"));
    QCOMPARE(manifest.license(), QStringLiteral("GPL-3.0-only"));
    QCOMPARE(manifest.permissions(), (QStringList { QStringLiteral("network"), QStringLiteral("processes") }));
}

void TestPlugins::compatibilityErrorMatchesDiscovery() {
    const auto ok = QVariantMap { { QStringLiteral("name"), QStringLiteral("good") }, { QStringLiteral("author"), QStringLiteral("someone") } };
    QVERIFY(PluginManifest::compatibilityError(ok).isEmpty());

    auto hyphen = ok;
    hyphen.insert(QStringLiteral("author"), QStringLiteral("dim-ghub"));
    QVERIFY(PluginManifest::compatibilityError(hyphen).contains(QStringLiteral("author 'dim-ghub'")));

    auto newer = ok;
    newer.insert(QStringLiteral("api"), kPluginApiVersion + 1);
    QVERIFY(PluginManifest::compatibilityError(newer).contains(QStringLiteral("plugin API")));

    auto future = ok;
    future.insert(QStringLiteral("requires"), QStringLiteral(">99.0.0"));
    QVERIFY(PluginManifest::compatibilityError(future).contains(QStringLiteral("Requires Caelestia")));

    QVERIFY(PluginManifest::compatibilityError({}).contains(QStringLiteral("missing 'name'")));
}

void TestPlugins::manifestAcceptsImageAsBanner() {
    const auto dir = writePlugin(QStringLiteral("legacy"),
        R"({"name":"Legacy","author":"a","image":"preview.png","entryPoints":[{"type":"desktop-widget","source":"W.qml"}]})");

    const PluginManifest manifest(dir, dir + QStringLiteral("/manifest.json"));

    QVERIFY2(manifest.valid(), qUtf8Printable(manifest.error()));
    QCOMPARE(manifest.banner(), QStringLiteral("preview.png"));
    QCOMPARE(manifest.displayName(), QStringLiteral("Legacy"));
}

void TestPlugins::manifestRejectsMissingName() {
    const auto dir = writePlugin(QStringLiteral("noname"), R"({"author":"a"})");
    const PluginManifest manifest(dir, dir + QStringLiteral("/manifest.json"));

    QVERIFY(!manifest.valid());
    QVERIFY(manifest.hasParseError());
    QVERIFY(manifest.error().contains(QStringLiteral("name")));
}

void TestPlugins::manifestRejectsEscapingPaths() {
    const auto escapeSource = writePlugin(QStringLiteral("escape-source"),
        R"({"name":"Escape","author":"a","entryPoints":[{"type":"desktop-widget","source":"../Other/W.qml"}]})");
    const PluginManifest sourceManifest(escapeSource, escapeSource + QStringLiteral("/manifest.json"));
    QVERIFY(!sourceManifest.valid());
    QVERIFY(sourceManifest.error().contains(QStringLiteral("outside")));

    const auto escapeSettings = writePlugin(QStringLiteral("escape-settings"),
        R"({"name":"Escape","author":"a","settings":"../../settings.qml","entryPoints":[{"type":"desktop-widget","source":"W.qml"}]})");
    const PluginManifest settingsManifest(escapeSettings, escapeSettings + QStringLiteral("/manifest.json"));
    QVERIFY(!settingsManifest.valid());
    QVERIFY(settingsManifest.error().contains(QStringLiteral("settings")));
}

void TestPlugins::manifestRejectsAbsoluteEntryPoint() {
    const auto dir = writePlugin(QStringLiteral("absolute"),
        R"({"name":"Absolute","author":"a","entryPoints":[{"type":"desktop-widget","source":"/usr/share/x.qml"}]})");
    const PluginManifest manifest(dir, dir + QStringLiteral("/manifest.json"));

    QVERIFY(!manifest.valid());
    QVERIFY(manifest.error().contains(QStringLiteral("relative")));
}

void TestPlugins::manifestRejectsDuplicateEntryPointNames() {
    const auto dir = writePlugin(QStringLiteral("duplicates"),
        R"({
            "name": "Dup",
            "author": "a",
            "entryPoints": [
                {"type": "bar-entry", "source": "A.qml", "properties": {"name": "thing"}},
                {"type": "bar-entry", "source": "B.qml", "properties": {"name": "thing"}}
            ]
        })");
    const PluginManifest manifest(dir, dir + QStringLiteral("/manifest.json"));

    QVERIFY(!manifest.valid());
    QVERIFY(manifest.error().contains(QStringLiteral("Duplicate")));
}

void TestPlugins::manifestRequiresNameForBarEntry() {
    const auto dir = writePlugin(QStringLiteral("noname-entry"),
        R"({"name":"NoName","author":"a","entryPoints":[{"type":"quick-toggle","source":"T.qml"}]})");
    const PluginManifest manifest(dir, dir + QStringLiteral("/manifest.json"));

    QVERIFY(!manifest.valid());
    QVERIFY(manifest.error().contains(QStringLiteral("properties.name")));
}

void TestPlugins::manifestAcceptsSidebarPage() {
    const auto dir = writePlugin(QStringLiteral("sidebar-page"),
        R"({"name":"Pages","author":"a","entryPoints":[
            {"type":"sidebar-page","source":"Page.qml","properties":{"name":"page","title":"Page"}}
        ]})");
    const PluginManifest manifest(dir, dir + QStringLiteral("/manifest.json"));

    QVERIFY2(manifest.valid(), qUtf8Printable(manifest.error()));
    QCOMPARE(manifest.entryPoints().size(), 1);
    QCOMPARE(manifest.entryPoints().first().type(), EntryPointType::SidebarPage);
    QCOMPARE(
        manifest.entryPoints().first().properties().value(QStringLiteral("name")).toString(), QStringLiteral("page"));
}

void TestPlugins::manifestAcceptsLauncherProvider() {
    const auto dir = writePlugin(QStringLiteral("launcher-provider"),
        R"({"name":"Search","author":"a","entryPoints":[
            {"type":"launcher-provider","source":"Provider.qml","properties":{"name":"search","trigger":"? "}}
        ]})");
    const PluginManifest manifest(dir, dir + QStringLiteral("/manifest.json"));

    QVERIFY2(manifest.valid(), qUtf8Printable(manifest.error()));
    QCOMPARE(manifest.entryPoints().size(), 1);
    QCOMPARE(manifest.entryPoints().first().type(), EntryPointType::LauncherProvider);
    QCOMPARE(
        manifest.entryPoints().first().properties().value(QStringLiteral("trigger")).toString(), QStringLiteral("? "));
}

void TestPlugins::manifestRequiresNameForLauncherProvider() {
    const auto dir = writePlugin(QStringLiteral("launcher-provider-noname"),
        R"({"name":"Search","author":"a","entryPoints":[
            {"type":"launcher-provider","source":"Provider.qml"}
        ]})");
    const PluginManifest manifest(dir, dir + QStringLiteral("/manifest.json"));

    QVERIFY(!manifest.valid());
    QVERIFY(manifest.error().contains(QStringLiteral("properties.name")));
}

void TestPlugins::manifestAcceptsUtilitiesCard() {
    const auto dir = writePlugin(QStringLiteral("utilities-card"),
        R"({"name":"Cards","author":"a","entryPoints":[
            {"type":"utilities-card","source":"Card.qml","properties":{"name":"clock","order":10}}
        ]})");
    const PluginManifest manifest(dir, dir + QStringLiteral("/manifest.json"));

    QVERIFY2(manifest.valid(), qUtf8Printable(manifest.error()));
    QCOMPARE(manifest.entryPoints().size(), 1);
    QCOMPARE(manifest.entryPoints().first().type(), EntryPointType::UtilitiesCard);
    QCOMPARE(manifest.entryPoints().first().properties().value(QStringLiteral("order")).toInt(), 10);
}

void TestPlugins::manifestExposesSettingsPage() {
    const auto dir = writePlugin(QStringLiteral("settings-ui"),
        R"({"name":"Page","author":"a","settings":"settings.qml","settingsUi":"./ui/SettingsPage.qml",
            "entryPoints":[{"type":"custom","source":"S.qml"}]})");
    const PluginManifest manifest(dir, dir + QStringLiteral("/manifest.json"));

    QVERIFY2(manifest.valid(), qUtf8Printable(manifest.error()));
    QVERIFY(manifest.hasSettingsUi());
    const auto page = manifest.settingsPage();
    QCOMPARE(page.type(), EntryPointType::SettingsPage);
    QCOMPARE(page.source(), QStringLiteral("ui/SettingsPage.qml"));
    QCOMPARE(page.plugin(), &manifest);
    QVERIFY(page.error().isEmpty());
    QCOMPARE(EntryPointType::toString(EntryPointType::SettingsPage), QStringLiteral("settings-page"));
    // The page is not one of the plugin's entry points, so no host instantiates it
    QCOMPARE(manifest.entryPoints().size(), 1);

    const auto plain = writePlugin(QStringLiteral("settings-ui-none"),
        R"({"name":"Plain","author":"a","entryPoints":[{"type":"custom","source":"S.qml"}]})");
    const PluginManifest plainManifest(plain, plain + QStringLiteral("/manifest.json"));
    QVERIFY(!plainManifest.hasSettingsUi());
    QCOMPARE(plainManifest.settingsPage().plugin(), nullptr);

    const auto escape = writePlugin(QStringLiteral("settings-ui-escape"),
        R"({"name":"Escape","author":"a","settingsUi":"../Page.qml","entryPoints":[{"type":"custom","source":"S.qml"}]})");
    const PluginManifest escapeManifest(escape, escape + QStringLiteral("/manifest.json"));
    QVERIFY(!escapeManifest.valid());
    QVERIFY(escapeManifest.error().contains(QStringLiteral("settingsUi")));
}

void TestPlugins::manifestRejectsSettingsPageEntryPoint() {
    const auto dir = writePlugin(QStringLiteral("settings-page-entry"),
        R"({"name":"Sneaky","author":"a","entryPoints":[{"type":"settings-page","source":"P.qml"}]})");
    const PluginManifest manifest(dir, dir + QStringLiteral("/manifest.json"));

    QVERIFY(!manifest.valid());
    QVERIFY(manifest.error().contains(QStringLiteral("unknown type")));
}

void TestPlugins::manifestChecksRequires() {
    const auto satisfied = writePlugin(QStringLiteral("req-ok"),
        R"({"name":"Ok","author":"a","requires":">=2.5.0","entryPoints":[{"type":"desktop-widget","source":"W.qml"}]})");
    const PluginManifest ok(satisfied, satisfied + QStringLiteral("/manifest.json"));
    QVERIFY2(ok.valid(), qUtf8Printable(ok.error()));

    const auto unsatisfied = writePlugin(QStringLiteral("req-fail"),
        R"({"name":"Fail","author":"a","requires":">99.0.0","entryPoints":[{"type":"desktop-widget","source":"W.qml"}]})");
    const PluginManifest fail(unsatisfied, unsatisfied + QStringLiteral("/manifest.json"));
    QVERIFY(!fail.valid());
    QVERIFY(fail.error().contains(QStringLiteral("Requires")));
}

void TestPlugins::manifestReadsApiVersion() {
    const auto implicit = writePlugin(QStringLiteral("api-implicit"),
        R"({"name":"Implicit","author":"a","entryPoints":[{"type":"desktop-widget","source":"W.qml"}]})");
    const PluginManifest implicitManifest(implicit, implicit + QStringLiteral("/manifest.json"));
    QVERIFY2(implicitManifest.valid(), qUtf8Printable(implicitManifest.error()));
    QCOMPARE(implicitManifest.api(), 1);

    const auto explicitOne = writePlugin(QStringLiteral("api-one"),
        R"({"name":"One","author":"a","api":1,"entryPoints":[{"type":"desktop-widget","source":"W.qml"}]})");
    const PluginManifest one(explicitOne, explicitOne + QStringLiteral("/manifest.json"));
    QVERIFY2(one.valid(), qUtf8Printable(one.error()));
    QCOMPARE(one.api(), 1);

    // A string is accepted too, so `"api": "1"` does not silently mean unset
    const auto stringApi = writePlugin(QStringLiteral("api-string"),
        R"({"name":"String","author":"a","api":"1","entryPoints":[{"type":"desktop-widget","source":"W.qml"}]})");
    const PluginManifest stringManifest(stringApi, stringApi + QStringLiteral("/manifest.json"));
    QVERIFY2(stringManifest.valid(), qUtf8Printable(stringManifest.error()));
    QCOMPARE(stringManifest.api(), 1);
}

void TestPlugins::manifestRejectsNewerApi() {
    const auto dir = writePlugin(QStringLiteral("api-new"),
        R"({"name":"New","author":"a","api":2,"entryPoints":[{"type":"desktop-widget","source":"W.qml"}]})");
    const PluginManifest manifest(dir, dir + QStringLiteral("/manifest.json"));

    QVERIFY(!manifest.valid());
    QVERIFY(manifest.error().contains(QStringLiteral("plugin API 2")));

    const auto zero = writePlugin(QStringLiteral("api-zero"),
        R"({"name":"Zero","author":"a","api":0,"entryPoints":[{"type":"desktop-widget","source":"W.qml"}]})");
    const PluginManifest zeroManifest(zero, zero + QStringLiteral("/manifest.json"));
    QVERIFY(!zeroManifest.valid());
}

void TestPlugins::dataDirFollowsId() {
    const auto dir = writePlugin(QStringLiteral("datadir"),
        R"({"name":"DataDir","author":"SomeAuthor","entryPoints":[{"type":"desktop-widget","source":"W.qml"}]})");
    const PluginManifest manifest(dir, dir + QStringLiteral("/manifest.json"));
    QVERIFY2(manifest.valid(), qUtf8Printable(manifest.error()));

    const auto expected = m_root->path() + QStringLiteral("/data/caelestia/plugin-data/someauthor/datadir");
    QCOMPARE(manifest.dataDir(), expected);

    // Only created when the plugin asks for it
    QVERIFY(!QFileInfo::exists(expected));
    QCOMPARE(manifest.ensureDataDir(), expected);
    QVERIFY(QFileInfo(expected).isDir());
}

void TestPlugins::settingsRoundTrip() {
    TestSettings settings;
    settings.componentComplete();

    QCOMPARE(settings.toMap().value(QStringLiteral("count")).toInt(), 3);
    QCOMPARE(settings.toMap().value(QStringLiteral("enabled")).toBool(), true);

    settings.load({ { QStringLiteral("count"), 7 }, { QStringLiteral("enabled"), false },
        { QStringLiteral("sub"), QVariantMap{ { QStringLiteral("x"), 42 } } } });

    QCOMPARE(settings.count(), 7);
    QVERIFY(!settings.enabled());
    QCOMPARE(settings.toMap().value(QStringLiteral("sub")).toMap().value(QStringLiteral("x")).toInt(), 42);
    QVERIFY(settings.keys().contains(QStringLiteral("count")));
    QVERIFY(settings.keys().contains(QStringLiteral("enabled")));
    // Groups are flattened to dotted leaf paths so the default settings UI can render their rows
    QVERIFY(settings.keys().contains(QStringLiteral("sub.x")));
    QVERIFY(!settings.keys().contains(QStringLiteral("sub")));
    QCOMPARE(settings.flatValues().value(QStringLiteral("sub.x")).toInt(), 42);
    QCOMPARE(settings.values().value(QStringLiteral("sub")).toMap().value(QStringLiteral("x")).toInt(), 42);
}

void TestPlugins::settingsNestedPaths() {
    TestSettings settings;
    settings.sub()->componentComplete();
    settings.componentComplete();

    auto* const sub = qobject_cast<TestSubSettings*>(settings.sub());
    QVERIFY(sub);

    const QStringList expectedKeys{ QStringLiteral("count"), QStringLiteral("enabled"), QStringLiteral("sub.x") };
    QCOMPARE(settings.keys(), expectedKeys);
    QCOMPARE(settings.value(QStringLiteral("sub.x")).toInt(), 1);
    QVERIFY(settings.defaultValue(QStringLiteral("sub.x")).isValid());
    QCOMPARE(settings.defaultValue(QStringLiteral("sub.x")).toInt(), 1);
    QVERIFY(!settings.isModified(QStringLiteral("sub.x")));

    QVERIFY(settings.setValue(QStringLiteral("sub.x"), 9));
    QCOMPARE(sub->x(), 9);
    QVERIFY(settings.isModified(QStringLiteral("sub.x")));
    QCOMPARE(settings.flatValues().value(QStringLiteral("sub.x")).toInt(), 9);

    QVERIFY(settings.reset(QStringLiteral("sub.x")));
    QCOMPARE(sub->x(), 1);
    QVERIFY(!settings.isModified(QStringLiteral("sub.x")));

    QVERIFY(settings.setValue(QStringLiteral("count"), 8));
    QVERIFY(settings.isModified(QStringLiteral("count")));
    settings.resetAll();
    QCOMPARE(settings.count(), 3);
    QVERIFY(!settings.isModified(QStringLiteral("count")));
}

void TestPlugins::settingsValidatesValues() {
    TestSettings settings;
    settings.sub()->componentComplete();
    settings.componentComplete();

    auto* const sub = qobject_cast<TestSubSettings*>(settings.sub());
    QVERIFY(sub);

    SettingMeta countMeta;
    settings.registerMeta(QStringLiteral("count"), &countMeta);
    countMeta.setMin(1);
    countMeta.setMax(5);

    settings.load({ { QStringLiteral("count"), 99 }, { QStringLiteral("enabled"), QStringLiteral("nope") },
        { QStringLiteral("sub"), QVariantMap{ { QStringLiteral("x"), QStringLiteral("nope") } } } });

    // Out of range values are clamped; wrong types keep the declared default
    QCOMPARE(settings.count(), 5);
    QCOMPARE(settings.enabled(), true);
    QCOMPARE(sub->x(), 1);

    const auto warnings = settings.warnings().join(QLatin1Char('\n'));
    QVERIFY2(warnings.contains(QStringLiteral("count: 99 is outside [1, 5], using 5")), qPrintable(warnings));
    QVERIFY2(warnings.contains(QStringLiteral("enabled: expected a boolean")), qPrintable(warnings));
    QVERIFY2(warnings.contains(QStringLiteral("sub.x: expected an integer")), qPrintable(warnings));

    // A valid load replaces the warnings and accepts negative ranges and a max of zero
    SettingMeta offsetMeta;
    settings.registerMeta(QStringLiteral("count"), &offsetMeta);
    offsetMeta.setMin(-10);
    offsetMeta.setMax(0);

    settings.load({ { QStringLiteral("count"), -4 } });
    QCOMPARE(settings.count(), -4);
    QVERIFY(settings.warnings().isEmpty());

    settings.load({ { QStringLiteral("count"), -20 } });
    QCOMPARE(settings.count(), -10);
    QVERIFY(settings.warnings().join(QLatin1Char('\n')).contains(QStringLiteral("using -10")));
}

void TestPlugins::settingsReportsMetaProblems() {
    TestSettings settings;
    settings.sub()->componentComplete();
    settings.componentComplete();

    SettingMeta meta;
    settings.registerMeta(QStringLiteral("enabled"), &meta);
    meta.setProperty("inputType", QVariant::fromValue(static_cast<int>(SettingMeta::Slider)));
    meta.setMin(10);
    meta.setMax(1);

    const auto warnings = settings.warnings().join(QLatin1Char('\n'));
    QVERIFY2(warnings.contains(QStringLiteral("enabled: slider input needs a numeric property")), qPrintable(warnings));
    QVERIFY2(warnings.contains(QStringLiteral("enabled: min (10) is greater than max (1)")), qPrintable(warnings));

    QVERIFY(meta.hasMin());
    QVERIFY(meta.hasMax());

    // A dropdown is an option list too, so it reports the same problem when it has none
    SettingMeta dropdown;
    dropdown.setProperty("inputType", QVariant::fromValue(static_cast<int>(SettingMeta::Dropdown)));
    settings.registerMeta(QStringLiteral("sub"), &dropdown);
    QVERIFY2(settings.warnings().join(QLatin1Char('\n')).contains(QStringLiteral("sub: dropdown needs options")),
        qPrintable(settings.warnings().join(QLatin1Char('\n'))));

    SettingMeta unset;
    QVERIFY(!unset.hasMin());
    QVERIFY(!unset.hasMax());
    unset.setMax(0);
    QVERIFY(unset.hasMax());
    QCOMPARE(unset.max(), 0);
}

void TestPlugins::settingsChangedSignal() {
    TestSettings settings;
    settings.componentComplete();

    QSignalSpy spy(&settings, &SettingsObject::changed);
    settings.setCount(8);
    QCOMPARE(spy.count(), 1);

    settings.setCount(8);
    QCOMPARE(spy.count(), 1);
}

void TestPlugins::configKeepsStateOnNonObjectRoot() {
    writeFile(configPath(), R"({"enabled":["a/b"],"path":[],"settings":{"a/b":{"x":1}}})");

    Plugins plugins;
    plugins.componentComplete();

    QVERIFY(plugins.enabled().contains(QStringLiteral("a/b")));

    writeFile(configPath(), "[]");
    plugins.reload();

    QVERIFY(plugins.enabled().contains(QStringLiteral("a/b")));
    QCOMPARE(readFile(configPath()).trimmed(), QByteArray("[]"));
}

void TestPlugins::configKeepsStateOnBrokenJson() {
    writeFile(configPath(), R"({"enabled":["a/b"]})");

    Plugins plugins;
    plugins.componentComplete();
    QVERIFY(plugins.enabled().contains(QStringLiteral("a/b")));

    writeFile(configPath(), "{not json");
    plugins.reload();
    QVERIFY(plugins.enabled().contains(QStringLiteral("a/b")));
}

void TestPlugins::configSavesJsonObject() {
    Plugins plugins;
    plugins.componentComplete();

    plugins.setEnabled({ QStringLiteral("author/plugin") });

    QTRY_VERIFY_WITH_TIMEOUT(QFile::exists(configPath()), 3000);

    const auto doc = QJsonDocument::fromJson(readFile(configPath()));
    QVERIFY(doc.isObject());
    QCOMPARE(
        doc.object().value(QStringLiteral("enabled")).toArray().first().toString(), QStringLiteral("author/plugin"));
    QVERIFY(doc.object().value(QStringLiteral("settings")).isObject());
}

void TestPlugins::configPersistsAutoUpdate() {
    {
        Plugins plugins;
        plugins.componentComplete();
        QVERIFY(!plugins.autoUpdate());

        QSignalSpy spy(&plugins, &Plugins::autoUpdateChanged);
        plugins.setAutoUpdate(true);
        QCOMPARE(spy.count(), 1);
        QTRY_VERIFY_WITH_TIMEOUT(QJsonDocument::fromJson(readFile(configPath())).object().value(QStringLiteral("autoUpdate")).toBool(), 3000);
    }

    // Read back by a fresh instance, as after a restart
    Plugins plugins;
    plugins.componentComplete();
    QVERIFY(plugins.autoUpdate());

    // Off again: the key is dropped, so a config that never used it is unchanged
    plugins.setAutoUpdate(false);
    QTRY_VERIFY_WITH_TIMEOUT(!QJsonDocument::fromJson(readFile(configPath())).object().contains(QStringLiteral("autoUpdate")), 3000);
}

void TestPlugins::manifestParsesSettingsMigrations() {
    const auto dir = writePlugin(QStringLiteral("migrate-ok"),
        R"({"name":"New","author":"a","entryPoints":[{"type":"custom","source":"S.qml"}],
            "migrateSettingsFrom":[
                {"id":"A/Old","keys":["x","group.y"]},
                {"id":"a/other","keys":{"filters.sort":"wall.sort"}}
            ]})");
    const PluginManifest manifest(dir, dir + QStringLiteral("/manifest.json"));
    QVERIFY2(manifest.valid(), qUtf8Printable(manifest.error()));

    const auto migrations = manifest.settingsMigrations();
    QCOMPARE(migrations.size(), 2);
    QCOMPARE(migrations[0].id, QStringLiteral("a/old"));
    QCOMPARE(migrations[0].keys.size(), 2);
    QCOMPARE(migrations[0].keys[1].first, QStringLiteral("group.y"));
    QCOMPARE(migrations[0].keys[1].second, QStringLiteral("group.y"));
    QCOMPARE(migrations[1].keys[0].first, QStringLiteral("filters.sort"));
    QCOMPARE(migrations[1].keys[0].second, QStringLiteral("wall.sort"));

    const auto bad = writePlugin(QStringLiteral("migrate-bad"),
        R"({"name":"Bad","author":"a","entryPoints":[{"type":"custom","source":"S.qml"}],
            "migrateSettingsFrom":[{"id":"noslash","keys":["x"]}]})");
    const PluginManifest badManifest(bad, bad + QStringLiteral("/manifest.json"));
    QVERIFY(!badManifest.valid());
    QVERIFY(badManifest.error().contains(QStringLiteral("migrateSettingsFrom")));
}

void TestPlugins::settingsMigrateOnceFromReplacedPlugins() {
    const auto dir = dataDir() + QStringLiteral("/newplugin");
    QDir().mkpath(dir);
    writeFile(dir + QStringLiteral("/manifest.json"),
        R"({"name":"newplugin","author":"a","entryPoints":[{"type":"custom","source":"S.qml"}],
            "migrateSettingsFrom":[
                {"id":"a/first","keys":{"token":"token","filters.sort":"wall.sort","shared":"shared"}},
                {"id":"a/second","keys":["shared","missing"]}
            ]})");
    writeFile(configPath(), R"({"enabled":[],"settings":{
        "a/first":{"token":"secret","filters":{"sort":"toplist","nsfw":true},"shared":"from-first"},
        "a/second":{"shared":"from-second"}
    }})");

    {
        Plugins plugins;
        plugins.componentComplete();
        QTRY_VERIFY_WITH_TIMEOUT(
            QJsonDocument::fromJson(readFile(configPath())).object().value(QStringLiteral("settings")).toObject().contains(
                QStringLiteral("a/newplugin")),
            3000);
    }

    auto settings = QJsonDocument::fromJson(readFile(configPath())).object().value(QStringLiteral("settings")).toObject();
    const auto migrated = settings.value(QStringLiteral("a/newplugin")).toObject();
    QCOMPARE(migrated.value(QStringLiteral("token")).toString(), QStringLiteral("secret"));
    QCOMPARE(migrated.value(QStringLiteral("wall")).toObject().value(QStringLiteral("sort")).toString(),
        QStringLiteral("toplist"));
    QCOMPARE(migrated.value(QStringLiteral("shared")).toString(), QStringLiteral("from-first"));
    QVERIFY(!migrated.contains(QStringLiteral("missing")));
    QVERIFY(!migrated.contains(QStringLiteral("filters"))); // only listed paths move
    // The old plugins keep their settings
    QCOMPARE(settings.value(QStringLiteral("a/first")).toObject().value(QStringLiteral("token")).toString(),
        QStringLiteral("secret"));

    // Once the new id has settings, a changed source is never copied again
    auto first = settings.value(QStringLiteral("a/first")).toObject();
    first.insert(QStringLiteral("token"), QStringLiteral("rotated"));
    settings.insert(QStringLiteral("a/first"), first);
    QJsonObject root;
    root.insert(QStringLiteral("enabled"), QJsonArray());
    root.insert(QStringLiteral("settings"), settings);
    writeFile(configPath(), QJsonDocument(root).toJson());

    Plugins again;
    again.componentComplete();
    PluginManifest* manifest = nullptr;
    for (const auto& entry : again.plugins())
        if (auto* const candidate = entry.value<PluginManifest*>(); candidate && candidate->id() == QStringLiteral("a/newplugin"))
            manifest = candidate;
    QVERIFY(manifest);
    QCOMPARE(manifest->settingsValues().value(QStringLiteral("token")).toString(), QStringLiteral("secret"));
}

void TestPlugins::settingsMigrateIntoUnsavedKeysOnly() {
    // A plugin that already has saved settings still picks up a source added in a later version,
    // but only for keys it has not saved.
    const auto dir = dataDir() + QStringLiteral("/grown");
    QDir().mkpath(dir);
    writeFile(dir + QStringLiteral("/manifest.json"),
        R"({"name":"grown","author":"a","entryPoints":[{"type":"custom","source":"S.qml"}],
            "migrateSettingsFrom":[{"id":"a/merged","keys":{"limit":"merged.limit","action":"merged.action"}}]})");
    writeFile(configPath(), R"({"enabled":[],"settings":{
        "a/grown":{"hidden":["x"],"merged":{"action":"mine"}},
        "a/merged":{"limit":7,"action":"theirs"}
    }})");

    Plugins plugins;
    plugins.componentComplete();
    PluginManifest* manifest = nullptr;
    for (const auto& entry : plugins.plugins())
        if (auto* const candidate = entry.value<PluginManifest*>(); candidate && candidate->id() == QStringLiteral("a/grown"))
            manifest = candidate;
    QVERIFY(manifest);

    const auto values = manifest->settingsValues();
    QCOMPARE(values.value(QStringLiteral("hidden")).toList().size(), 1);
    QCOMPARE(values.value(QStringLiteral("merged")).toMap().value(QStringLiteral("limit")).toInt(), 7);
    QCOMPARE(values.value(QStringLiteral("merged")).toMap().value(QStringLiteral("action")).toString(), QStringLiteral("mine"));
}

void TestPlugins::reloadPluginBumpsGeneration() {
    const auto id = QStringLiteral("author/reload");
    const auto dir = dataDir() + QStringLiteral("/reload");
    QDir().mkpath(dir);
    writeFile(dir + QStringLiteral("/manifest.json"),
        R"({"name":"reload","author":"author","entryPoints":[{"type":"desktop-widget","source":"W.qml"}]})");
    writeFile(dir + QStringLiteral("/W.qml"), "import QtQuick\n\nItem {}\n");
    writeFile(configPath(), R"({"enabled":["author/reload"]})");

    Plugins plugins;
    plugins.componentComplete();

    PluginManifest* manifest = nullptr;
    for (const auto& entry : plugins.plugins()) {
        auto* const candidate = entry.value<PluginManifest*>();
        if (candidate && candidate->id() == id)
            manifest = candidate;
    }

    QVERIFY(manifest);
    QVERIFY(manifest->valid());
    QVERIFY(manifest->enabled());

    // Enabled plugins are registered on the first scan, so they already have a generation
    QVERIFY(manifest->generation() > 0);
    const int before = manifest->generation();

    plugins.reloadPlugin(id);
    QVERIFY(manifest->generation() > before);

    // Unknown ids warn instead of crashing
    plugins.reloadPlugin(QStringLiteral("nobody/nothing"));
}

void TestPlugins::entryPointsFollowPluginChanges() {
    const auto id = QStringLiteral("author/points");
    const auto dir = dataDir() + QStringLiteral("/points");
    QDir().mkpath(dir);
    writeFile(dir + QStringLiteral("/manifest.json"),
        R"({"name":"points","author":"author","entryPoints":[
            {"type":"bar-entry","source":"B.qml","properties":{"name":"bar"}},
            {"type":"status-icon","source":"S.qml","properties":{"name":"status"}}
        ]})");
    writeFile(dir + QStringLiteral("/B.qml"), "import QtQuick\n\nItem {}\n");
    writeFile(dir + QStringLiteral("/S.qml"), "import QtQuick\n\nItem {}\n");
    writeFile(configPath(), R"({"enabled":["author/points"]})");

    Plugins plugins;
    plugins.componentComplete();

    QCOMPARE(plugins.__entryPoints(EntryPointType::BarEntry).size(), 1);
    QCOMPARE(
        plugins.__entryPoints(EntryPointType::BarEntry).first().properties().value(QStringLiteral("name")).toString(),
        QStringLiteral("bar"));
    QCOMPARE(plugins.__entryPoints(EntryPointType::StatusIcon).size(), 1);

    // The lists are cached per revision, so an edited manifest has to be visible to the next call
    writeFile(dir + QStringLiteral("/manifest.json"),
        R"({"name":"points","author":"author","entryPoints":[
            {"type":"status-icon","source":"S.qml","properties":{"name":"status"}},
            {"type":"status-icon","source":"B.qml","properties":{"name":"status2"}}
        ]})");
    plugins.reloadPlugin(id);

    QCOMPARE(plugins.__entryPoints(EntryPointType::BarEntry).size(), 0);
    QCOMPARE(plugins.__entryPoints(EntryPointType::StatusIcon).size(), 2);

    // Disabling drops them without touching the files
    plugins.setPluginEnabled(id, false);
    QCOMPARE(plugins.__entryPoints(EntryPointType::StatusIcon).size(), 0);
}

namespace {

// Generation and counters of the first pass the watcher triggers after a file edit. Watches are
// collected rather than read from the property, since the burst that follows one save can produce
// a second pass whose counters would hide the one the test is about.
struct WatcherPass {
    QList<QVariantMap> passes;

    explicit WatcherPass(Plugins& plugins) {
        QObject::connect(&plugins, &Plugins::scanStatsChanged, &plugins, [this, &plugins] {
            if (plugins.scanStats().value(QStringLiteral("trigger")).toString() == QStringLiteral("watch"))
                passes.append(plugins.scanStats());
        });
    }

    [[nodiscard]] QVariantMap first() const { return passes.value(0); }
};

} // namespace

void TestPlugins::rescanOnlyTouchesTheEditedPlugin() {
    const auto aId = QStringLiteral("author/alpha");
    const auto bId = QStringLiteral("author/beta");

    for (const auto& name : { QStringLiteral("alpha"), QStringLiteral("beta") }) {
        const auto dir = dataDir() + QLatin1Char('/') + name;
        QDir().mkpath(dir);
        writeFile(dir + QStringLiteral("/manifest.json"),
            QStringLiteral(
                R"({"name":"%1","author":"author","entryPoints":[{"type":"desktop-widget","source":"W.qml"}]})")
                .arg(name)
                .toUtf8());
        writeFile(dir + QStringLiteral("/W.qml"), "import QtQuick\n\nItem {}\n");
        writeFile(dir + QStringLiteral("/Extra.qml"), "import QtQuick\n\nItem {}\n");
    }

    writeFile(configPath(), R"({"enabled":["author/alpha","author/beta"]})");

    Plugins plugins;
    plugins.componentComplete();

    PluginManifest* alpha = nullptr;
    PluginManifest* beta = nullptr;
    for (const auto& entry : plugins.plugins()) {
        auto* const candidate = entry.value<PluginManifest*>();
        if (!candidate)
            continue;
        if (candidate->id() == aId)
            alpha = candidate;
        else if (candidate->id() == bId)
            beta = candidate;
    }

    QVERIFY(alpha);
    QVERIFY(beta);

    const int alphaBefore = alpha->generation();
    const int betaBefore = beta->generation();
    QVERIFY(alphaBefore > 0);
    QVERIFY(betaBefore > 0);

    WatcherPass pass(plugins);

    // One plugin's file moves; the other must not be scanned at all
    writeFile(dataDir() + QStringLiteral("/beta/W.qml"), "import QtQuick\n\nItem {\n    property int x: 1\n}\n");

    QTRY_VERIFY_WITH_TIMEOUT(!pass.passes.isEmpty(), 5000);

    const auto first = pass.first();
    QCOMPARE(first.value(QStringLiteral("modulesScanned")).toInt(), 1);
    QCOMPARE(first.value(QStringLiteral("scanned")).toStringList(), QStringList{ bId });
    QCOMPARE(first.value(QStringLiteral("filesRead")).toInt(), 1);
    QCOMPARE(first.value(QStringLiteral("filesReused")).toInt(), 1);

    QVERIFY(beta->generation() > betaBefore);
    QCOMPARE(alpha->generation(), alphaBefore);
}

void TestPlugins::rewriteWithSameContentKeepsGeneration() {
    const auto id = QStringLiteral("author/touch");
    const auto dir = dataDir() + QStringLiteral("/touch");
    QDir().mkpath(dir);
    writeFile(dir + QStringLiteral("/manifest.json"),
        R"({"name":"touch","author":"author","entryPoints":[{"type":"desktop-widget","source":"W.qml"}]})");
    writeFile(dir + QStringLiteral("/W.qml"), "import QtQuick\n\nItem {}\n");
    writeFile(configPath(), R"({"enabled":["author/touch"]})");

    Plugins plugins;
    plugins.componentComplete();

    PluginManifest* manifest = nullptr;
    for (const auto& entry : plugins.plugins()) {
        auto* const candidate = entry.value<PluginManifest*>();
        if (candidate && candidate->id() == id)
            manifest = candidate;
    }

    QVERIFY(manifest);
    const int before = manifest->generation();
    QVERIFY(before > 0);

    WatcherPass pass(plugins);

    // Same bytes, newer mtime. The stamp misses, so the file is read again, but the hash matches
    // the one in the fingerprint and re-registering would be a no-op.
    const auto path = dir + QStringLiteral("/W.qml");
    writeFile(path, "import QtQuick\n\nItem {}\n");

    QFile file(path);
    QVERIFY(file.open(QIODevice::ReadWrite));
    QVERIFY(file.setFileTime(QDateTime::currentDateTime().addSecs(2), QFileDevice::FileModificationTime));
    file.close();

    QTRY_VERIFY_WITH_TIMEOUT(!pass.passes.isEmpty(), 5000);

    const auto first = pass.first();
    QCOMPARE(first.value(QStringLiteral("scanned")).toStringList(), QStringList{ id });
    QCOMPARE(first.value(QStringLiteral("filesRead")).toInt(), 1);
    QCOMPARE(first.value(QStringLiteral("filesReused")).toInt(), 0);

    QCOMPARE(manifest->generation(), before);
}

void TestPlugins::watcherRereadsAFileWhoseStatDidNotMove() {
    const auto id = QStringLiteral("author/samestat");
    const auto dir = dataDir() + QStringLiteral("/samestat");
    QDir().mkpath(dir);

    const auto path = dir + QStringLiteral("/W.qml");
    const QByteArray first = "import QtQuick\n\nItem { property int a: 1 }\n";
    const QByteArray second = "import QtQuick\n\nItem { property int a: 2 }\n";
    QCOMPARE(first.size(), second.size());

    writeFile(dir + QStringLiteral("/manifest.json"),
        R"({"name":"samestat","author":"author","entryPoints":[{"type":"desktop-widget","source":"W.qml"}]})");
    writeFile(path, first);
    writeFile(configPath(), R"({"enabled":["author/samestat"]})");

    Plugins plugins;
    plugins.componentComplete();

    PluginManifest* manifest = nullptr;
    for (const auto& entry : plugins.plugins()) {
        auto* const candidate = entry.value<PluginManifest*>();
        if (candidate && candidate->id() == id)
            manifest = candidate;
    }

    QVERIFY(manifest);
    const int before = manifest->generation();
    QVERIFY(before > 0);

    WatcherPass pass(plugins);

    // Same length, and the mtime is put back to what it was, so the stamp matches on both fields
    // while the content differs. Only the watcher knows the file changed.
    QFileInfo info(path);
    const auto mtime = info.lastModified();
    writeFile(path, second);

    QFile file(path);
    QVERIFY(file.open(QIODevice::ReadWrite));
    QVERIFY(file.setFileTime(mtime, QFileDevice::FileModificationTime));
    file.close();

    QTRY_VERIFY_WITH_TIMEOUT(!pass.passes.isEmpty(), 5000);

    const auto firstPass = pass.first();
    QCOMPARE(firstPass.value(QStringLiteral("scanned")).toStringList(), QStringList{ id });
    QCOMPARE(firstPass.value(QStringLiteral("filesRead")).toInt(), 1);
    QVERIFY(manifest->generation() > before);
}

void TestPlugins::fiveEntryPointsReloadWithinAFrame() {
    // Synthetic fixture for the "a reload must not drop a frame" rule: five entry points, each
    // with its own source, and repeated reloads. What blocks the GUI thread is the synchronous
    // part of the pass (discovery, the plugin's scan, re-registering its types) - compiling the
    // entry points themselves is asynchronous and does not show up here.
    const auto id = QStringLiteral("author/five");
    const auto dir = dataDir() + QStringLiteral("/five");
    QDir().mkpath(dir);

    QStringList entryPoints;
    for (int i = 0; i < 5; ++i) {
        entryPoints.append(
            QStringLiteral(R"({"type":"bar-entry","source":"E%1.qml","properties":{"name":"e%1"}})").arg(i));
        writeFile(dir + QStringLiteral("/E%1.qml").arg(i), "import QtQuick\n\nItem {}\n");
    }

    writeFile(dir + QStringLiteral("/manifest.json"),
        QStringLiteral(R"({"name":"five","author":"author","entryPoints":[%1]})").arg(entryPoints.join(u',')).toUtf8());
    writeFile(configPath(), R"({"enabled":["author/five"]})");

    Plugins plugins;
    plugins.componentComplete();

    PluginManifest* manifest = nullptr;
    for (const auto& entry : plugins.plugins()) {
        auto* const candidate = entry.value<PluginManifest*>();
        if (candidate && candidate->id() == id)
            manifest = candidate;
    }

    QVERIFY(manifest);
    QCOMPARE(plugins.__entryPoints(EntryPointType::BarEntry).size(), 5);

    const int before = manifest->generation();
    int worst = 0;

    for (int i = 0; i < 10; ++i) {
        writeFile(dir + QStringLiteral("/E1.qml"),
            QStringLiteral("import QtQuick\n\nItem {\n    property int round: %1\n}\n").arg(i).toUtf8());

        // reloadPlugin is the explicit path: it must not trust a stamp, so all five are read.
        // The stamp fast path is what rescanOnlyTouchesTheEditedPlugin covers.
        plugins.reloadPlugin(id);

        const auto stats = plugins.scanStats();
        QCOMPARE(stats.value(QStringLiteral("trigger")).toString(), QStringLiteral("reload-plugin"));
        QCOMPARE(stats.value(QStringLiteral("partial")).toBool(), true);
        QCOMPARE(stats.value(QStringLiteral("modulesScanned")).toInt(), 1);
        QCOMPARE(stats.value(QStringLiteral("scanned")).toStringList(), QStringList{ id });
        QCOMPARE(stats.value(QStringLiteral("filesRead")).toInt(), 5);

        worst = qMax(worst, stats.value(QStringLiteral("durationMs")).toInt());
    }

    // 16 ms is one frame at 60 Hz; a five file scan against a temp dir is a fraction of that
    QVERIFY2(worst < 16, qPrintable(QStringLiteral("worst reload took %1 ms").arg(worst)));
    QCOMPARE(manifest->generation(), before + 10);
}

void TestPlugins::removingATypeIsReportedAsUnfixable() {
    const auto id = QStringLiteral("author/leak");
    const auto dir = dataDir() + QStringLiteral("/leak");
    QDir().mkpath(dir);

    writeFile(dir + QStringLiteral("/manifest.json"),
        R"({"name":"leak","author":"author","entryPoints":[{"type":"desktop-widget","source":"A.qml"}]})");
    writeFile(dir + QStringLiteral("/A.qml"), "import QtQuick\n\nItem {}\n");
    writeFile(dir + QStringLiteral("/B.qml"), "import QtQuick\n\nItem {}\n");
    writeFile(configPath(), R"({"enabled":["author/leak"]})");

    Plugins plugins;
    plugins.componentComplete();

    PluginManifest* manifest = nullptr;
    for (const auto& entry : plugins.plugins()) {
        auto* const candidate = entry.value<PluginManifest*>();
        if (candidate && candidate->id() == id)
            manifest = candidate;
    }

    QVERIFY(manifest);
    QVERIFY(manifest->warnings().isEmpty());

    // Qt keeps the registration, so the type stays resolvable against a file that is gone. The
    // plugin has to say so instead of silently leaving broken imports behind.
    QVERIFY(QFile::remove(dir + QStringLiteral("/B.qml")));
    plugins.reloadPlugin(id);

    const auto warnings = manifest->warnings().join(u' ');
    QVERIFY2(warnings.contains(QStringLiteral("Registered QML types are gone: B")), qPrintable(warnings));
    QVERIFY(warnings.contains(QStringLiteral("restart")));
}

void TestPlugins::entryPointErrorsAreTracked() {
    const auto dir = writePlugin(QStringLiteral("errors"),
        R"({"name":"Errors","author":"a","entryPoints":[{"type":"desktop-widget","source":"W.qml"}]})");
    PluginManifest manifest(dir, dir + QStringLiteral("/manifest.json"));
    QSignalSpy spy(&manifest, &PluginManifest::entryPointErrorsChanged);

    manifest.setEntryPointError(1, QStringLiteral("first failure"));
    manifest.setEntryPointError(2, QStringLiteral("second failure"));
    QCOMPARE(spy.count(), 2);
    QCOMPARE(manifest.entryPointErrors(),
        (QStringList{ QStringLiteral("first failure"), QStringLiteral("second failure") }));

    // Re-reporting the same message for the same loader is not a change
    manifest.setEntryPointError(1, QStringLiteral("first failure"));
    QCOMPARE(spy.count(), 2);

    // Several live copies of one entry point with the same problem collapse into one row
    manifest.setEntryPointError(3, QStringLiteral("first failure"));
    QCOMPARE(manifest.entryPointErrors(),
        (QStringList{ QStringLiteral("first failure"), QStringLiteral("second failure") }));

    manifest.clearEntryPointError(1);
    manifest.clearEntryPointError(3);
    QCOMPARE(manifest.entryPointErrors(), (QStringList{ QStringLiteral("second failure") }));

    // A new generation recreates every loader, so old failures must not linger
    manifest.setGeneration(manifest.generation() + 1);
    QVERIFY(manifest.entryPointErrors().isEmpty());
}

void TestPlugins::injectedPropertiesOnlyUseOwnProperties() {
    TestDeclaresProperties object;

    // Declared by the object itself: manifest properties may be injected.
    QVERIFY(EntryPointLoader::declaresProperty(&object, QStringLiteral("name")));
    // Inherited from QObject: `properties.layer`-style host metadata must not overwrite base
    // properties (the real bug: Item.layer silently swallowed the desktop-widget layer value).
    QVERIFY(!EntryPointLoader::declaresProperty(&object, QStringLiteral("objectName")));
    // Not a property at all.
    QVERIFY(!EntryPointLoader::declaresProperty(&object, QStringLiteral("layer")));
    QVERIFY(!EntryPointLoader::declaresProperty(nullptr, QStringLiteral("name")));
}

void TestPlugins::injectPropertiesOnlyWritesDeclaredProperties() {
    EntryPointLoader loader;
    TestDeclaresProperties object;

    const auto injected = loader.injectProperties(&object, {
                                                               { QStringLiteral("value"), QStringLiteral("injected") },
                                                               { QStringLiteral("name"), QStringLiteral("ignored") },
                                                               { QStringLiteral("missing"), 1 },
                                                           });

    // `name` is declared but read-only, so it is skipped along with the unknown property. A host
    // injection must never abort on a property the plugin item does not accept.
    QCOMPARE(injected, (QStringList{ QStringLiteral("value") }));
    QCOMPARE(object.value(), QStringLiteral("injected"));
    QCOMPARE(object.name(), QStringLiteral("own"));
}

void TestPlugins::loaderSkipsReloadInDestroyedContext() {
    const auto file = m_root->path() + QStringLiteral("/Loaded.qml");
    QFile out(file);
    QVERIFY(out.open(QIODevice::WriteOnly));
    out.write("import QtQuick\nItem {}\n");
    out.close();

    QQmlEngine engine;
    auto* const tree = new QQmlContext(engine.rootContext());
    const std::unique_ptr<QQmlContext> context(new QQmlContext(tree));
    EntryPointLoader loader;
    QQmlEngine::setContextForObject(&loader, context.get());
    loader.componentComplete();

    // The QML tree holding the loader goes away first (a drawer closing, a plugin being removed)
    // while the loader is still connected to a plugin change that reloads it. Its context is then
    // invalid and has no engine; the reload used to compile against it and crash in
    // QQmlEngine::baseUrl.
    delete tree;
    QVERIFY(!context->isValid());
    loader.setSource(QUrl::fromLocalFile(file).toString());

    QVERIFY(loader.item() == nullptr);
}

void TestPlugins::loaderParentsItemBeforeCompletion() {
    const auto file = m_root->path() + QStringLiteral("/Parented.qml");
    QFile out(file);
    QVERIFY(out.open(QIODevice::WriteOnly));
    out.write("import QtQuick\nItem { property bool parentedOnCompletion: false\n"
              "Component.onCompleted: parentedOnCompletion = parent !== null }\n");
    out.close();

    QQmlEngine engine;
    EntryPointLoader loader;
    QQmlEngine::setContextForObject(&loader, engine.rootContext());
    loader.componentComplete();
    loader.setSource(QUrl::fromLocalFile(file).toString());

    // Like Loader: bindings that look up the window (a Menu lifting itself onto it) need the item
    // in place while it is created; a plugin's dropdown menus stayed invisible otherwise.
    QTRY_VERIFY(loader.item() != nullptr);
    QCOMPARE(loader.item()->property("parentedOnCompletion").toBool(), true);
}

void TestPlugins::installRejectsIdMismatch() {
    if (QStandardPaths::findExecutable(QStringLiteral("git")).isEmpty())
        QSKIP("git is not installed");

    const auto repo = makeRepo(QStringLiteral("mismatch"), QStringLiteral("actual"), QStringLiteral("plugin"));

    Plugins plugins;
    plugins.componentComplete();

    QSignalSpy spy(&plugins, &Plugins::installFinished);
    plugins.installPlugin(repo, {}, QStringLiteral("expected/plugin"));

    QTRY_COMPARE_WITH_TIMEOUT(spy.count(), 1, 20000);
    QCOMPARE(spy.first().at(1).toBool(), false);
    QVERIFY(spy.first().at(2).toString().contains(QStringLiteral("expected/plugin")));
    QVERIFY(!QFileInfo::exists(dataDir() + QStringLiteral("/expected-plugin")));
    QVERIFY(!plugins.installing());
}

void TestPlugins::installRejectsMissingRepository() {
    Plugins plugins;
    plugins.componentComplete();

    QSignalSpy spy(&plugins, &Plugins::installFinished);
    plugins.installPlugin(m_root->path() + QStringLiteral("/does-not-exist"), {}, QStringLiteral("a/b"));

    QTRY_COMPARE_WITH_TIMEOUT(spy.count(), 1, 20000);
    QCOMPARE(spy.first().at(1).toBool(), false);
    QVERIFY(!spy.first().at(2).toString().isEmpty());
    QVERIFY(!plugins.installing());
}

void TestPlugins::installSucceedsForLocalRepository() {
    if (QStandardPaths::findExecutable(QStringLiteral("git")).isEmpty())
        QSKIP("git is not installed");

    const auto repo = makeRepo(QStringLiteral("good"), QStringLiteral("author"), QStringLiteral("plugin"));

    Plugins plugins;
    plugins.componentComplete();

    QSignalSpy spy(&plugins, &Plugins::installFinished);
    plugins.installPlugin(repo, {}, QStringLiteral("author/plugin"));

    QTRY_COMPARE_WITH_TIMEOUT(spy.count(), 1, 20000);
    QVERIFY2(spy.first().at(1).toBool(), qUtf8Printable(spy.first().at(2).toString()));
    QVERIFY(QFile::exists(dataDir() + QStringLiteral("/author-plugin/manifest.json")));

    bool found = false;
    for (const auto& entry : plugins.plugins()) {
        auto* const plugin = entry.value<PluginManifest*>();
        QVERIFY(plugin);

        if (plugin->id() != QStringLiteral("author/plugin"))
            continue;

        found = true;

        // Installing never enables: plugins run arbitrary QML, so enabling stays a deliberate act
        QVERIFY(!plugin->enabled());
    }

    QVERIFY(found);
    QVERIFY(!plugins.enabled().contains(QStringLiteral("author/plugin")));
}

void TestPlugins::installIgnoresUserGitConfig() {
    if (QStandardPaths::findExecutable(QStringLiteral("git")).isEmpty())
        QSKIP("git is not installed");

    const auto repo = makeRepo(QStringLiteral("rewritten"), QStringLiteral("author"), QStringLiteral("rewritten"));

    // A user config that rewrites the repository to ssh, like the common
    // `url."git@github.com:".insteadOf https://github.com/`. Installs must not follow it: ssh is
    // not an allowed transport, so the clone failed with "transport 'ssh' not allowed".
    const auto gitConfig = m_root->path() + QStringLiteral("/config/git/config");
    writeFile(gitConfig, QStringLiteral("[url \"ssh://git.invalid%1\"]\n\tinsteadOf = %1\n").arg(repo).toUtf8());

    Plugins plugins;
    plugins.componentComplete();

    QSignalSpy spy(&plugins, &Plugins::installFinished);
    plugins.installPlugin(repo, {}, QStringLiteral("author/rewritten"));

    QTRY_COMPARE_WITH_TIMEOUT(spy.count(), 1, 20000);
    QFile::remove(gitConfig);
    QVERIFY2(spy.first().at(1).toBool(), qUtf8Printable(spy.first().at(2).toString()));
    QVERIFY(QFile::exists(dataDir() + QStringLiteral("/author-rewritten/manifest.json")));
}

namespace {

void commitAll(const QString& dir) {
    QProcess::execute(QStringLiteral("git"), { QStringLiteral("-C"), dir, QStringLiteral("add"), QStringLiteral("-A") });
    QProcess::execute(QStringLiteral("git"),
        { QStringLiteral("-C"), dir, QStringLiteral("-c"), QStringLiteral("user.email=test@example.com"),
            QStringLiteral("-c"), QStringLiteral("user.name=test"), QStringLiteral("commit"), QStringLiteral("-q"),
            QStringLiteral("-m"), QStringLiteral("more") });
}

} // namespace

void TestPlugins::installRejectsSymlinkedSubpath() {
    if (QStandardPaths::findExecutable(QStringLiteral("git")).isEmpty())
        QSKIP("git is not installed");

    // A directory outside the repository that a malicious index entry points the install at
    const auto victim = m_root->path() + QStringLiteral("/victim");
    QDir().mkpath(victim);
    writeFile(victim + QStringLiteral("/manifest.json"), R"({"name":"plugin","author":"author","version":"1.0.0"})");
    writeFile(victim + QStringLiteral("/secret.txt"), "keep me");

    const auto repo = makeRepo(QStringLiteral("symlinked-subpath"), QStringLiteral("author"), QStringLiteral("unused"));
    QDir().mkpath(repo + QStringLiteral("/plugins"));
    QVERIFY(QFile::link(victim, repo + QStringLiteral("/plugins/link")));
    commitAll(repo);

    Plugins plugins;
    plugins.componentComplete();

    QSignalSpy spy(&plugins, &Plugins::installFinished);
    plugins.installPlugin(repo, QStringLiteral("plugins/link"), QStringLiteral("author/plugin"));

    QTRY_COMPARE_WITH_TIMEOUT(spy.count(), 1, 20000);
    QVERIFY(!spy.first().at(1).toBool());
    // Refused by our own symlink check, or already by git's sparse checkout of the subdirectory
    const auto message = spy.first().at(2).toString();
    QVERIFY2(message.contains(QStringLiteral("symbolic link")) || message.contains(QStringLiteral("not a directory")),
        qUtf8Printable(message));
    QVERIFY(!QFileInfo::exists(dataDir() + QStringLiteral("/author-plugin")));
    QVERIFY(QFile::exists(victim + QStringLiteral("/secret.txt")));
}

void TestPlugins::installRejectsSymlinksLeavingThePlugin() {
    if (QStandardPaths::findExecutable(QStringLiteral("git")).isEmpty())
        QSKIP("git is not installed");

    const auto outside = m_root->path() + QStringLiteral("/outside.qml");
    writeFile(outside, "import QtQuick\nItem {}\n");

    // A link to a sibling inside the plugin is fine
    const auto okRepo = makeRepo(QStringLiteral("inner-link"), QStringLiteral("author"), QStringLiteral("inner"));
    writeFile(okRepo + QStringLiteral("/Real.qml"), "import QtQuick\nItem {}\n");
    QVERIFY(QFile::link(QStringLiteral("Real.qml"), okRepo + QStringLiteral("/Alias.qml")));
    commitAll(okRepo);

    // A link that leaves the plugin is not
    const auto badRepo = makeRepo(QStringLiteral("outer-link"), QStringLiteral("author"), QStringLiteral("outer"));
    QVERIFY(QFile::link(outside, badRepo + QStringLiteral("/Entry.qml")));
    commitAll(badRepo);

    Plugins plugins;
    plugins.componentComplete();
    QSignalSpy spy(&plugins, &Plugins::installFinished);

    plugins.installPlugin(okRepo, {}, QStringLiteral("author/inner"));
    QTRY_COMPARE_WITH_TIMEOUT(spy.count(), 1, 20000);
    QVERIFY2(spy.at(0).at(1).toBool(), qUtf8Printable(spy.at(0).at(2).toString()));

    plugins.installPlugin(badRepo, {}, QStringLiteral("author/outer"));
    QTRY_COMPARE_WITH_TIMEOUT(spy.count(), 2, 20000);
    QVERIFY(!spy.at(1).at(1).toBool());
    QVERIFY2(spy.at(1).at(2).toString().contains(QStringLiteral("Entry.qml")), qUtf8Printable(spy.at(1).at(2).toString()));
    QVERIFY(!QFileInfo::exists(dataDir() + QStringLiteral("/author-outer")));
}

void TestPlugins::installRejectsInsecureRepositoryUrls() {
    Plugins plugins;
    plugins.componentComplete();
    QSignalSpy spy(&plugins, &Plugins::installFinished);

    for (const auto& repo : { QStringLiteral("http://example.com/plugin.git"), QStringLiteral("git://example.com/plugin.git"),
             QStringLiteral("ssh://git@example.com/plugin.git"), QStringLiteral("git@github.com:author/plugin.git"),
             QStringLiteral("ext::sh -c touch% /tmp/pwned") }) {
        spy.clear();
        plugins.installPlugin(repo, {}, QStringLiteral("author/plugin"));
        QCOMPARE(spy.count(), 1);
        QVERIFY2(!spy.first().at(1).toBool(), qUtf8Printable(repo));
        QVERIFY(!plugins.installing());
    }
}

void TestPlugins::removeOnlyUnlinksASymlinkedPlugin() {
    // A developer links a working copy into the managed directory; removing it from Nexus must not
    // delete the working copy.
    const auto source = m_root->path() + QStringLiteral("/workcopy");
    QDir().mkpath(source);
    writeFile(source + QStringLiteral("/manifest.json"),
        R"({"name":"linked","author":"author","version":"1.0.0","entryPoints":[{"type":"custom","source":"S.qml"}]})");
    writeFile(source + QStringLiteral("/S.qml"), "import QtQuick\nQtObject {}\n");
    QVERIFY(QFile::link(source, dataDir() + QStringLiteral("/author-linked")));

    Plugins plugins;
    plugins.componentComplete();

    QVERIFY2(plugins.removePlugin(QStringLiteral("author/linked")), qUtf8Printable(plugins.removeError()));
    QVERIFY(!QFileInfo(dataDir() + QStringLiteral("/author-linked")).isSymLink());
    QVERIFY(!QFileInfo::exists(dataDir() + QStringLiteral("/author-linked")));
    QVERIFY(QFile::exists(source + QStringLiteral("/manifest.json")));
    QVERIFY(QFile::exists(source + QStringLiteral("/S.qml")));
}

void TestPlugins::updateReplacesThePluginAndKeepsItsState() {
    if (QStandardPaths::findExecutable(QStringLiteral("git")).isEmpty())
        QSKIP("git is not installed");

    const auto repo = makeRepo(QStringLiteral("updatable"), QStringLiteral("author"), QStringLiteral("updatable"));
    writeFile(configPath(), R"({"enabled":["author/updatable"],"settings":{"author/updatable":{"kept":true}}})");

    Plugins plugins;
    plugins.componentComplete();
    QSignalSpy spy(&plugins, &Plugins::installFinished);

    plugins.installPlugin(repo, {}, QStringLiteral("author/updatable"));
    QTRY_COMPARE_WITH_TIMEOUT(spy.count(), 1, 20000);
    QVERIFY2(spy.at(0).at(1).toBool(), qUtf8Printable(spy.at(0).at(2).toString()));
    QVERIFY(!spy.at(0).at(3).toBool());

    writeFile(repo + QStringLiteral("/manifest.json"), R"({"name":"updatable","author":"author","version":"2.0.0"})");
    writeFile(repo + QStringLiteral("/New.qml"), "import QtQuick\nItem {}\n");
    commitAll(repo);

    plugins.updatePlugin(repo, {}, QStringLiteral("author/updatable"));
    QTRY_COMPARE_WITH_TIMEOUT(spy.count(), 2, 20000);
    QVERIFY2(spy.at(1).at(1).toBool(), qUtf8Printable(spy.at(1).at(2).toString()));
    QVERIFY(spy.at(1).at(3).toBool());

    const auto dir = dataDir() + QStringLiteral("/author-updatable");
    QVERIFY(QFile::exists(dir + QStringLiteral("/New.qml")));
    QVERIFY(!QFileInfo::exists(dataDir() + QStringLiteral("/.author-updatable.old")));

    PluginManifest* manifest = nullptr;
    for (const auto& entry : plugins.plugins())
        if (auto* const candidate = entry.value<PluginManifest*>();
            candidate && candidate->id() == QStringLiteral("author/updatable"))
            manifest = candidate;
    QVERIFY(manifest);
    QCOMPARE(manifest->version(), QStringLiteral("2.0.0"));
    QVERIFY(manifest->enabled());
    QVERIFY(manifest->settingsValues().value(QStringLiteral("kept")).toBool());
}

void TestPlugins::failedUpdateKeepsTheInstalledVersion() {
    if (QStandardPaths::findExecutable(QStringLiteral("git")).isEmpty())
        QSKIP("git is not installed");

    const auto repo = makeRepo(QStringLiteral("hijacked"), QStringLiteral("author"), QStringLiteral("stable"));

    Plugins plugins;
    plugins.componentComplete();
    QSignalSpy spy(&plugins, &Plugins::installFinished);

    plugins.installPlugin(repo, {}, QStringLiteral("author/stable"));
    QTRY_COMPARE_WITH_TIMEOUT(spy.count(), 1, 20000);
    QVERIFY2(spy.at(0).at(1).toBool(), qUtf8Printable(spy.at(0).at(2).toString()));

    // The repository now ships something else under the same index entry
    writeFile(repo + QStringLiteral("/manifest.json"), R"({"name":"other","author":"someone","version":"9.0.0"})");
    commitAll(repo);

    plugins.updatePlugin(repo, {}, QStringLiteral("author/stable"));
    QTRY_COMPARE_WITH_TIMEOUT(spy.count(), 2, 20000);
    QVERIFY(!spy.at(1).at(1).toBool());

    const auto manifest =
        QJsonDocument::fromJson(readFile(dataDir() + QStringLiteral("/author-stable/manifest.json"))).object();
    QCOMPARE(manifest.value(QStringLiteral("name")).toString(), QStringLiteral("stable"));
    QCOMPARE(manifest.value(QStringLiteral("version")).toString(), QStringLiteral("1.0.0"));
    QVERIFY(!QFileInfo::exists(dataDir() + QStringLiteral("/.author-stable.old")));
    QVERIFY(!QFileInfo::exists(dataDir() + QStringLiteral("/.author-stable.install")));
}

void TestPlugins::updateRefusesALinkedPlugin() {
    const auto source = m_root->path() + QStringLiteral("/devcopy");
    QDir().mkpath(source);
    writeFile(source + QStringLiteral("/manifest.json"), R"({"name":"dev","author":"author","version":"1.0.0"})");
    QVERIFY(QFile::link(source, dataDir() + QStringLiteral("/author-dev")));

    Plugins plugins;
    plugins.componentComplete();
    QSignalSpy spy(&plugins, &Plugins::installFinished);

    plugins.updatePlugin(QStringLiteral("https://example.com/dev.git"), {}, QStringLiteral("author/dev"));
    QCOMPARE(spy.count(), 1);
    QVERIFY(!spy.first().at(1).toBool());
    QVERIFY(!plugins.installing());
    QVERIFY(QFileInfo(dataDir() + QStringLiteral("/author-dev")).isSymLink());
}

void TestPlugins::compareVersionsOrdersPluginVersions() {
    QVERIFY(Plugins::compareVersions(QStringLiteral("1.2.0"), QStringLiteral("1.10.0")) < 0);
    QVERIFY(Plugins::compareVersions(QStringLiteral("v2"), QStringLiteral("1.9.9")) > 0);
    QCOMPARE(Plugins::compareVersions(QStringLiteral("1.0"), QStringLiteral("1.0.0")), 0);
}

void TestPlugins::implicitImportWarningIgnoresCommentsAndStrings() {
    const auto dir = dataDir() + QStringLiteral("/prose");
    QDir().mkpath(dir);
    writeFile(dir + QStringLiteral("/manifest.json"),
        R"({"name":"prose","author":"author","entryPoints":[{"type":"custom","source":"Tab.qml"}]})");
    writeFile(dir + QStringLiteral("/Store.qml"), "import QtQuick\nQtObject {}\n");
    // Store only in a comment, a block comment and strings
    writeFile(dir + QStringLiteral("/Tab.qml"),
        "// the state lives in Store.qml\nimport QtQuick\n/* Store */\nItem {\n    property string a: \"Open Store\"\n"
        "    property string b: 'it\\'s the Store'\n    property string c: `Store ${1}`\n}\n");
    // Store used as a type
    writeFile(
        dir + QStringLiteral("/Uses.qml"), "import QtQuick\nItem {\n    property string s: \"//\"\n    Store {}\n}\n");
    writeFile(configPath(), R"({"enabled":["author/prose"]})");

    Plugins plugins;
    plugins.componentComplete();

    PluginManifest* manifest = nullptr;
    for (const auto& entry : plugins.plugins())
        if (auto* const candidate = entry.value<PluginManifest*>();
            candidate && candidate->id() == QStringLiteral("author/prose"))
            manifest = candidate;
    QVERIFY(manifest);

    const auto warnings = manifest->warnings().join(QLatin1Char('\n'));
    QVERIFY2(!warnings.contains(QStringLiteral("Tab.qml: implicit imports")), qPrintable(warnings));
    QVERIFY2(warnings.contains(QStringLiteral("Uses.qml: implicit imports are disabled. To use Store")),
        qPrintable(warnings));
}

QTEST_GUILESS_MAIN(TestPlugins)

#include "tst_plugins.moc"
