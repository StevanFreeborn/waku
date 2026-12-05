#pragma once

#include <QtQml/qqmlregistration.h>

#include <QObject>
#include <QString>
#include <QStringList>
#include <QVariantList>
#include <memory>

#include "features/keymap/config_watcher.h"
#include "kernel/qt/sealed_singleton.h"

class QJSEngine;
class QQmlEngine;

namespace waku::keymap {

// Exposes the parsed `keys.conf` bindings and section headings to QML as `S.Keymap`,
// watching the file for live changes.
class KeymapService : public QObject {
  Q_OBJECT
  QML_NAMED_ELEMENT(Keymap)
  QML_SINGLETON
  QML_EXTENDED(waku::kernel::SealedSingleton)

  Q_PROPERTY(QString configPath READ configPath WRITE setConfigPath NOTIFY configPathChanged FINAL)
  Q_PROPERTY(QVariantList bindings READ bindings NOTIFY bindingsChanged FINAL)
  Q_PROPERTY(QVariantList sections READ sections NOTIFY bindingsChanged FINAL)
  Q_PROPERTY(QStringList issues READ issues NOTIFY bindingsChanged FINAL)
  Q_PROPERTY(bool available READ available NOTIFY bindingsChanged FINAL)

 public:
  explicit KeymapService(QObject* parent = nullptr);

  static KeymapService* create(QQmlEngine* qmlEngine, QJSEngine* jsEngine);

  QString configPath() const { return configPath_; }
  void setConfigPath(const QString& path);

  QVariantList bindings() const { return bindings_; }
  QVariantList sections() const { return sections_; }
  QStringList issues() const { return issues_; }
  bool available() const { return !bindings_.isEmpty(); }

  Q_INVOKABLE void reload();

 signals:
  void configPathChanged();
  void bindingsChanged();

 private:
  void loadFromFile();
  void resetWatcher();

  QString configPath_;
  QVariantList bindings_;
  QVariantList sections_;
  QStringList issues_;
  std::unique_ptr<ConfigWatcher> watcher_;
};

}  // namespace waku::keymap
