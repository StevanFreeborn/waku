#include "features/keymap/qml/keymap_service.h"

#include <QDir>
#include <QFile>
#include <QJSEngine>
#include <QMap>
#include <QQmlEngine>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QVariantMap>

#include "features/keymap/keymap_parser.h"
#include "features/keymap/keymap_types.h"

namespace waku::keymap {

namespace {

QString defaultKeysConfigPath() {
  const QString envHome = qEnvironmentVariable("WAKU_CONFIG_HOME");
  if (!envHome.isEmpty()) {
    return QDir(envHome).filePath(QStringLiteral("keys.conf"));
  }
  const QString home = QStandardPaths::writableLocation(QStandardPaths::HomeLocation);
  return QDir(home).filePath(QStringLiteral(".config/waku/keys.conf"));
}

QString formatKeyToken(const QString& token) {
  const QString t = token.trimmed().toLower();
  if (t == QLatin1String("oem_1")) return QStringLiteral(";");
  if (t == QLatin1String("oem_2")) return QStringLiteral("/");
  if (t == QLatin1String("oem_4")) return QStringLiteral("[");
  if (t == QLatin1String("oem_6")) return QStringLiteral("]");
  if (t == QLatin1String("oem_plus")) return QStringLiteral("=");
  if (t == QLatin1String("oem_minus")) return QStringLiteral("-");
  if (t == QLatin1String("oem_comma")) return QStringLiteral(",");
  if (t == QLatin1String("oem_period")) return QStringLiteral(".");
  if (t == QLatin1String("return")) return QStringLiteral("Enter");
  if (t == QLatin1String("alt")) return QStringLiteral("Alt");
  if (t == QLatin1String("ctrl")) return QStringLiteral("Ctrl");
  if (t == QLatin1String("shift")) return QStringLiteral("Shift");
  if (t == QLatin1String("win")) return QStringLiteral("Win");
  if (t == QLatin1String("left")) return QStringLiteral("Left");
  if (t == QLatin1String("right")) return QStringLiteral("Right");
  if (t == QLatin1String("up")) return QStringLiteral("Up");
  if (t == QLatin1String("down")) return QStringLiteral("Down");
  if (t.size() == 1) return t.toUpper();
  if (t.isEmpty()) return t;
  return t.at(0).toUpper() + t.mid(1);
}

QString formatDisplayKeys(const QString& keys) {
  const QStringList parts = keys.split(QLatin1Char('+'));
  QStringList formatted;
  formatted.reserve(parts.size());
  for (const QString& part : parts) {
    formatted.append(formatKeyToken(part));
  }
  return formatted.join(QStringLiteral(" + "));
}

QString formatDescription(const QString& command) {
  if (command == QLatin1String("waku:reload")) return QStringLiteral("Reload waku");
  if (command == QLatin1String("start \"\" wt")) return QStringLiteral("New Windows Terminal");
  if (command == QLatin1String("wakuc surface toggle keybinds"))
    return QStringLiteral("Toggle keybindings");
  if (command == QLatin1String("wakuc wallpaper gallery"))
    return QStringLiteral("Wallpaper picker");
  QString s = command;
  if (s.startsWith(QLatin1String("wakuc "))) s = s.mid(6);
  if (!s.isEmpty()) s[0] = s[0].toUpper();
  return s;
}

QMap<int, QString> extractLineSections(const QString& text) {
  QMap<int, QString> result;
  const QStringList lines = text.split(QRegularExpression(QStringLiteral("\\r?\\n")));
  bool seenShell = false;
  QString currentSection = QStringLiteral("GENERAL");
  QString pendingHeading;

  for (int i = 0; i < lines.size(); ++i) {
    const int lineNumber = i + 1;
    const QString line = lines.at(i).trimmed();
    if (line.isEmpty()) continue;
    if (line.startsWith(QLatin1String(".shell"))) {
      seenShell = true;
      continue;
    }
    if (line.startsWith(QLatin1Char('#'))) {
      if (!seenShell) continue;
      QString h = line;
      while (h.startsWith(QLatin1Char('#'))) h.remove(0, 1);
      const qsizetype colonIdx = h.indexOf(QLatin1Char(':'));
      if (colonIdx != -1) h = h.left(colonIdx);
      h = h.trimmed();
      if (!h.isEmpty() && h.size() <= 40) pendingHeading = h.toUpper();
      continue;
    }
    if (line.startsWith(QLatin1Char('.'))) continue;
    if (line.contains(QLatin1Char(':'))) {
      seenShell = true;
      if (!pendingHeading.isEmpty()) {
        currentSection = pendingHeading;
        pendingHeading.clear();
      }
      result.insert(lineNumber, currentSection);
    }
  }
  return result;
}

}  // namespace

KeymapService::KeymapService(QObject* parent) : QObject(parent), configPath_(defaultKeysConfigPath()) {
  loadFromFile();
  resetWatcher();
}

KeymapService* KeymapService::create(QQmlEngine* qmlEngine, QJSEngine* jsEngine) {
  Q_UNUSED(jsEngine);
  return new KeymapService(qmlEngine);
}

void KeymapService::setConfigPath(const QString& path) {
  const QString resolved = path.isEmpty() ? defaultKeysConfigPath() : path;
  if (configPath_ == resolved) return;
  configPath_ = resolved;
  emit configPathChanged();
  loadFromFile();
  resetWatcher();
}

void KeymapService::reload() {
  loadFromFile();
}

void KeymapService::resetWatcher() {
  watcher_.reset();
  if (configPath_.isEmpty()) return;
  watcher_ = std::make_unique<ConfigWatcher>(
      configPath_, [this]() { loadFromFile(); }, 250, this);
}

void KeymapService::loadFromFile() {
  bindings_.clear();
  sections_.clear();
  issues_.clear();

  QFile file(configPath_);
  if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) {
    emit bindingsChanged();
    return;
  }

  const QString text = QString::fromUtf8(file.readAll());
  const KeymapParseResult parsed = parseKeymap(text);
  const QMap<int, QString> lineSections = extractLineSections(text);

  for (const KeymapIssue& issue : parsed.issues) {
    issues_.append(issueText(issue));
  }

  QStringList sectionOrder;
  QMap<QString, QVariantList> grouped;

  for (const Binding& b : parsed.keymap.bindings) {
    QString cmd = b.command;
    if (cmd.isEmpty() && !b.rules.empty()) {
      cmd = QStringLiteral("Per-app (%1 rules)").arg(static_cast<int>(b.rules.size()));
    }
    const QString section = lineSections.value(b.line, QStringLiteral("GENERAL"));
    const QString displayKeys = formatDisplayKeys(b.keys);
    const QString desc = formatDescription(cmd);

    QVariantMap item;
    item.insert(QStringLiteral("keys"), b.keys);
    item.insert(QStringLiteral("displayKeys"), displayKeys);
    item.insert(QStringLiteral("command"), cmd);
    item.insert(QStringLiteral("description"), desc);
    item.insert(QStringLiteral("section"), section);
    item.insert(QStringLiteral("line"), b.line);
    bindings_.append(item);

    if (!grouped.contains(section)) sectionOrder.append(section);
    grouped[section].append(item);
  }

  for (const QString& title : sectionOrder) {
    QVariantMap sec;
    sec.insert(QStringLiteral("title"), title);
    sec.insert(QStringLiteral("items"), grouped.value(title));
    sections_.append(sec);
  }

  emit bindingsChanged();
}

}  // namespace waku::keymap
